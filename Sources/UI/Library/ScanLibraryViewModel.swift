import Foundation
import Observation
import simd
import UIKit

@MainActor
@Observable
public final class ScanLibraryViewModel {
    public let store: ScanBundleStore
    public let uploadQueue: UploadQueueManager
    public let hygiene: HygieneConditioningSession
    public let datum: DatumAlignmentSession
    public let bim: BIMAuthoringSession

    /// Global AEC field units (defaults to US Imperial ft/in; switchable anytime in the Library toolbar).
    public var unitSystem: MeasurementUnitSystem = .imperial

    public var scans: [ScanMetadata] = []
    public var selectedScanID: UUID?
    public var activeKeyframes: [PosedKeyframe] = []
    public var activeMeasurements: [Measurement3D] = []

    public var statusMessage: String?
    public var errorMessage: String?

    public init(
        store: ScanBundleStore = ScanBundleStore(),
        uploadQueue: UploadQueueManager = UploadQueueManager()
    ) {
        ScanThumbnailBootstrap.registerDefaultProvider()
        self.store = store
        self.uploadQueue = uploadQueue
        hygiene = HygieneConditioningSession()
        datum = DatumAlignmentSession()
        bim = BIMAuthoringSession()
        hygiene.library = self
        datum.library = self
        bim.library = self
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

    public func keyframeImage(for scanID: UUID, filename: String) -> UIImage? {
        let url = store.keyframeImageURL(for: scanID, filename: filename)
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
            datum.ifcTemplates = store.loadIFCTemplates()
            datum.activeIFCTemplateID = store.loadActiveIFCTemplateID()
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

    public func selectScan(id: UUID?) {
        selectedScanID = id
        guard let id else {
            hygiene.reset()
            datum.resetScanState()
            bim.reset()
            activeKeyframes = []
            activeMeasurements = []
            return
        }
        do {
            let points = try store.loadEditedPoints(for: id)
            let groups = try store.loadGroups(for: id)
            let openings = try store.loadOpenings(for: id)
            let mepRuns = try store.loadMEPRuns(for: id)
            let keyframes = try store.loadKeyframes(for: id)

            hygiene.activePoints = points
            hygiene.activeMesh = store.loadMesh(for: id)
            hygiene.activeMeshTextureJPEG = store.loadMeshTexture(for: id)
            hygiene.activeRoomPlanPriors = store.loadRoomPlanPriors(for: id)
            hygiene.hasSavedWorldMap = store.hasWorldMap(for: id)
            hygiene.meshRevision = UUID()
            hygiene.activeScanRevision = UUID()

            bim.activeLabels = store.loadLabels(for: id, expectedCount: points.count)
            bim.activeGroupIndices = store.loadGroupIndices(for: id, expectedCount: points.count)
            bim.activeGroups = groups
            bim.selectedBIMTarget = nil
            bim.activePenetrationProfiles = store.loadPenetrationProfiles(for: id)
            bim.suppressedPenetrationKeys = store.loadSuppressedPenetrations(for: id)
            bim.activeOpenings = openings
            bim.activeMEPRuns = mepRuns
            bim.activeRegularizationReport = nil
            bim.recomputeStructuralTopology()

            activeKeyframes = keyframes
            activeMeasurements = try store.loadMeasurements(for: id)

            let metaFallback = scans.first { $0.id == id }?.spatialReference ?? .localEngineeringDefault()
            datum.activeSpatialReference = store.loadSpatialReference(for: id, fallback: metaFallback)
            datum.activeReferenceBIM = store.loadReferenceBIM(for: id)
            datum.activeQAReport = store.loadQAReport(for: id)
            datum.lastAlignmentResult = nil

            hygiene.rebuildActiveTopology(force: false)
        } catch {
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
            if let template = datum.activeIFCTemplate {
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
            } else if let templateCRS = datum.activeIFCTemplate?.defaultSpatialReference {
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
            if let scanID = selectedScanID {
                if let labels = result.labels, labels.count == result.points.count {
                    try store.saveLabels(labels, for: scanID)
                    bim.activeLabels = labels
                }
                if let crs = result.spatialReference {
                    datum.updateSpatialReference(crs)
                }
            }
            let detail = result.importNotes.map { " (\($0))" } ?? ""
            statusMessage = "Imported \(result.sourceFormatName): \(result.points.count.formatted()) pts\(detail)"
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func addMeasurement(start: SIMD3<Float>, end: SIMD3<Float>) {
        guard let id = selectedScanID else { return }
        let label = "Measure \(activeMeasurements.count + 1)"
        let measurement = Measurement3D(start: start, end: end, label: label)
        activeMeasurements.append(measurement)
        do {
            try store.saveMeasurements(activeMeasurements, for: id)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func deleteMeasurement(id measurementID: UUID) {
        guard let scanID = selectedScanID else { return }
        activeMeasurements.removeAll { $0.id == measurementID }
        do {
            try store.saveMeasurements(activeMeasurements, for: scanID)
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

    func replaceMetadata(_ updated: ScanMetadata) {
        if let idx = scans.firstIndex(where: { $0.id == updated.id }) {
            scans[idx] = updated
        }
    }
}
