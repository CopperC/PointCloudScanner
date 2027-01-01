import Foundation
import Observation
import simd
import UIKit

/// Top-level app catalog & navigation coordinator.
///
/// Owns ONLY library-level concerns (`scans`, `templateCatalog`, `uploadQueue`, `unitSystem`)
/// and mounts an independent per-scan `ScanDocumentSession` for the currently open scan
/// (evicting prior scan buffers on single-window navigation to protect mobile RAM ceilings).
@MainActor
@Observable
public final class ScanLibraryViewModel {
    public let store: ScanBundleStore
    public let uploadQueue: UploadQueueManager
    public let templateCatalog: IFCTemplateCatalogSession

    /// Global AEC field units (defaults to US Imperial ft/in; switchable anytime in the Library toolbar).
    public var unitSystem: MeasurementUnitSystem = .imperial

    public var scans: [ScanMetadata] = []
    public var selectedScanID: UUID?
    public var activeDocument: ScanDocumentSession?

    public var statusMessage: String?
    public var errorMessage: String?

    public init(
        store: ScanBundleStore = ScanBundleStore(),
        uploadQueue: UploadQueueManager = UploadQueueManager()
    ) {
        ScanThumbnailBootstrap.registerDefaultProvider()
        self.store = store
        self.uploadQueue = uploadQueue
        templateCatalog = IFCTemplateCatalogSession(store: store)
        templateCatalog.onFeedback = { [weak self] status, err in
            if let status { self?.statusMessage = status }
            if let err { self?.errorMessage = err }
        }
        loadLibrary(seedDemoIfEmpty: true)
    }

    public var selectedScan: ScanMetadata? {
        guard let selectedScanID else { return nil }
        return scans.first { $0.id == selectedScanID }
    }

    public func thumbnailImage(for id: UUID) -> UIImage? {
        let url = store.thumbnailURL(for: id)
        guard let data = try? Data(contentsOf: url) else { return nil }
        return UIImage(data: data)
    }

