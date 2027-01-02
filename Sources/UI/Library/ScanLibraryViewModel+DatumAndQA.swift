import Foundation
import Observation
import simd

/// Per-document `@Observable` session isolating OGC WKT2 CRS / survey control points,
/// 3D Reference IFC auto-alignment, and USIBD LOA 10–50 deviation QA with zero dependency on `ScanLibraryViewModel`.
@MainActor
@Observable
public final class DatumAlignmentSession {
    weak var document: ScanDocumentSession?

    public var activeSpatialReference: SpatialReferenceSystem = .localEngineeringDefault()
    public var activeReferenceBIM: ReferenceBIMModel?
    public var activeQAReport: ScanToBIMQAReport?
    public var lastAlignmentResult: ScanToBIMAlignmentResult?
    public var isRunningQA = false
    public var isAligning = false

    public init() {}

    public func importUnifiedReferenceIFC(from url: URL) {
        guard let document else { return }
        let id = document.id
        let didAccess = url.startAccessingSecurityScopedResource()
        defer { if didAccess { url.stopAccessingSecurityScopedResource() } }
        do {
            let data = try Data(contentsOf: url)
            let (template, model) = try ReferenceIFCGeometryParser.importUnified(
                from: data,
                sourceFilename: url.lastPathComponent
            )
            try document.templateCatalog.registerImportedTemplate(template, makeActive: true)
            if !model.isEmpty {
                try document.store.saveReferenceBIM(model, for: id)
                activeReferenceBIM = model
                activeQAReport = nil
                lastAlignmentResult = nil
                document.publishStatus("Loaded '\(url.lastPathComponent)': \(model.elements.count) 3D IFC elements (\(model.totalTriangleCount) tris) + schema template.")
            } else {
                document.publishStatus("Imported schema template '\(template.name)' (0 3D solids found).")
            }
        } catch {
            document.publishError("IFC import failed: \(error.localizedDescription)")
        }
    }

    @discardableResult
    public func runScanToBIMAutoAlignment() -> ScanToBIMAlignmentResult? {
        guard let document,
              let refModel = activeReferenceBIM,
              !refModel.isEmpty,
              !document.hygiene.activePoints.isEmpty else {
            return nil
        }
        let result = ScanToBIMAlignmentEngine.align(scanPoints: document.hygiene.activePoints, to: refModel)
        lastAlignmentResult = result
        guard result.didImprove else {
            document.publishStatus(String(format: "Scan already aligned to IFC (RMS %.1f mm).", result.beforeRMSmm))
            return result
        }
        let alignedPoints = ScanToBIMAlignmentEngine.apply(transform: result.transform, to: document.hygiene.activePoints)
        do {
            try document.commitCoordinateTransform(
                points: alignedPoints,
                status: String(
                    format: "Aligned scan to IFC: %.1f → %.1f mm RMS (yaw %.1f°, shift %.2f m)",
                    result.beforeRMSmm,
                    result.afterRMSmm,
                    result.yawDeltaDegrees,
                    result.translationDeltaMeters
                )
            )
            return result
        } catch {
            document.publishError(error.localizedDescription)
            return nil
        }
    }

    public func runScanToBIMAutoAlignmentAsync() async -> ScanToBIMAlignmentResult? {
        guard let document,
              let refModel = activeReferenceBIM,
              !refModel.isEmpty,
              !document.hygiene.activePoints.isEmpty,
              !isAligning else {
            return nil
        }
        isAligning = true
        defer { isAligning = false }
        let scanID = document.id
        let pointsSnap = document.hygiene.activePoints
        let output = await Task.detached(priority: .userInitiated) { () -> (result: ScanToBIMAlignmentResult, aligned: [PointVertex]) in
            let res = ScanToBIMAlignmentEngine.align(scanPoints: pointsSnap, to: refModel)
            let aligned = res.didImprove ? ScanToBIMAlignmentEngine.apply(transform: res.transform, to: pointsSnap) : pointsSnap
            return (res, aligned)
        }.value
        guard document.id == scanID else { return nil }
        let result = output.result
        lastAlignmentResult = result
        guard result.didImprove else {
            document.publishStatus(String(format: "Scan already aligned to IFC (RMS %.1f mm).", result.beforeRMSmm))
            return result
        }
        do {
            try document.commitCoordinateTransform(
                points: output.aligned,
                status: String(
                    format: "Aligned scan to IFC: %.1f → %.1f mm RMS (yaw %.1f°, shift %.2f m)",
                    result.beforeRMSmm,
                    result.afterRMSmm,
                    result.yawDeltaDegrees,
                    result.translationDeltaMeters
                )
            )
            return result
        } catch {
            document.publishError(error.localizedDescription)
            return nil
        }
    }

