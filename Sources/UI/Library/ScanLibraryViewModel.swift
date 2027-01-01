import Foundation
import Observation
import simd
import UIKit

@MainActor
@Observable
public final class ScanLibraryViewModel {
    public let store: ScanBundleStore
    public let uploadQueue: UploadQueueManager

    /// Global AEC field units (defaults to US Imperial ft/in; switchable anytime in the Library toolbar).
    public var unitSystem: MeasurementUnitSystem = .imperial

    public var scans: [ScanMetadata] = []
    public var selectedScanID: UUID?
    public var activePoints: [PointVertex] = []
    public var activeLabels: [UInt8] = []
    public var activeGroupIndices: [UInt16] = []
    public var activeGroups: [PointGroup] = []
    public var selectedBIMTarget: SelectableBIMTarget?
    var activePenetrationProfiles: [String: IFCBIMProfile] = [:]
    public var suppressedPenetrationKeys: Set<String> = []

    public var selectedGroupID: UUID? {
        get {
            if case let .group(id) = selectedBIMTarget { return id }
            return nil
        }
        set {
            selectedBIMTarget = newValue.map { .group($0) }
        }
    }

    public var activeRelationships: [SpatialRelationship] = []
    public var activeEdges: [StructuralEdge3D] = []
    public var activeCorners: [StructuralCorner3D] = []
    public var activeOpenings: [WallOpening3D] = []
    public var activeMEPRuns: [MEPRunPrimitive3D] = []
    public var activeBanks: [MEPBank3D] = []
    public var activePenetrations: [Penetration3D] = []
    public var activeKeyframes: [PosedKeyframe] = []
    public var activeMeasurements: [Measurement3D] = []
    public var activeSpatialReference: SpatialReferenceSystem = .localEngineeringDefault()
    public var activeTopology: SceneTopologyGraph?
    public var activeMesh: ReconstructedMesh?
    public var activeMeshTextureJPEG: Data?
    public var activeRoomPlanPriors: [RoomPlanPriorObject] = []
    public var activeReferenceBIM: ReferenceBIMModel?
    public var activeQAReport: ScanToBIMQAReport?
    public var activeRegularizationReport: IFCRegularizationReport?
    public var lastAlignmentResult: ScanToBIMAlignmentResult?
    public var isRunningQA = false
    public var hasSavedWorldMap = false
    public var isBakingTexture = false
    public var isRunningVisionPriors = false
    public var meshRevision = UUID()
    public var isBuildingTopology = false
    private var topologyBuildTask: Task<Void, Never>?
    public var activeScanRevision = UUID()
    public var ifcTemplates: [IFCSchemaTemplate] = []
    public var activeIFCTemplateID: UUID?

    public var activeIFCTemplate: IFCSchemaTemplate? {
        guard let id = activeIFCTemplateID else { return nil }
        return ifcTemplates.first { $0.id == id }
    }

    public var statusMessage: String?
    public var errorMessage: String?

    public init(
        store: ScanBundleStore = ScanBundleStore(),
        uploadQueue: UploadQueueManager = UploadQueueManager()
    ) {
        ScanThumbnailBootstrap.registerDefaultProvider()
        self.store = store
        self.uploadQueue = uploadQueue
        loadLibrary(seedDemoIfEmpty: true)
    }

    public var selectedScan: ScanMetadata? {
        guard let selectedScanID else { return nil }
        return scans.first { $0.id == selectedScanID }
    }

    public var selectedGroup: PointGroup? {
        guard let selectedGroupID else { return nil }
        return activeGroups.first { $0.id == selectedGroupID }
    }

    public var bimReadinessSummary: (total: Int, apsReady: Int, needsInfill: Int) {
        let profiles: [IFCBIMProfile?] =
            activeGroups.map(\.bimProfile) +
            activeOpenings.map(\.bimProfile) +
            activeMEPRuns.map(\.bimProfile) +
            activePenetrations.map(\.bimProfile)
        let total = profiles.count
        let ready = profiles.filter { $0?.apsReadiness.infillStatus == .fieldVerifiedReady }.count
        return (total: total, apsReady: ready, needsInfill: total - ready)
    }