    public func loadLibrary(seedDemoIfEmpty: Bool = false) {
        do {
            var loaded = try store.listScans()
            if loaded.isEmpty, seedDemoIfEmpty {
                let demoPoints = SyntheticRoomGenerator.generate(preset: .studioRoom, voxelSize: 0.04, includeOutliers: true, seed: 42)
                let demoMeasurement = Measurement3D(
                    start: SIMD3<Float>(-0.7, 0.76, -0.35),
                    end: SIMD3<Float>(0.7, 0.76, -0.35),
                    label: "Table Width"
                )
                let demoJobsite = JobsiteMetadata(
                    projectName: "Sample Building",
                    buildingLevel: "Level 2",
                    roomZone: "Suite 204",
                    trade: .architectural,
                    fieldNotes: "Baseline existing conditions demo scan."
                )
                let created = try store.saveNewScan(
                    name: "Studio Room (Demo)",
                    points: demoPoints,
                    voxelSizeMeters: 0.04,
                    deviceModel: UIDevice.current.model,
                    isSimulated: true,
                    measurements: [demoMeasurement],
                    jobsite: demoJobsite
                )
                loaded = [created]
            }
            scans = loaded
            templateCatalog.reload()
            for scan in scans {
                let thumbURL = store.thumbnailURL(for: scan.id)
                if !FileManager.default.fileExists(atPath: thumbURL.path),
                   let pts = try? store.loadEditedPoints(for: scan.id),
                   let data = ScanThumbnailRenderer.renderPNG(points: pts) {
                    try? store.saveThumbnail(data, for: scan.id)
                }
            }
            if selectedScanID == nil || !scans.contains(where: { $0.id == selectedScanID }), let first = scans.first {
                selectScan(id: first.id)
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Opens an independent `ScanDocumentSession` for `id`, cleanly cancelling & evicting the previous open document.
    public func selectScan(id: UUID?) {
        activeDocument?.cancelBackgroundTasks()
        selectedScanID = id
        guard let id, let meta = scans.first(where: { $0.id == id }) ?? (try? store.loadMetadata(for: id)) else {
            activeDocument = nil
            return
        }
        do {
            let doc = try ScanDocumentSession(
                metadata: meta,
                store: store,
                templateCatalog: templateCatalog
            )
            doc.onMetadataUpdated = { [weak self] updated in
                self?.replaceMetadata(updated)
            }
            doc.onFeedback = { [weak self] status, err in
                if let status { self?.statusMessage = status }
                if let err { self?.errorMessage = err }
            }
            activeDocument = doc
        } catch {
            activeDocument = nil
            errorMessage = error.localizedDescription
        }
    }

    public func saveCapturedScan(
        name: String,
        points: [PointVertex],
        voxelSize: Float,
        isSimulated: Bool,
        jobsite: JobsiteMetadata = JobsiteMetadata()
    ) {
        saveCapturedScan(
            payload: CapturedScanPayload(
                name: name,
                points: points,
                voxelSize: voxelSize,
                isSimulated: isSimulated,
                jobsite: jobsite,
                keyframes: [],
                captureQuality: CaptureQualitySummary()
            )
        )
    }

    public func saveCapturedScan(payload: CapturedScanPayload) {
        guard !payload.points.isEmpty else { return }
        do {
            let trimmed = payload.name.trimmingCharacters(in: .whitespacesAndNewlines)
            let scanName = trimmed.isEmpty ? "Field Capture \(scans.count + 1)" : trimmed
            var resolvedJobsite = payload.jobsite
            if let template = templateCatalog.activeTemplate {
                if resolvedJobsite.projectName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, !template.defaultProjectName.isEmpty {
                    resolvedJobsite.projectName = template.defaultProjectName
                }
                if resolvedJobsite.buildingLevel.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, let firstLevel = template.storeyLevels.first {
                    resolvedJobsite.buildingLevel = firstLevel
                }
            }
            var meta = try store.saveNewScan(
                name: scanName,
                points: payload.points,
                voxelSizeMeters: payload.voxelSize,
                deviceModel: UIDevice.current.model,
                isSimulated: payload.isSimulated,
                jobsite: resolvedJobsite
            )
            var quality = payload.captureQuality
            let finalEditedPoints: [PointVertex]
            if payload.useAdaptiveWallCoarsening {
                let coarsened = AdaptiveSurfaceCoarsener.coarsen(points: payload.points)
                finalEditedPoints = coarsened.points
                quality.usedAdaptiveWallCoarsening = true
            } else {
                finalEditedPoints = payload.points
            }
            meta.captureQuality = quality
            if payload.captureQuality.usedGravityAndHeading {
                var crs = meta.spatialReference
                crs.loGeoRefLevel = .loGeoRef20
                crs.notes = "Initial True North from ARKit .gravityAndHeading (approx. ±5–15°)."
                meta.spatialReference = crs
                try store.saveSpatialReference(crs, for: meta.id)
            } else if let templateCRS = templateCatalog.activeTemplate?.defaultSpatialReference {
                meta.spatialReference = templateCRS
                try store.saveSpatialReference(templateCRS, for: meta.id)
            }
            if payload.useAdaptiveWallCoarsening {
                meta = try store.saveEditedPoints(finalEditedPoints, for: meta.id)
                meta.captureQuality = quality
            }
            try store.saveMetadata(meta)
            if let mesh = payload.mesh, !mesh.isEmpty {
                try store.saveMesh(mesh, for: meta.id)
            }
            if !payload.roomPlanPriors.isEmpty {
                try store.saveRoomPlanPriors(payload.roomPlanPriors, for: meta.id)
            }
            if let mapData = payload.worldMapData {
                try store.saveWorldMapData(mapData, for: meta.id)
            }
            if !payload.keyframes.isEmpty {
                let kfList = payload.keyframes.map(\.keyframe)
                var imgMap: [String: Data] = [:]
                for item in payload.keyframes {
                    imgMap[item.keyframe.filename] = item.jpegData
                }
                try store.saveKeyframes(kfList, images: imgMap, for: meta.id)
            }
            scans.insert(meta, at: 0)
            selectScan(id: meta.id)
            statusMessage = "Saved \(meta.name) (\(payload.points.count.formatted()) points)"
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func createDemoScan(preset: SyntheticRoomPreset) {
        let points = SyntheticRoomGenerator.generate(
            preset: preset,
            voxelSize: 0.04,
            includeOutliers: true,
            seed: UInt64(Date().timeIntervalSince1970)
        )
        let trade: AECTrade = preset == .mechanicalRoom ? .mechanical : .architectural
        let jobsite = JobsiteMetadata(
            projectName: "Sample Building",
            buildingLevel: preset == .mechanicalRoom ? "Level B1" : "Level 2",
            roomZone: preset == .mechanicalRoom ? "Mech Room 101" : "Demo Zone",
            trade: trade,
            fieldNotes: "Generated synthetic field capture for desktop/simulator review."
        )
        saveCapturedScan(
            name: preset.rawValue,
            points: points,
            voxelSize: 0.04,
            isSimulated: true,
            jobsite: jobsite
        )
    }

    public func importExternalFile(from url: URL) {
        let accessed = url.startAccessingSecurityScopedResource()
        defer {
            if accessed { url.stopAccessingSecurityScopedResource() }
        }
        do {
            let result = try PointCloudImporter.importCloud(from: url)
            let name = url.deletingPathExtension().lastPathComponent
            saveCapturedScan(name: name, points: result.points, voxelSize: 0.02, isSimulated: false)
            if let doc = activeDocument {
                if let labels = result.labels, labels.count == result.points.count {
                    try store.saveLabels(labels, for: doc.id)
                    doc.bim.activeLabels = labels
                }
                if let crs = result.spatialReference {
                    doc.datum.updateSpatialReference(crs)
                }
            }
            let detail = result.importNotes.map { " (\($0))" } ?? ""
            statusMessage = "Imported \(result.sourceFormatName): \(result.points.count.formatted()) pts\(detail)"
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func deleteScan(id: UUID) {
        do {
            try store.deleteScan(id: id)
            scans.removeAll { $0.id == id }
            if selectedScanID == id {
                selectScan(id: scans.first?.id)
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func replaceMetadata(_ updated: ScanMetadata) {
        if let idx = scans.firstIndex(where: { $0.id == updated.id }) {
            scans[idx] = updated
        }
    }
}
