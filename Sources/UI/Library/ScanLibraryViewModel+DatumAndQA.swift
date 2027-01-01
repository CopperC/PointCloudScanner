import Foundation
import Observation
import simd

/// Focused `@Observable` session isolating OGC WKT2 CRS / survey control points,
/// reusable `IFCSchemaTemplate` libraries, 3D Reference IFC auto-alignment, and USIBD LOA QA.
@MainActor
@Observable
public final class DatumAlignmentSession {
    weak var library: ScanLibraryViewModel?

    public var activeSpatialReference: SpatialReferenceSystem = .localEngineeringDefault()
    public var activeReferenceBIM: ReferenceBIMModel?
    public var activeQAReport: ScanToBIMQAReport?
    public var lastAlignmentResult: ScanToBIMAlignmentResult?
    public var isRunningQA = false
    public var ifcTemplates: [IFCSchemaTemplate] = []
    public var activeIFCTemplateID: UUID?

    public init() {}

    public var activeIFCTemplate: IFCSchemaTemplate? {
        guard let id = activeIFCTemplateID else { return nil }
        return ifcTemplates.first { $0.id == id }
    }

    public func resetScanState() {
        activeSpatialReference = .localEngineeringDefault()
        activeReferenceBIM = nil
        activeQAReport = nil
        lastAlignmentResult = nil
        isRunningQA = false
    }

    @discardableResult
    public func importIFCSchemaTemplate(from url: URL) -> IFCSchemaTemplate? {
        guard let library else { return nil }
        let accessed = url.startAccessingSecurityScopedResource()
        defer {
            if accessed { url.stopAccessingSecurityScopedResource() }
        }
        do {
            let template = try IFCSchemaTemplateImporter.importTemplate(from: url)
            try library.store.saveIFCTemplate(template)
            ifcTemplates = library.store.loadIFCTemplates()
            setActiveIFCTemplate(id: template.id)
            library.statusMessage = "Imported template '\(template.name)' (\(template.propertyRules.count) rules)"
            return template
        } catch {
            library.errorMessage = error.localizedDescription
            return nil
        }
    }

    public func saveIFCTemplate(_ template: IFCSchemaTemplate) {
        guard let library else { return }
        do {
            try library.store.saveIFCTemplate(template)
            ifcTemplates = library.store.loadIFCTemplates()
            library.statusMessage = "Saved IFC template '\(template.name)'"
        } catch {
            library.errorMessage = error.localizedDescription
        }
    }

    public func deleteIFCTemplate(id: UUID) {
        guard let library else { return }
        do {
            try library.store.deleteIFCTemplate(id: id)
            ifcTemplates.removeAll { $0.id == id }
            if activeIFCTemplateID == id {
                setActiveIFCTemplate(id: nil)
            }
        } catch {
            library.errorMessage = error.localizedDescription
        }
    }

    public func setActiveIFCTemplate(id: UUID?) {
        guard let library else { return }
        activeIFCTemplateID = id
        do {
            try library.store.saveActiveIFCTemplateID(id)
        } catch {
            library.errorMessage = error.localizedDescription
        }
    }

    public func applyIFCTemplate(_ template: IFCSchemaTemplate, overwriteExisting: Bool = false) {
        library?.bim.applyIFCTemplate(template, overwriteExisting: overwriteExisting)
    }

