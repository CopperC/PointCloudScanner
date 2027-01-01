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
    private var activePenetrationProfiles: [String: IFCBIMProfile] = [:]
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

    public func ensureMeshAvailable() {
        guard activeMesh == nil, let scanID = selectedScanID, let topo = activeTopology else { return }
        let synthesized = ReconstructedMesh.synthesizeFromTopology(topo, points: activePoints)
        guard !synthesized.isEmpty else { return }
        activeMesh = synthesized
        meshRevision = UUID()
        try? store.saveMesh(synthesized, for: scanID)
    }

    public func bakeActiveMeshTexture() {
        guard let scanID = selectedScanID, !isBakingTexture else { return }
        if activeMesh == nil { ensureMeshAvailable() }
        guard let mesh = activeMesh, !mesh.isEmpty else {
            errorMessage = "No mesh available yet. Run topology or capture with LiDAR first."
            return
        }
        let keyframePairs: [(keyframe: PosedKeyframe, jpegData: Data)] = activeKeyframes.compactMap { kf in
            guard let data = try? Data(contentsOf: store.keyframeImageURL(for: scanID, filename: kf.filename)) else {
                return nil
            }
            return (kf, data)
        }
        guard !keyframePairs.isEmpty else {
            errorMessage = "No posed keyframe photos available to bake a texture atlas."
            return
        }
        isBakingTexture = true
        let bundleStore = store
        Task.detached(priority: .userInitiated) { [weak self] in
            let baked = MeshTextureBaker.bakeTextureAtlas(mesh: mesh, keyframes: keyframePairs, atlasSize: 1024)
            await MainActor.run {
                guard let self, self.selectedScanID == scanID else { return }
                self.isBakingTexture = false
                if let baked {
                    self.activeMesh = baked.mesh
                    self.activeMeshTextureJPEG = baked.atlasJPEGData
                    self.meshRevision = UUID()
                    try? bundleStore.saveMesh(baked.mesh, for: scanID)
                    try? bundleStore.saveMeshTexture(baked.atlasJPEGData, for: scanID)
                    self.statusMessage = "Baked \(baked.atlasWidth)×\(baked.atlasHeight) UV texture (\(baked.texturedTriangleCount) tris)"
                } else {
                    self.errorMessage = "Unable to bake UV texture from available keyframes."
                }
            }
        }
    }

    public func runVisionPriorEnrichment() {
        guard let scanID = selectedScanID, let topo = activeTopology, !isRunningVisionPriors else { return }
        let keyframePairs: [(keyframe: PosedKeyframe, jpegData: Data)] = activeKeyframes.compactMap { kf in
            guard let data = try? Data(contentsOf: store.keyframeImageURL(for: scanID, filename: kf.filename)) else {
                return nil
            }
            return (kf, data)
        }
        guard !keyframePairs.isEmpty else {
            statusMessage = "No posed keyframes available for Vision analysis."
            return
        }
        isRunningVisionPriors = true
        let meshSnap = activeMesh
        let roomPriors = activeRoomPlanPriors
        let bundleStore = store
        Task.detached(priority: .userInitiated) { [weak self] in
            let visualSigs = VisionPriorAnalyzer.enrichPatches(topo.patches, keyframes: keyframePairs)
            let enriched = SceneTopologyGraph.attachNeuralPriors(
                to: topo,
                mesh: meshSnap,
                roomPlanPriors: roomPriors,
                visualSignatures: visualSigs
            )
            try? bundleStore.saveTopology(enriched, for: scanID)
            await MainActor.run {
                guard let self, self.selectedScanID == scanID else { return }
                self.activeTopology = enriched
                self.isRunningVisionPriors = false
                self.statusMessage = "Enriched \(visualSigs.count) patch(es) with on-device Vision priors"
            }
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

    // MARK: - Reusable IFC Schema Templates

    @discardableResult
    public func importIFCSchemaTemplate(from url: URL) -> IFCSchemaTemplate? {
        let accessed = url.startAccessingSecurityScopedResource()
        defer {
            if accessed { url.stopAccessingSecurityScopedResource() }
        }
        do {
            let template = try IFCSchemaTemplateImporter.importTemplate(from: url)
            try store.saveIFCTemplate(template)
            ifcTemplates = store.loadIFCTemplates()
            setActiveIFCTemplate(id: template.id)
            statusMessage = "Imported template '\(template.name)' (\(template.propertyRules.count) rules)"
            return template
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }

    public func saveIFCTemplate(_ template: IFCSchemaTemplate) {
        do {
            try store.saveIFCTemplate(template)
            ifcTemplates = store.loadIFCTemplates()
            statusMessage = "Saved IFC template '\(template.name)'"
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func deleteIFCTemplate(id: UUID) {
        do {
            try store.deleteIFCTemplate(id: id)
            ifcTemplates.removeAll { $0.id == id }
            if activeIFCTemplateID == id {
                setActiveIFCTemplate(id: nil)
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func setActiveIFCTemplate(id: UUID?) {
        activeIFCTemplateID = id
        do {
            try store.saveActiveIFCTemplateID(id)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func applyIFCTemplate(_ template: IFCSchemaTemplate, overwriteExisting: Bool = false) {
        guard let scanID = selectedScanID else { return }
        let jobsite = selectedScan?.jobsite ?? JobsiteMetadata()
        let floorY = StructuralIntersectionEngine.finishedFloorElevation(from: activeGroups, fallbackMinY: selectedScan?.bounds.minY)
        var modifiedGroups = false
        var modifiedOpenings = false
        var modifiedMEP = false
        var modifiedPens = false

        for idx in activeGroups.indices {
            var group = activeGroups[idx]
            let existing = group.bimProfile ?? IFCBIMProfile.makeDefault(
                context: .init(groupID: group.id, semanticClass: group.semanticClass, sequenceIndex: idx + 1, planeSummary: group.planeSummary, jobsite: jobsite, floorElevationY: floorY)
            )
            group.bimProfile = template.apply(to: existing, semanticClass: group.semanticClass, overwriteExisting: overwriteExisting)
            activeGroups[idx] = group
            modifiedGroups = true
        }
        for idx in activeOpenings.indices {
            var op = activeOpenings[idx]
            let existing = op.bimProfile ?? IFCBIMProfile.makeForOpening(op, sequenceIndex: idx + 1, jobsite: jobsite)
            op.bimProfile = template.apply(to: existing, semanticClass: op.openingClass, overwriteExisting: overwriteExisting)
            activeOpenings[idx] = op
            modifiedOpenings = true
        }
        for idx in activeMEPRuns.indices {
            var run = activeMEPRuns[idx]
            let existing = run.bimProfile ?? IFCBIMProfile.makeForMEPRun(run, sequenceIndex: idx + 1, jobsite: jobsite)
            run.bimProfile = template.apply(to: existing, semanticClass: run.semanticClass, overwriteExisting: overwriteExisting)
            activeMEPRuns[idx] = run
            modifiedMEP = true
        }
        for idx in activePenetrations.indices {
            var pen = activePenetrations[idx]
            let existing = activePenetrationProfiles[pen.persistenceKey] ?? pen.bimProfile ?? IFCBIMProfile.makeForPenetration(pen, sequenceIndex: idx + 1, jobsite: jobsite)
            let updated = template.apply(to: existing, semanticClass: .penetration, overwriteExisting: overwriteExisting)
            pen.bimProfile = updated
            activePenetrationProfiles[pen.persistenceKey] = updated
            activePenetrations[idx] = pen
            modifiedPens = true
        }

        if let templateCRS = template.defaultSpatialReference,
           activeSpatialReference.loGeoRefLevel == .loGeoRef10 {
            updateSpatialReference(templateCRS)
        }

        do {
            if modifiedGroups { try store.saveGroups(activeGroups, for: scanID) }
            if modifiedOpenings { try store.saveOpenings(activeOpenings, for: scanID) }
            if modifiedMEP { try store.saveMEPRuns(activeMEPRuns, for: scanID) }
            if modifiedPens { try store.savePenetrationProfiles(activePenetrationProfiles, for: scanID) }
            recomputeStructuralTopology()
            statusMessage = "Applied IFC template '\(template.name)' to scan"
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func applyProcessing(options: ProcessingOptions) {
        guard let id = selectedScanID else { return }
        let processed = PointCloudProcessor.process(activePoints, options: options)
        guard !processed.isEmpty else {
            errorMessage = "Filter removed all points. Try widening the crop box or lowering thresholds."
            return
        }
        do {
            let updatedMeta = try store.saveEditedPoints(processed, for: id)
            let freshLabels = Array(repeating: SemanticClass.unclassified.rawValue, count: processed.count)
            let freshGroupIndices = Array(repeating: UInt16(0), count: processed.count)
            try store.saveLabels(freshLabels, for: id)
            try store.saveGroupIndices(freshGroupIndices, for: id)
            replaceMetadata(updatedMeta)
            activePoints = processed
            activeLabels = freshLabels
            activeGroupIndices = freshGroupIndices
            selectedGroupID = nil
            activeScanRevision = UUID()
            store.deleteTopology(for: id)
            rebuildActiveTopology(force: true)
            statusMessage = "Updated scan: \(processed.count.formatted()) points remaining"
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func previewIntegrityAutoCleanup(config: AutoCleanupConfig) -> AutoCleanupReport {
        IntegrityAutoCleaner.analyze(points: activePoints, labels: activeLabels, config: config)
    }

    @discardableResult
    public func runIntegrityAutoCleanup(config: AutoCleanupConfig) -> AutoCleanupReport? {
        guard let id = selectedScanID else { return nil }
        let report = IntegrityAutoCleaner.analyze(points: activePoints, labels: activeLabels, config: config)
        guard report.keptPointCount > 0 else {
            errorMessage = "Auto-cleanup would remove all points. Relax sensitivity settings."
            return nil
        }
        guard report.totalRemovedCount > 0 else {
            statusMessage = "Scan is already clean (0 noisy points detected)."
            return report
        }
        let cleaned = IntegrityAutoCleaner.apply(points: activePoints, labels: activeLabels, report: report)
        let keptGroupIndices = report.keptIndices.map { idx in
            idx < activeGroupIndices.count ? activeGroupIndices[idx] : UInt16(0)
        }
        do {
            let updatedMeta = try store.saveEditedPoints(cleaned.points, for: id)
            try store.saveLabels(cleaned.labels, for: id)
            try store.saveGroupIndices(keptGroupIndices, for: id)
            replaceMetadata(updatedMeta)
            activePoints = cleaned.points
            activeLabels = cleaned.labels
            activeGroupIndices = keptGroupIndices
            activeScanRevision = UUID()
            store.deleteTopology(for: id)
            rebuildActiveTopology(force: true)
            statusMessage = "Auto-cleaned \(report.totalRemovedCount.formatted()) noisy points (0 raw coordinates altered)"
            return report
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }

    @discardableResult
    public func runSubmapLoopClosureStitch() -> SubmapStitchReport? {
        guard let id = selectedScanID, !activePoints.isEmpty else { return nil }
        let result = SubmapLoopClosureStitcher.stitch(points: activePoints)
        let report = result.report
        if !report.didImprove {
            statusMessage = String(
                format: "Submap stitch: %.1f mm wall RMS unchanged (%d submap(s)).",
                report.beforeWallRMSmm,
                report.submapCount
            )
            return report
        }
        do {
            var updatedMeta = try store.saveEditedPoints(result.points, for: id)
            var quality = updatedMeta.captureQuality ?? CaptureQualitySummary()
            quality.submapStitchBeforeRMSmm = report.beforeWallRMSmm
            quality.submapStitchAfterRMSmm = report.afterWallRMSmm
            updatedMeta.captureQuality = quality
            try store.saveMetadata(updatedMeta)
            replaceMetadata(updatedMeta)
            activePoints = result.points
            activeScanRevision = UUID()
            store.deleteTopology(for: id)
            rebuildActiveTopology(force: true)
            statusMessage = String(
                format: "Stitched %d submaps: wall RMS %.1f mm → %.1f mm (raw preserved)",
                report.submapCount,
                report.beforeWallRMSmm,
                report.afterWallRMSmm
            )
            return report
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }

    // MARK: - Phase C: Unified Reference IFC, Scan-to-IFC Alignment & USIBD LOA QA

    public func importUnifiedReferenceIFC(from url: URL) {
        guard let id = selectedScanID else { return }
        let didAccess = url.startAccessingSecurityScopedResource()
        defer { if didAccess { url.stopAccessingSecurityScopedResource() } }
        do {
            let data = try Data(contentsOf: url)
            let (template, model) = try ReferenceIFCGeometryParser.importUnified(
                from: data,
                sourceFilename: url.lastPathComponent
            )
            try store.saveIFCTemplate(template)
            activeIFCTemplateID = template.id
            try store.saveActiveIFCTemplateID(template.id)
            if !ifcTemplates.contains(where: { $0.id == template.id }) {
                ifcTemplates.insert(template, at: 0)
            }
            if !model.isEmpty {
                try store.saveReferenceBIM(model, for: id)
                activeReferenceBIM = model
                activeQAReport = nil
                lastAlignmentResult = nil
                statusMessage = "Loaded '\(url.lastPathComponent)': \(model.elements.count) 3D IFC elements (\(model.totalTriangleCount) tris) + schema template."
            } else {
                statusMessage = "Imported schema template '\(template.name)' (0 3D solids found)."
            }
        } catch {
            errorMessage = "IFC import failed: \(error.localizedDescription)"
        }
    }

    @discardableResult
    public func runScanToBIMAutoAlignment() -> ScanToBIMAlignmentResult? {
        guard let id = selectedScanID, let refModel = activeReferenceBIM, !refModel.isEmpty, !activePoints.isEmpty else {
            return nil
        }
        let result = ScanToBIMAlignmentEngine.align(scanPoints: activePoints, to: refModel)
        lastAlignmentResult = result
        guard result.didImprove else {
            statusMessage = String(format: "Scan already aligned to IFC (RMS %.1f mm).", result.beforeRMSmm)
            return result
        }
        let alignedPoints = ScanToBIMAlignmentEngine.apply(transform: result.transform, to: activePoints)
        do {
            let updatedMeta = try store.saveEditedPoints(alignedPoints, for: id)
            replaceMetadata(updatedMeta)
            activePoints = alignedPoints
            activeScanRevision = UUID()
            store.deleteTopology(for: id)
            rebuildActiveTopology(force: true)
            statusMessage = String(
                format: "Aligned scan to IFC: %.1f → %.1f mm RMS (yaw %.1f°, shift %.2f m)",
                result.beforeRMSmm,
                result.afterRMSmm,
                result.yawDeltaDegrees,
                result.translationDeltaMeters
            )
            return result
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }

    @discardableResult
    public func runScanToBIMDeviationQA(customToleranceMeters: Float? = nil) -> ScanToBIMQAReport? {
        guard let id = selectedScanID, let refModel = activeReferenceBIM, !refModel.isEmpty else {
            return nil
        }
        let cfg = DeviationLOAConfig(customToleranceMeters: customToleranceMeters)
        let report = DeviationLOAEngine.evaluate(
            scanPoints: activePoints,
            reference: refModel,
            keyframes: activeKeyframes,
            config: cfg
        )
        activeQAReport = report
        do {
            try store.saveQAReport(report, for: id)
        } catch {
            errorMessage = error.localizedDescription
        }
        statusMessage = String(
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

    public func classifySelection(
        indices: [Int],
        as semanticClass: SemanticClass,
        groupName: String,
        planeSummary: PlanarObjectSummary?,
        flatnessRMSMeters: Float? = nil
    ) {
        guard let id = selectedScanID, !indices.isEmpty else { return }
        var updatedLabels = activeLabels.count == activePoints.count
            ? activeLabels
            : Array(repeating: SemanticClass.unclassified.rawValue, count: activePoints.count)
        var updatedGroupIndices = activeGroupIndices.count == activePoints.count
            ? activeGroupIndices
            : Array(repeating: UInt16(0), count: activePoints.count)

        // Shift existing 1-based group ownership IDs up by 1 since the new group is inserted at index 0.
        for i in 0 ..< updatedGroupIndices.count where updatedGroupIndices[i] > 0 {
            if updatedGroupIndices[i] < UInt16.max {
                updatedGroupIndices[i] += 1
            }
        }

        for idx in indices where idx < updatedLabels.count {
            updatedLabels[idx] = semanticClass.rawValue
            updatedGroupIndices[idx] = 1
        }

        let selectedPts = indices.compactMap { $0 < activePoints.count ? activePoints[$0] : nil }
        let groupBounds = BoundingBox3D.compute(from: selectedPts)

        let groupID = UUID()
        let seq = activeGroups.filter { $0.semanticClass == semanticClass }.count + 1
        let floorY = StructuralIntersectionEngine.finishedFloorElevation(from: activeGroups, fallbackMinY: selectedScan?.bounds.minY)
        var bimProfile = IFCBIMProfile.makeDefault(
            context: IFCBIMProfile.BuildContext(
                groupID: groupID,
                semanticClass: semanticClass,
                sequenceIndex: seq,
                planeSummary: planeSummary,
                jobsite: selectedScan?.jobsite ?? JobsiteMetadata(),
                floorElevationY: floorY,
                flatnessRMSMeters: flatnessRMSMeters
            )
        )
        if let template = activeIFCTemplate {
            bimProfile = template.apply(to: bimProfile, semanticClass: semanticClass, overwriteExisting: false)
        }

        let trimmedName = groupName.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedName = trimmedName.isEmpty
            ? IFCBIMProfile.defaultGroupName(semanticClass: semanticClass, predefinedType: bimProfile.predefinedType, mark: bimProfile.tag)
            : trimmedName
        let group = PointGroup(
            id: groupID,
            name: resolvedName,
            semanticClass: semanticClass,
            primitiveKind: .plane,
            pointCount: indices.count,
            bounds: groupBounds,
            planeSummary: planeSummary,
            bimProfile: bimProfile
        )

        var updatedGroups = activeGroups
        updatedGroups.insert(group, at: 0)

        do {
            try store.saveLabels(updatedLabels, for: id)
            try store.saveGroupIndices(updatedGroupIndices, for: id)
            try store.saveGroups(updatedGroups, for: id)
            activeLabels = updatedLabels
            activeGroupIndices = updatedGroupIndices
            activeGroups = updatedGroups
            selectedGroupID = group.id
            recomputeStructuralTopology()
            statusMessage = "Classified \(indices.count.formatted()) points as \(resolvedName)"
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Lazily constructs and persists an IFC4/Revit BIM profile for legacy groups missing `bimProfile`,
    /// and refreshes wall quantities against hosted openings/penetrations.
    @discardableResult
    public func ensureBIMProfile(for groupID: UUID) -> PointGroup? {
        guard let idx = activeGroups.firstIndex(where: { $0.id == groupID }) else { return nil }
        var group = activeGroups[idx]
        let deductedArea = hostedOpeningArea(for: group)
        if var profile = group.bimProfile {
            profile.refreshWallQuantities(from: group.planeSummary, deductedOpeningAreaSqM: deductedArea)
            group.bimProfile = profile
        } else {
            let seq = activeGroups.filter { $0.semanticClass == group.semanticClass }.firstIndex(where: { $0.id == group.id }).map { $0 + 1 } ?? 1
            let floorY = StructuralIntersectionEngine.finishedFloorElevation(from: activeGroups, fallbackMinY: selectedScan?.bounds.minY)
            group.bimProfile = IFCBIMProfile.makeDefault(
                context: IFCBIMProfile.BuildContext(
                    groupID: group.id,
                    semanticClass: group.semanticClass,
                    sequenceIndex: seq,
                    planeSummary: group.planeSummary,
                    jobsite: selectedScan?.jobsite ?? JobsiteMetadata(),
                    floorElevationY: floorY,
                    deductedOpeningAreaSqM: deductedArea
                )
            )
        }
        updateGroup(group)
        return group
    }

    public func applyWallPreset(_ preset: RevitWallAssemblyPreset, to groupID: UUID) {
        guard let idx = activeGroups.firstIndex(where: { $0.id == groupID }) else { return }
        var group = activeGroups[idx]
        guard group.semanticClass == .wall, var profile = group.bimProfile else { return }
        profile.applyAssemblyPreset(preset)
        profile.refreshWallQuantities(from: group.planeSummary, deductedOpeningAreaSqM: hostedOpeningArea(for: group))
        group.bimProfile = profile
        updateGroup(group)
    }

    public func updateGroup(_ updated: PointGroup) {
        guard let scanID = selectedScanID,
              let idx = activeGroups.firstIndex(where: { $0.id == updated.id }) else {
            return
        }
        var copy = updated
        if copy.semanticClass == .wall, var profile = copy.bimProfile {
            profile.refreshWallQuantities(from: copy.planeSummary, deductedOpeningAreaSqM: hostedOpeningArea(for: copy))
            copy.bimProfile = profile
        }
        activeGroups[idx] = copy
        recomputeStructuralTopology()
        do {
            try store.saveGroups(activeGroups, for: scanID)
            statusMessage = "Saved BIM data for \(copy.name)"
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func hostedOpenings(for group: PointGroup) -> [WallOpening3D] {
        activeOpenings.filter { opening in
            opening.parentWallGroupID == group.id || opening.parentWallName == group.name
        }
    }

    public func hostedPenetrations(for group: PointGroup) -> [Penetration3D] {
        activePenetrations.filter { pen in
            pen.hostPlaneName == group.name
        }
    }

    private func hostedOpeningArea(for group: PointGroup) -> Float {
        let openingsArea = hostedOpenings(for: group).reduce(Float(0)) { $0 + $1.areaSquareMeters }
        let penArea = hostedPenetrations(for: group).reduce(Float(0)) { sum, pen in
            let r = max(0.01, pen.openingDiameterOrWidthMeters * 0.5)
            return sum + (.pi * r * r)
        }
        return openingsArea + penArea
    }

    public func saveMEPRun(_ run: MEPRunPrimitive3D) {
        guard let id = selectedScanID else { return }
        var enriched = run
        if enriched.bimProfile == nil {
            let seq = activeMEPRuns.filter { $0.semanticClass == run.semanticClass }.count + 1
            var created = IFCBIMProfile.makeForMEPRun(enriched, sequenceIndex: seq, jobsite: selectedScan?.jobsite ?? JobsiteMetadata())
            if let template = activeIFCTemplate {
                created = template.apply(to: created, semanticClass: run.semanticClass, overwriteExisting: false)
            }
            enriched.bimProfile = created
        }
        var updated = activeMEPRuns
        updated.append(enriched)
        do {
            try store.saveMEPRuns(updated, for: id)
            activeMEPRuns = updated
            selectedBIMTarget = .mepRun(enriched.id)
            recomputeStructuralTopology()
            statusMessage = "Added \(enriched.name) (\(enriched.tradeSizeLabel))"
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func updateMEPRun(_ updated: MEPRunPrimitive3D) {
        guard let scanID = selectedScanID,
              let idx = activeMEPRuns.firstIndex(where: { $0.id == updated.id }) else {
            return
        }
        activeMEPRuns[idx] = updated
        recomputeStructuralTopology()
        do {
            try store.saveMEPRuns(activeMEPRuns, for: scanID)
            statusMessage = "Saved IFC data for \(updated.name)"
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func updateOpening(_ updated: WallOpening3D) {
        guard let scanID = selectedScanID,
              let idx = activeOpenings.firstIndex(where: { $0.id == updated.id }) else {
            return
        }
        activeOpenings[idx] = updated
        // Refresh parent wall quantities if it tracks this opening
        if let wallIdx = activeGroups.firstIndex(where: { $0.id == updated.parentWallGroupID || $0.name == updated.parentWallName }),
           var profile = activeGroups[wallIdx].bimProfile {
            profile.refreshWallQuantities(
                from: activeGroups[wallIdx].planeSummary,
                deductedOpeningAreaSqM: hostedOpeningArea(for: activeGroups[wallIdx])
            )
            activeGroups[wallIdx].bimProfile = profile
            try? store.saveGroups(activeGroups, for: scanID)
        }
        do {
            try store.saveOpenings(activeOpenings, for: scanID)
            statusMessage = "Saved IFC data for \(updated.name)"
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func updatePenetration(_ updated: Penetration3D) {
        guard let scanID = selectedScanID,
              let idx = activePenetrations.firstIndex(where: { $0.id == updated.id }) else {
            return
        }
        activePenetrations[idx] = updated
        if let profile = updated.bimProfile {
            activePenetrationProfiles[updated.persistenceKey] = profile
        }
        do {
            try store.savePenetrationProfiles(activePenetrationProfiles, for: scanID)
            statusMessage = "Saved IFC data for penetration \(updated.mepRunName)"
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Batch-commits user-approved Auto-Classify staging candidates into the active scan bundle.
    public func commitAutoClassifyCandidates(_ candidates: [AutoClassifyCandidate]) {
        guard let scanID = selectedScanID else { return }
        let selected = candidates.filter(\.isSelected)
        guard !selected.isEmpty else { return }

        var newGroups: [PointGroup] = []
        var newGroupPointIndices: [[Int]] = []
        var newOpenings: [WallOpening3D] = []
        var newMEPRuns: [MEPRunPrimitive3D] = []
        var newPenProfiles = activePenetrationProfiles

        for cand in selected {
            switch cand.payload {
            case let .planarGroup(group, indices):
                var resolvedGroup = group
                if let template = activeIFCTemplate, let p = resolvedGroup.bimProfile {
                    resolvedGroup.bimProfile = template.apply(to: p, semanticClass: resolvedGroup.semanticClass, overwriteExisting: false)
                }
                newGroups.append(resolvedGroup)
                newGroupPointIndices.append(indices)
            case var .opening(opening):
                if let template = activeIFCTemplate, let p = opening.bimProfile {
                    opening.bimProfile = template.apply(to: p, semanticClass: opening.openingClass, overwriteExisting: false)
                }
                newOpenings.append(opening)
            case var .mepRun(run, _):
                if let template = activeIFCTemplate, let p = run.bimProfile {
                    run.bimProfile = template.apply(to: p, semanticClass: run.semanticClass, overwriteExisting: false)
                }
                newMEPRuns.append(run)
            case let .penetration(pen):
                if var profile = pen.bimProfile {
                    if let template = activeIFCTemplate {
                        profile = template.apply(to: profile, semanticClass: .penetration, overwriteExisting: false)
                    }
                    newPenProfiles[pen.persistenceKey] = profile
                }
            }
        }

        var updatedLabels = activeLabels.count == activePoints.count
            ? activeLabels
            : Array(repeating: SemanticClass.unclassified.rawValue, count: activePoints.count)
        var updatedGroupIDs = activeGroupIndices.count == activePoints.count
            ? activeGroupIndices
            : Array(repeating: UInt16(0), count: activePoints.count)

        let shift = newGroups.count
        if shift > 0 {
            for i in 0 ..< updatedGroupIDs.count where updatedGroupIDs[i] > 0 {
                let bumped = Int(updatedGroupIDs[i]) + shift
                updatedGroupIDs[i] = UInt16(min(Int(UInt16.max), bumped))
            }
            for (offset, indices) in newGroupPointIndices.enumerated() {
                let encoded = UInt16(min(Int(UInt16.max), offset + 1))
                let semRaw = newGroups[offset].semanticClass.rawValue
                for idx in indices where idx >= 0 && idx < updatedLabels.count {
                    updatedLabels[idx] = semRaw
                    updatedGroupIDs[idx] = encoded
                }
            }
        }

        let updatedGroups = newGroups + activeGroups
        let updatedOpenings = activeOpenings + newOpenings
        let updatedMEPRuns = activeMEPRuns + newMEPRuns

        do {
            if shift > 0 {
                try store.saveLabels(updatedLabels, for: scanID)
                try store.saveGroupIndices(updatedGroupIDs, for: scanID)
                try store.saveGroups(updatedGroups, for: scanID)
                activeLabels = updatedLabels
                activeGroupIndices = updatedGroupIDs
                activeGroups = updatedGroups
            }
            if !newOpenings.isEmpty {
                try store.saveOpenings(updatedOpenings, for: scanID)
                activeOpenings = updatedOpenings
            }
            if !newMEPRuns.isEmpty {
                try store.saveMEPRuns(updatedMEPRuns, for: scanID)
                activeMEPRuns = updatedMEPRuns
            }
            if !newPenProfiles.isEmpty {
                try store.savePenetrationProfiles(newPenProfiles, for: scanID)
                activePenetrationProfiles = newPenProfiles
            }
            recomputeStructuralTopology()
            // Refresh wall quantities against newly hosted openings/penetrations
            var refreshed = false
            for idx in activeGroups.indices where activeGroups[idx].semanticClass == .wall {
                if var profile = activeGroups[idx].bimProfile {
                    profile.refreshWallQuantities(
                        from: activeGroups[idx].planeSummary,
                        deductedOpeningAreaSqM: hostedOpeningArea(for: activeGroups[idx])
                    )
                    activeGroups[idx].bimProfile = profile
                    refreshed = true
                }
            }
            if refreshed {
                try store.saveGroups(activeGroups, for: scanID)
            }
            if let first = newGroups.first {
                selectedBIMTarget = .group(first.id)
            }
            statusMessage = "Committed \(selected.count) auto-classified object\(selected.count == 1 ? "" : "s")"
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Applies a selective Revit-style `BIMBulkPatch` across any combination of BIM target types.
    public func applyBulkBIMPatch(_ patch: BIMBulkPatch, to targets: [SelectableBIMTarget]) {
        guard let scanID = selectedScanID, !targets.isEmpty, patch.hasAnyChanges else { return }
        let targetSet = Set(targets)
        let jobsite = selectedScan?.jobsite ?? JobsiteMetadata()
        let floorY = StructuralIntersectionEngine.finishedFloorElevation(from: activeGroups, fallbackMinY: selectedScan?.bounds.minY)
        var modifiedGroups = false
        var modifiedOpenings = false
        var modifiedMEP = false
        var modifiedPens = false

        for idx in activeGroups.indices where targetSet.contains(.group(activeGroups[idx].id)) {
            var group = activeGroups[idx]
            let existing = group.bimProfile ?? IFCBIMProfile.makeDefault(
                context: IFCBIMProfile.BuildContext(
                    groupID: group.id,
                    semanticClass: group.semanticClass,
                    sequenceIndex: idx + 1,
                    planeSummary: group.planeSummary,
                    jobsite: jobsite,
                    floorElevationY: floorY
                )
            )
            var updatedProfile = BIMBulkEditEngine.apply(patch: patch, to: existing, semanticClass: group.semanticClass)
            if group.semanticClass == .wall {
                updatedProfile.refreshWallQuantities(from: group.planeSummary, deductedOpeningAreaSqM: hostedOpeningArea(for: group))
            }
            group.bimProfile = updatedProfile
            activeGroups[idx] = group
            modifiedGroups = true
        }

        for idx in activeOpenings.indices where targetSet.contains(.opening(activeOpenings[idx].id)) {
            var op = activeOpenings[idx]
            let existing = op.bimProfile ?? IFCBIMProfile.makeForOpening(op, sequenceIndex: idx + 1, jobsite: jobsite)
            op.bimProfile = BIMBulkEditEngine.apply(patch: patch, to: existing, semanticClass: op.openingClass)
            activeOpenings[idx] = op
            modifiedOpenings = true
        }

        for idx in activeMEPRuns.indices where targetSet.contains(.mepRun(activeMEPRuns[idx].id)) {
            var run = activeMEPRuns[idx]
            let existing = run.bimProfile ?? IFCBIMProfile.makeForMEPRun(run, sequenceIndex: idx + 1, jobsite: jobsite)
            run.bimProfile = BIMBulkEditEngine.apply(patch: patch, to: existing, semanticClass: run.semanticClass)
            activeMEPRuns[idx] = run
            modifiedMEP = true
        }

        for idx in activePenetrations.indices where targetSet.contains(.penetration(activePenetrations[idx].id)) {
            var pen = activePenetrations[idx]
            let existing = activePenetrationProfiles[pen.persistenceKey] ?? pen.bimProfile ?? IFCBIMProfile.makeForPenetration(pen, sequenceIndex: idx + 1, jobsite: jobsite)
            let updatedProfile = BIMBulkEditEngine.apply(patch: patch, to: existing, semanticClass: .penetration)
            pen.bimProfile = updatedProfile
            activePenetrationProfiles[pen.persistenceKey] = updatedProfile
            activePenetrations[idx] = pen
            modifiedPens = true
        }

        do {
            if modifiedGroups { try store.saveGroups(activeGroups, for: scanID) }
            if modifiedOpenings { try store.saveOpenings(activeOpenings, for: scanID) }
            if modifiedMEP { try store.saveMEPRuns(activeMEPRuns, for: scanID) }
            if modifiedPens { try store.savePenetrationProfiles(activePenetrationProfiles, for: scanID) }
            recomputeStructuralTopology()
            statusMessage = "Updated BIM data for \(targets.count) object\(targets.count == 1 ? "" : "s")"
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Atomic non-destructive batch deletion of IFC objects (Groups, Openings, MEP Runs, Penetrations).
    /// All raw scan points remain 100% intact; deleted group point labels reset to `.unclassified`.
    public func deleteBIMTargets(_ targets: [SelectableBIMTarget]) {
        guard let scanID = selectedScanID, !targets.isEmpty else { return }

        var removeGroupIDs = Set<UUID>()
        var removeOpeningIDs = Set<UUID>()
        var removeMEPIDs = Set<UUID>()
        var removePenIDs = Set<UUID>()

        for target in targets {
            switch target {
            case let .group(id): removeGroupIDs.insert(id)
            case let .opening(id): removeOpeningIDs.insert(id)
            case let .mepRun(id): removeMEPIDs.insert(id)
            case let .penetration(id): removePenIDs.insert(id)
            }
        }

        var removedCount = 0
        var modifiedGroups = false
        var modifiedOpenings = false
        var modifiedMEP = false
        var modifiedPens = false

        // 1. Planar Groups: remove entries & remap group_ids.bin + reset labels to .unclassified in ONE pass
        if !removeGroupIDs.isEmpty {
            var remap: [UInt16: UInt16] = [0: 0]
            var keptGroups: [PointGroup] = []
            for (idx, group) in activeGroups.enumerated() {
                let oldEncoded = UInt16(idx + 1)
                if removeGroupIDs.contains(group.id) {
                    remap[oldEncoded] = 0
                    removedCount += 1
                    modifiedGroups = true
                } else {
                    keptGroups.append(group)
                    remap[oldEncoded] = UInt16(keptGroups.count)
                }
            }
            if modifiedGroups {
                activeGroups = keptGroups
                let count = min(activeGroupIndices.count, activeLabels.count)
                for i in 0 ..< count {
                    let oldID = activeGroupIndices[i]
                    if oldID > 0 {
                        let newID = remap[oldID] ?? 0
                        activeGroupIndices[i] = newID
                        if newID == 0 {
                            activeLabels[i] = SemanticClass.unclassified.rawValue
                        }
                    }
                }
                if case let .group(selID) = selectedBIMTarget, removeGroupIDs.contains(selID) {
                    selectedBIMTarget = nil
                }
            }
        }

        // 2. Hosted Openings
        if !removeOpeningIDs.isEmpty {
            let before = activeOpenings.count
            activeOpenings.removeAll { removeOpeningIDs.contains($0.id) }
            let delta = before - activeOpenings.count
            if delta > 0 {
                removedCount += delta
                modifiedOpenings = true
                if case let .opening(selID) = selectedBIMTarget, removeOpeningIDs.contains(selID) {
                    selectedBIMTarget = nil
                }
            }
        }

        // 3. MEP Runs
        if !removeMEPIDs.isEmpty {
            let before = activeMEPRuns.count
            activeMEPRuns.removeAll { removeMEPIDs.contains($0.id) }
            let delta = before - activeMEPRuns.count
            if delta > 0 {
                removedCount += delta
                modifiedMEP = true
                if case let .mepRun(selID) = selectedBIMTarget, removeMEPIDs.contains(selID) {
                    selectedBIMTarget = nil
                }
            }
        }

        // 4. Penetrations (persisted suppression list so recomputeStructuralTopology keeps them hidden)
        if !removePenIDs.isEmpty {
            for pen in activePenetrations where removePenIDs.contains(pen.id) {
                suppressedPenetrationKeys.insert(pen.persistenceKey)
                activePenetrationProfiles.removeValue(forKey: pen.persistenceKey)
                removedCount += 1
                modifiedPens = true
                if case let .penetration(selID) = selectedBIMTarget, selID == pen.id {
                    selectedBIMTarget = nil
                }
            }
        }

        guard removedCount > 0 else { return }
        recomputeStructuralTopology()

        // Refresh wall net areas if openings/penetrations changed
        if modifiedOpenings || modifiedPens {
            for idx in activeGroups.indices where activeGroups[idx].semanticClass == .wall {
                if var profile = activeGroups[idx].bimProfile {
                    profile.refreshWallQuantities(
                        from: activeGroups[idx].planeSummary,
                        deductedOpeningAreaSqM: hostedOpeningArea(for: activeGroups[idx])
                    )
                    activeGroups[idx].bimProfile = profile
                    modifiedGroups = true
                }
            }
        }

        do {
            if modifiedGroups {
                try store.saveGroups(activeGroups, for: scanID)
                try store.saveGroupIndices(activeGroupIndices, for: scanID)
                try store.saveLabels(activeLabels, for: scanID)
            }
            if modifiedOpenings { try store.saveOpenings(activeOpenings, for: scanID) }
            if modifiedMEP { try store.saveMEPRuns(activeMEPRuns, for: scanID) }
            if modifiedPens {
                try store.saveSuppressedPenetrations(suppressedPenetrationKeys, for: scanID)
                try store.savePenetrationProfiles(activePenetrationProfiles, for: scanID)
            }
            statusMessage = "Removed \(removedCount) IFC object\(removedCount == 1 ? "" : "s") — all \(activePoints.count.formatted()) scan points kept"
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func clearAllIFCObjectsKeepingPoints() {
        var allTargets: [SelectableBIMTarget] = []
        allTargets.append(contentsOf: activeGroups.map { .group($0.id) })
        allTargets.append(contentsOf: activeOpenings.map { .opening($0.id) })
        allTargets.append(contentsOf: activeMEPRuns.map { .mepRun($0.id) })
        allTargets.append(contentsOf: activePenetrations.map { .penetration($0.id) })
        deleteBIMTargets(allTargets)
    }

    public func reclassifyGroup(id groupID: UUID, to newClass: SemanticClass) {
        guard let scanID = selectedScanID,
              let idx = activeGroups.firstIndex(where: { $0.id == groupID }) else {
            return
        }
        var group = activeGroups[idx]
        group.semanticClass = newClass
        let encoded = UInt16(idx + 1)
        var updatedLabels = activeLabels.count == activePoints.count
            ? activeLabels
            : Array(repeating: SemanticClass.unclassified.rawValue, count: activePoints.count)
        if activeGroupIndices.count == activePoints.count {
            for i in 0 ..< activeGroupIndices.count where activeGroupIndices[i] == encoded {
                updatedLabels[i] = newClass.rawValue
            }
        }
        let floorY = StructuralIntersectionEngine.finishedFloorElevation(from: activeGroups, fallbackMinY: selectedScan?.bounds.minY)
        let jobsite = selectedScan?.jobsite ?? JobsiteMetadata()
        if var profile = group.bimProfile {
            profile.reclassify(to: newClass, planeSummary: group.planeSummary, jobsite: jobsite, floorElevationY: floorY)
            group.bimProfile = profile
        } else {
            let seq = activeGroups.filter { $0.semanticClass == newClass }.count + 1
            group.bimProfile = IFCBIMProfile.makeDefault(
                context: IFCBIMProfile.BuildContext(
                    groupID: group.id,
                    semanticClass: newClass,
                    sequenceIndex: seq,
                    planeSummary: group.planeSummary,
                    jobsite: jobsite,
                    floorElevationY: floorY
                )
            )
        }
        activeGroups[idx] = group
        activeLabels = updatedLabels
        recomputeStructuralTopology()
        do {
            try store.saveLabels(updatedLabels, for: scanID)
            try store.saveGroups(activeGroups, for: scanID)
            statusMessage = "Reclassified \(group.name) to \(newClass.ifcDisplayTitle)"
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func deleteMEPRun(id runID: UUID) {
        guard let scanID = selectedScanID else { return }
        if case let .mepRun(selID) = selectedBIMTarget, selID == runID {
            selectedBIMTarget = nil
        }
        activeMEPRuns.removeAll { $0.id == runID }
        recomputeStructuralTopology()
        do {
            try store.saveMEPRuns(activeMEPRuns, for: scanID)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Fits the Mechanical Room demo's 3-conduit bank, 4" pipe, rectangular HVAC duct, and back/side walls
    /// so field crews can immediately explore banks, OC spacing, and wall penetrations.
    public func runDemoMEPExtraction() {
        guard let id = selectedScanID else { return }
        let floorY = StructuralIntersectionEngine.finishedFloorElevation(from: activeGroups, fallbackMinY: selectedScan?.bounds.minY) ?? 0.0
        var newRuns: [MEPRunPrimitive3D] = []

        // 3 parallel conduits along Z penetrating back wall
        for (i, cx) in [Float(-0.36), Float(-0.24), Float(-0.12)].enumerated() {
            let seeds: [SIMD3<Float>] = [
                SIMD3<Float>(cx, 2.05 + 0.022, -1.2),
                SIMD3<Float>(cx + 0.022, 2.05, -0.4),
                SIMD3<Float>(cx, 2.05 - 0.022, 0.3),
                SIMD3<Float>(cx - 0.022, 2.05, 0.9),
            ]
            if let run = try? MEPPrimitiveEngine.fitCylinder(
                pickedPoints: seeds,
                in: activePoints,
                semanticClass: .conduit,
                name: "Conduit C\(i + 1)",
                floorElevationY: floorY
            ) {
                newRuns.append(run)
            }
        }

        // 4" Pipe along X penetrating left wall
        let pipeSeeds: [SIMD3<Float>] = [
            SIMD3<Float>(-1.6, 2.25 + 0.057, -0.75),
            SIMD3<Float>(-0.8, 2.25, -0.75 + 0.057),
            SIMD3<Float>(0.0, 2.25 - 0.057, -0.75),
            SIMD3<Float>(0.9, 2.25, -0.75 - 0.057),
        ]
        if let pipe = try? MEPPrimitiveEngine.fitCylinder(
            pickedPoints: pipeSeeds,
            in: activePoints,
            semanticClass: .pipe,
            name: "Main 4\" Pipe",
            floorElevationY: floorY
        ) {
            newRuns.append(pipe)
        }

        // Rectangular HVAC Duct along X penetrating right wall
        let ductSeeds: [SIMD3<Float>] = [
            SIMD3<Float>(-0.9, 2.35, 0.45),
            SIMD3<Float>(0.0, 2.05, 0.45),
            SIMD3<Float>(0.8, 2.20, 0.675),
            SIMD3<Float>(1.5, 2.20, 0.225),
        ]
        if let duct = try? MEPPrimitiveEngine.fitRectangularDuct(
            pickedPoints: ductSeeds,
            in: activePoints,
            name: "Supply Duct",
            floorElevationY: floorY
        ) {
            newRuns.append(duct)
        }

        // Tag each extracted demo MEP run with a full IFC4 / APS profile
        let jobsite = selectedScan?.jobsite ?? JobsiteMetadata()
        for idx in 0 ..< newRuns.count {
            let seq = newRuns[0 ... idx].filter { $0.semanticClass == newRuns[idx].semanticClass }.count
            newRuns[idx].bimProfile = IFCBIMProfile.makeForMEPRun(newRuns[idx], sequenceIndex: seq, jobsite: jobsite)
        }

        // Also seed back/left/right wall planes with standard IFC naming if none classified yet
        var updatedGroups = activeGroups
        if !updatedGroups.contains(where: { $0.semanticClass == .wall }) {
            let halfW: Float = 2.2
            let halfD: Float = 1.8
            let wallSpecs: [(String, BoundingBox3D, PlanarObjectSummary)] = [
                (
                    "IfcWall [STANDARD] - W-01",
                    BoundingBox3D(min: SIMD3(-halfW, 0, -halfD - 0.05), max: SIMD3(halfW, 2.65, -halfD + 0.05)),
                    {
                        var s = PlanarObjectSummary(origin: SIMD3(0, 1.325, -halfD), normal: SIMD3(0, 0, 1), widthMeters: 4.4, heightMeters: 2.65, depthThicknessMeters: 0.03)
                        s.setLocalFrame(axisU: SIMD3(1, 0, 0), axisV: SIMD3(0, 1, 0), uRange: -halfW ... halfW, vRange: -1.325 ... 1.325)
                        return s
                    }()
                ),
                (
                    "IfcWall [STANDARD] - W-02",
                    BoundingBox3D(min: SIMD3(-halfW - 0.05, 0, -halfD), max: SIMD3(-halfW + 0.05, 2.65, halfD)),
                    {
                        var s = PlanarObjectSummary(origin: SIMD3(-halfW, 1.325, 0), normal: SIMD3(1, 0, 0), widthMeters: 3.6, heightMeters: 2.65, depthThicknessMeters: 0.03)
                        s.setLocalFrame(axisU: SIMD3(0, 0, -1), axisV: SIMD3(0, 1, 0), uRange: -halfD ... halfD, vRange: -1.325 ... 1.325)
                        return s
                    }()
                ),
                (
                    "IfcWall [STANDARD] - W-03",
                    BoundingBox3D(min: SIMD3(halfW - 0.05, 0, -halfD), max: SIMD3(halfW + 0.05, 2.65, halfD)),
                    {
                        var s = PlanarObjectSummary(origin: SIMD3(halfW, 1.325, 0), normal: SIMD3(-1, 0, 0), widthMeters: 3.6, heightMeters: 2.65, depthThicknessMeters: 0.03)
                        s.setLocalFrame(axisU: SIMD3(0, 0, 1), axisV: SIMD3(0, 1, 0), uRange: -halfD ... halfD, vRange: -1.325 ... 1.325)
                        return s
                    }()
                ),
            ]
            for (idx, spec) in wallSpecs.enumerated() {
                let gID = UUID()
                let profile = IFCBIMProfile.makeDefault(
                    context: IFCBIMProfile.BuildContext(
                        groupID: gID,
                        semanticClass: .wall,
                        sequenceIndex: idx + 1,
                        planeSummary: spec.2,
                        jobsite: jobsite,
                        floorElevationY: floorY
                    )
                )
                updatedGroups.append(PointGroup(
                    id: gID,
                    name: spec.0,
                    semanticClass: .wall,
                    pointCount: 1,
                    bounds: spec.1,
                    planeSummary: spec.2,
                    bimProfile: profile
                ))
            }
        }

        do {
            try store.saveGroups(updatedGroups, for: id)
            try store.saveMEPRuns(newRuns, for: id)
            activeGroups = updatedGroups
            activeMEPRuns = newRuns
            recomputeStructuralTopology()
            statusMessage = "Extracted \(newRuns.count) MEP runs, \(activeBanks.count) bank(s), \(activePenetrations.count) penetration(s)"
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    @discardableResult
    public func detectAndSaveOpenings(
        on plane: PlanarSelectionModel,
        wallName: String,
        wallGroupID: UUID? = nil
    ) -> [WallOpening3D] {
        guard let id = selectedScanID else { return [] }
        let fallbackMinY = selectedScan?.bounds.minY
        let floorY = StructuralIntersectionEngine.finishedFloorElevation(from: activeGroups, fallbackMinY: fallbackMinY)
        let detected = WallOpeningDetector.detectOpenings(
            on: plane,
            in: activePoints,
            wallName: wallName,
            wallGroupID: wallGroupID,
            floorElevationY: floorY
        )
        guard !detected.isEmpty else {
            statusMessage = "No Door or Window openings detected on this wall."
            return []
        }

        var merged = activeOpenings
        let jobsite = selectedScan?.jobsite ?? JobsiteMetadata()
        for var opening in detected {
            let newCenter = opening.corners.reduce(SIMD3<Float>.zero, +) / Float(max(opening.corners.count, 1))
            let exists = merged.contains { existing in
                let c = existing.corners.reduce(SIMD3<Float>.zero, +) / Float(max(existing.corners.count, 1))
                return simd_distance(c, newCenter) < 0.25
            }
            if !exists {
                let seq = merged.filter { $0.openingClass == opening.openingClass }.count + 1
                let profile = IFCBIMProfile.makeForOpening(opening, sequenceIndex: seq, jobsite: jobsite)
                opening.name = IFCBIMProfile.defaultGroupName(semanticClass: opening.openingClass, predefinedType: profile.predefinedType, mark: profile.tag)
                opening.bimProfile = profile
                merged.append(opening)
            }
        }

        do {
            try store.saveOpenings(merged, for: id)
            activeOpenings = merged
            statusMessage = "Detected \(detected.count) opening(s) on \(wallName)"
        } catch {
            errorMessage = error.localizedDescription
        }
        return detected
    }

    public func deleteOpening(id openingID: UUID) {
        guard let scanID = selectedScanID else { return }
        if case let .opening(selID) = selectedBIMTarget, selID == openingID {
            selectedBIMTarget = nil
        }
        activeOpenings.removeAll { $0.id == openingID }
        do {
            try store.saveOpenings(activeOpenings, for: scanID)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func deleteSelectedPoints(indices: [Int]) {
        guard let id = selectedScanID, !indices.isEmpty else { return }
        let removeSet = Set(indices)
        var keptPoints: [PointVertex] = []
        var keptLabels: [UInt8] = []
        var keptGroupIndices: [UInt16] = []
        keptPoints.reserveCapacity(max(0, activePoints.count - removeSet.count))
        keptLabels.reserveCapacity(max(0, activePoints.count - removeSet.count))
        keptGroupIndices.reserveCapacity(max(0, activePoints.count - removeSet.count))

        for (idx, pt) in activePoints.enumerated() where !removeSet.contains(idx) {
            keptPoints.append(pt)
            let label = idx < activeLabels.count ? activeLabels[idx] : SemanticClass.unclassified.rawValue
            keptLabels.append(label)
            let gIdx = idx < activeGroupIndices.count ? activeGroupIndices[idx] : 0
            keptGroupIndices.append(gIdx)
        }

        guard !keptPoints.isEmpty else {
            errorMessage = "Cannot remove every point in the scan."
            return
        }

        do {
            let updatedMeta = try store.saveEditedPoints(keptPoints, for: id)
            try store.saveLabels(keptLabels, for: id)
            try store.saveGroupIndices(keptGroupIndices, for: id)
            replaceMetadata(updatedMeta)
            activePoints = keptPoints
            activeLabels = keptLabels
            activeGroupIndices = keptGroupIndices
            activeScanRevision = UUID()
            store.deleteTopology(for: id)
            rebuildActiveTopology(force: true)
            statusMessage = "Removed \(removeSet.count.formatted()) points (\(keptPoints.count.formatted()) remaining)"
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func deleteGroup(id groupID: UUID) {
        deleteBIMTargets([.group(groupID)])
    }

    public func resetActiveScanToRaw() {
        guard let id = selectedScanID else { return }
        do {
            let result = try store.resetToRaw(for: id)
            replaceMetadata(result.metadata)
            activePoints = result.points
            activeLabels = Array(repeating: SemanticClass.unclassified.rawValue, count: result.points.count)
            activeGroupIndices = Array(repeating: 0, count: result.points.count)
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
            activeScanRevision = UUID()
            store.deleteTopology(for: id)
            rebuildActiveTopology(force: true)
            statusMessage = "Restored original \(result.points.count.formatted()) raw points"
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

    private func recomputeStructuralTopology() {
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

    // MARK: - Phase E: IFC Constraint Regularization & Relationships

    @discardableResult
    public func analyzeIFCConstraints(config: IFCConstraintConfig = IFCConstraintConfig()) -> IFCRegularizationReport {
        let report = IFCConstraintSolver.analyze(
            groups: activeGroups,
            scanPoints: activePoints,
            config: config
        )
        activeRegularizationReport = report
        statusMessage = "Phase E: \(report.verifiedCount) verified snaps, \(report.varianceCount) variances, \(report.relationships.count) IFC links"
        return report
    }

    public func applyIFCConstraintProposals(acceptedIDs: Set<UUID>) {
        guard let scanID = selectedScanID, let report = activeRegularizationReport else { return }
        activeGroups = report.applyAccepted(to: activeGroups, acceptedIDs: acceptedIDs)
        recomputeStructuralTopology()
        activeRegularizationReport = IFCConstraintSolver.analyze(
            groups: activeGroups,
            scanPoints: activePoints
        )
        do {
            try store.saveGroups(activeGroups, for: scanID)
            statusMessage = "Applied \(acceptedIDs.count) verified IFC constraint snap(s)"
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func updateSpatialReference(_ updated: SpatialReferenceSystem) {
        guard let scanID = selectedScanID,
              var meta = scans.first(where: { $0.id == scanID }) else {
            return
        }
        activeSpatialReference = updated
        meta.spatialReference = updated
        meta.updatedAt = Date()
        replaceMetadata(meta)
        do {
            try store.saveMetadata(meta)
            try store.saveSpatialReference(updated, for: scanID)
            statusMessage = "Saved CRS: \(updated.shortBadge)"
        } catch {
            errorMessage = error.localizedDescription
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

    private func replaceMetadata(_ updated: ScanMetadata) {
        if let idx = scans.firstIndex(where: { $0.id == updated.id }) {
            scans[idx] = updated
        }
    }
}