    public func runScanToBIMDeviationQAAsync(
        customToleranceMeters: Float? = nil
    ) async -> (report: ScanToBIMQAReport, deviationBytes: [UInt8])? {
        guard let document,
              let refModel = activeReferenceBIM,
              !refModel.isEmpty,
              !isRunningQA else {
            return nil
        }
        isRunningQA = true
        defer { isRunningQA = false }
        let scanID = document.id
        let pointsSnap = document.hygiene.activePoints
        let keyframesSnap = document.activeKeyframes
        let output = await Task.detached(priority: .userInitiated) { () -> (report: ScanToBIMQAReport, deviationBytes: [UInt8]) in
            let cfg = DeviationLOAConfig(customToleranceMeters: customToleranceMeters)
            let report = DeviationLOAEngine.evaluate(
                scanPoints: pointsSnap,
                reference: refModel,
                keyframes: keyframesSnap,
                config: cfg
            )
            let devBytes = DeviationLOAEngine.computePointDeviationBytes(
                scanPoints: pointsSnap,
                reference: refModel
            )
            return (report, devBytes)
        }.value
        guard document.id == scanID else { return nil }
        let report = output.report
        activeQAReport = report
        do {
            try document.store.saveQAReport(report, for: scanID)
        } catch {
            document.publishError(error.localizedDescription)
        }
        document.publishStatus(String(
            format: "QA Complete: %@ • RMS %.1f mm • PoC %.0f%% (%d verified, %d occluded, %d missing)",
            report.overallLOA.rawValue,
            report.globalRMSMeters * 1000.0,
            report.overallCoveragePercentage * 100.0,
            report.verifiedCount,
            report.occludedCount,
            report.missingCount
        ))
        return output
    }

    @discardableResult
    public func runScanToBIMDeviationQA(customToleranceMeters: Float? = nil) -> ScanToBIMQAReport? {
        guard let document,
              let refModel = activeReferenceBIM,
              !refModel.isEmpty else {
            return nil
        }
        let cfg = DeviationLOAConfig(customToleranceMeters: customToleranceMeters)
        let report = DeviationLOAEngine.evaluate(
            scanPoints: document.hygiene.activePoints,
            reference: refModel,
            keyframes: document.activeKeyframes,
            config: cfg
        )
        activeQAReport = report
        do {
            try document.store.saveQAReport(report, for: document.id)
        } catch {
            document.publishError(error.localizedDescription)
        }
        document.publishStatus(String(
            format: "QA Complete: %@ • RMS %.1f mm • PoC %.0f%% (%d verified, %d occluded, %d missing)",
            report.overallLOA.rawValue,
            report.globalRMSMeters * 1000.0,
            report.overallCoveragePercentage * 100.0,
            report.verifiedCount,
            report.occludedCount,
            report.missingCount
        ))
        return report
    }

    public func updateSpatialReference(_ updated: SpatialReferenceSystem) {
        guard let document else { return }
        if activeSpatialReference != updated {
            document.undoController.recordBIMStep("Update CRS", from: document)
        }
        activeSpatialReference = updated
        var meta = document.metadata
        meta.spatialReference = updated
        meta.updatedAt = Date()
        document.updateMetadata(meta)
        do {
            try document.store.saveMetadata(meta)
            try document.store.saveSpatialReference(updated, for: document.id)
            document.publishStatus("Saved CRS: \(updated.shortBadge)")
        } catch {
            document.publishError(error.localizedDescription)
        }
    }

    @discardableResult
    public func appendControlPoint(at arkitPosition: SIMD3<Float>) -> SurveyControlPoint {
        let target = activeSpatialReference.transformARKitToTarget(arkitPosition)
        let cp = SurveyControlPoint(
            label: "CP-\(activeSpatialReference.controlPoints.count + 1)",
            localARKit: arkitPosition,
            targetEasting: target.x,
            targetNorthing: target.y,
            targetElevation: target.z
        )
        var updated = activeSpatialReference
        updated.controlPoints.append(cp)
        updateSpatialReference(updated)
        return cp
    }
}