    public func importUnifiedReferenceIFC(from url: URL) {
        guard let library, let id = library.selectedScanID else { return }
        let didAccess = url.startAccessingSecurityScopedResource()
        defer { if didAccess { url.stopAccessingSecurityScopedResource() } }
        do {
            let data = try Data(contentsOf: url)
            let (template, model) = try ReferenceIFCGeometryParser.importUnified(
                from: data,
                sourceFilename: url.lastPathComponent
            )
            try library.store.saveIFCTemplate(template)
            activeIFCTemplateID = template.id
            try library.store.saveActiveIFCTemplateID(template.id)
            if !ifcTemplates.contains(where: { $0.id == template.id }) {
                ifcTemplates.insert(template, at: 0)
            }
            if !model.isEmpty {
                try library.store.saveReferenceBIM(model, for: id)
                activeReferenceBIM = model
                activeQAReport = nil
                lastAlignmentResult = nil
                library.statusMessage = "Loaded '\(url.lastPathComponent)': \(model.elements.count) 3D IFC elements (\(model.totalTriangleCount) tris) + schema template."
            } else {
                library.statusMessage = "Imported schema template '\(template.name)' (0 3D solids found)."
            }
        } catch {
            library.errorMessage = "IFC import failed: \(error.localizedDescription)"
        }
    }

    @discardableResult
    public func runScanToBIMAutoAlignment() -> ScanToBIMAlignmentResult? {
        guard let library,
              let id = library.selectedScanID,
              let refModel = activeReferenceBIM,
              !refModel.isEmpty,
              !library.hygiene.activePoints.isEmpty else {
            return nil
        }
        let result = ScanToBIMAlignmentEngine.align(scanPoints: library.hygiene.activePoints, to: refModel)
        lastAlignmentResult = result
        guard result.didImprove else {
            library.statusMessage = String(format: "Scan already aligned to IFC (RMS %.1f mm).", result.beforeRMSmm)
            return result
        }
        let alignedPoints = ScanToBIMAlignmentEngine.apply(transform: result.transform, to: library.hygiene.activePoints)
        do {
            let updatedMeta = try library.store.saveEditedPoints(alignedPoints, for: id)
            library.replaceMetadata(updatedMeta)
            library.hygiene.activePoints = alignedPoints
            library.hygiene.activeScanRevision = UUID()
            library.store.deleteTopology(for: id)
            library.hygiene.rebuildActiveTopology(force: true)
            library.statusMessage = String(
                format: "Aligned scan to IFC: %.1f → %.1f mm RMS (yaw %.1f°, shift %.2f m)",
                result.beforeRMSmm,
                result.afterRMSmm,
                result.yawDeltaDegrees,
                result.translationDeltaMeters
            )
            return result
        } catch {
            library.errorMessage = error.localizedDescription
            return nil
        }
    }

    @discardableResult
    public func runScanToBIMDeviationQA(customToleranceMeters: Float? = nil) -> ScanToBIMQAReport? {
        guard let library,
              let id = library.selectedScanID,
              let refModel = activeReferenceBIM,
              !refModel.isEmpty else {
            return nil
        }
        let cfg = DeviationLOAConfig(customToleranceMeters: customToleranceMeters)
        let report = DeviationLOAEngine.evaluate(
            scanPoints: library.hygiene.activePoints,
            reference: refModel,
            keyframes: library.activeKeyframes,
            config: cfg
        )
        activeQAReport = report
        do {
            try library.store.saveQAReport(report, for: id)
        } catch {
            library.errorMessage = error.localizedDescription
        }
        library.statusMessage = String(
            format: "QA Complete: %@ • RMS %.1f mm • PoC %.0f%% (%d verified, %d occluded, %d missing)",
            report.overallLOA.rawValue,
            report.globalRMSMeters * 1000.0,
            report.overallCoveragePercentage * 100.0,
            report.verifiedCount,
            report.occludedCount,
            report.missingCount
        )
        return report
    }

    public func updateSpatialReference(_ updated: SpatialReferenceSystem) {
        guard let library,
              let scanID = library.selectedScanID,
              var meta = library.scans.first(where: { $0.id == scanID }) else {
            return
        }
        activeSpatialReference = updated
        meta.spatialReference = updated
        meta.updatedAt = Date()
        library.replaceMetadata(meta)
        do {
            try library.store.saveMetadata(meta)
            try library.store.saveSpatialReference(updated, for: scanID)
            library.statusMessage = "Saved CRS: \(updated.shortBadge)"
        } catch {
            library.errorMessage = error.localizedDescription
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