    public func nextDefaultGroupName(for semanticClass: SemanticClass, predefinedType: String? = nil) -> String {
        let mapping = IFCBIMProfile.ifcEntityMapping(for: semanticClass)
        let seq = activeGroups.filter { $0.semanticClass == semanticClass }.count + 1
        let mark = String(format: "%@-%02d", mapping.markPrefix, seq)
        return IFCBIMProfile.defaultGroupName(semanticClass: semanticClass, predefinedType: predefinedType, mark: mark)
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
            ifcTemplates = store.loadIFCTemplates()
            activeIFCTemplateID = store.loadActiveIFCTemplateID()
            // Ensure existing scans without thumbnails get one lazily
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
            activePoints = []
            activeLabels = []
            activeGroupIndices = []
            activeGroups = []
            selectedBIMTarget = nil
            activePenetrationProfiles = [:]
            suppressedPenetrationKeys = []
            activeRelationships = []
            activeEdges = []
            activeCorners = []
            activeOpenings = []
            activeMEPRuns = []
            activeBanks = []
            activePenetrations = []
            activeKeyframes = []
            activeMeasurements = []
            activeSpatialReference = .localEngineeringDefault()
            topologyBuildTask?.cancel()
            activeTopology = nil
            activeMesh = nil
            activeMeshTextureJPEG = nil
            activeRoomPlanPriors = []
            activeReferenceBIM = nil
            activeQAReport = nil
            lastAlignmentResult = nil
            hasSavedWorldMap = false
            isBuildingTopology = false
            meshRevision = UUID()
            activeScanRevision = UUID()
            return
        }
        do {
            let points = try store.loadEditedPoints(for: id)
            let groups = try store.loadGroups(for: id)
            let openings = try store.loadOpenings(for: id)
            let mepRuns = try store.loadMEPRuns(for: id)
            let keyframes = try store.loadKeyframes(for: id)
            activePoints = points
            activeLabels = store.loadLabels(for: id, expectedCount: points.count)
            activeGroupIndices = store.loadGroupIndices(for: id, expectedCount: points.count)
            activeGroups = groups
            selectedBIMTarget = nil
            activePenetrationProfiles = store.loadPenetrationProfiles(for: id)
            suppressedPenetrationKeys = store.loadSuppressedPenetrations(for: id)
            activeOpenings = openings
            activeMEPRuns = mepRuns
            activeKeyframes = keyframes
            recomputeStructuralTopology()
            activeMeasurements = try store.loadMeasurements(for: id)
            let metaFallback = scans.first { $0.id == id }?.spatialReference ?? .localEngineeringDefault()
            activeSpatialReference = store.loadSpatialReference(for: id, fallback: metaFallback)
            activeMesh = store.loadMesh(for: id)
            activeMeshTextureJPEG = store.loadMeshTexture(for: id)
            activeRoomPlanPriors = store.loadRoomPlanPriors(for: id)
            activeReferenceBIM = store.loadReferenceBIM(for: id)
            activeQAReport = store.loadQAReport(for: id)
            lastAlignmentResult = nil
            hasSavedWorldMap = store.hasWorldMap(for: id)
            meshRevision = UUID()
            activeScanRevision = UUID()
            rebuildActiveTopology(force: false)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Loads cached `topology.json` or computes the holistic `SceneTopologyGraph` on a background thread.
    public func rebuildActiveTopology(force: Bool = false) {
        topologyBuildTask?.cancel()
        guard let scanID = selectedScanID else {
            activeTopology = nil
            isBuildingTopology = false
            return
        }
        let snapshot = activePoints
        guard snapshot.count >= 40 else {
            activeTopology = nil
            isBuildingTopology = false
            return
        }

        if !force, let cached = store.loadTopology(for: scanID), cached.analyzedPointCount == snapshot.count {
            activeTopology = cached
            isBuildingTopology = false
            return
        }

        isBuildingTopology = true
        let meshSnap = activeMesh
        let roomPriors = activeRoomPlanPriors
        let bundleStore = store
        topologyBuildTask = Task.detached(priority: .userInitiated) { [weak self] in
            var graph = SceneTopologyGraph.build(points: snapshot)
            if meshSnap != nil || !roomPriors.isEmpty {
                graph = SceneTopologyGraph.attachNeuralPriors(to: graph, mesh: meshSnap, roomPlanPriors: roomPriors)
            }
            guard !Task.isCancelled else { return }
            try? bundleStore.saveTopology(graph, for: scanID)
            await MainActor.run {
                guard let self, self.selectedScanID == scanID, self.activePoints.count == snapshot.count else {
                    return
                }
                self.activeTopology = graph
                self.isBuildingTopology = false
            }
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
            if let template = activeIFCTemplate {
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
            } else if let templateCRS = activeIFCTemplate?.defaultSpatialReference {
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
                    activeLabels = labels
                }
                if let crs = result.spatialReference {
                    updateSpatialReference(crs)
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

    func recomputeStructuralTopology() {
        let fallbackMinY = selectedScan?.bounds.minY
        let floorY = StructuralIntersectionEngine.finishedFloorElevation(from: activeGroups, fallbackMinY: fallbackMinY)
        activeEdges = StructuralIntersectionEngine.computeEdges(from: activeGroups)
        activeCorners = StructuralIntersectionEngine.computeCorners(from: activeGroups, floorElevationY: floorY)
        activeBanks = MEPPrimitiveEngine.detectParallelBanks(from: activeMEPRuns)
        let jobsite = selectedScan?.jobsite ?? JobsiteMetadata()
        var computedPens = MEPPrimitiveEngine.detectPenetrations(
            runs: activeMEPRuns,
            hostGroups: activeGroups,
            floorElevationY: floorY
        ).filter { !suppressedPenetrationKeys.contains($0.persistenceKey) }
        for i in 0 ..< computedPens.count {
            let key = computedPens[i].persistenceKey
            if let saved = activePenetrationProfiles[key] {
                computedPens[i].bimProfile = saved
            } else {
                computedPens[i].bimProfile = IFCBIMProfile.makeForPenetration(computedPens[i], sequenceIndex: i + 1, jobsite: jobsite)
            }
        }
        activePenetrations = computedPens
        activeRelationships = SpatialRelationshipEngine.inferRelationships(
            between: activeGroups,
            mepRuns: activeMEPRuns,
            banks: activeBanks,
            penetrations: activePenetrations
        )
    }

    func replaceMetadata(_ updated: ScanMetadata) {
        if let idx = scans.firstIndex(where: { $0.id == updated.id }) {
            scans[idx] = updated
        }
    }
}
