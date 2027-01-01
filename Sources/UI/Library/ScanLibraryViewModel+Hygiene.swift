import Foundation
import Observation
import simd

/// Focused `@Observable` session isolating point-cloud hygiene, submap stitching, mesh synthesis,
/// UV texture baking, and Vision prior conditioning from BIM authoring and datum state.
@MainActor
@Observable
public final class HygieneConditioningSession {
    weak var library: ScanLibraryViewModel?

    public var activePoints: [PointVertex] = []
    public var activeTopology: SceneTopologyGraph?
    public var activeMesh: ReconstructedMesh?
    public var activeMeshTextureJPEG: Data?
    public var activeRoomPlanPriors: [RoomPlanPriorObject] = []
    public var hasSavedWorldMap = false
    public var isBakingTexture = false
    public var isRunningVisionPriors = false
    public var isBuildingTopology = false
    public var meshRevision = UUID()
    public var activeScanRevision = UUID()

    private var topologyBuildTask: Task<Void, Never>?

    public init() {}

    public func reset() {
        topologyBuildTask?.cancel()
        activePoints = []
        activeTopology = nil
        activeMesh = nil
        activeMeshTextureJPEG = nil
        activeRoomPlanPriors = []
        hasSavedWorldMap = false
        isBakingTexture = false
        isRunningVisionPriors = false
        isBuildingTopology = false
        meshRevision = UUID()
        activeScanRevision = UUID()
    }

    public func rebuildActiveTopology(force: Bool = false) {
        topologyBuildTask?.cancel()
        guard let library, let scanID = library.selectedScanID else {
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

        if !force, let cached = library.store.loadTopology(for: scanID), cached.analyzedPointCount == snapshot.count {
            activeTopology = cached
            isBuildingTopology = false
            return
        }

        isBuildingTopology = true
        let meshSnap = activeMesh
        let roomPriors = activeRoomPlanPriors
        let bundleStore = library.store
        topologyBuildTask = Task.detached(priority: .userInitiated) { [weak self] in
            var graph = SceneTopologyGraph.build(points: snapshot)
            if meshSnap != nil || !roomPriors.isEmpty {
                graph = SceneTopologyGraph.attachNeuralPriors(to: graph, mesh: meshSnap, roomPlanPriors: roomPriors)
            }
            guard !Task.isCancelled else { return }
            try? bundleStore.saveTopology(graph, for: scanID)
            await MainActor.run {
                guard let self, self.library?.selectedScanID == scanID, self.activePoints.count == snapshot.count else {
                    return
                }
                self.activeTopology = graph
                self.isBuildingTopology = false
            }
        }
    }

    public func ensureMeshAvailable() {
        guard activeMesh == nil, let library, let scanID = library.selectedScanID, let topo = activeTopology else { return }
        let synthesized = ReconstructedMesh.synthesizeFromTopology(topo, points: activePoints)
        guard !synthesized.isEmpty else { return }
        activeMesh = synthesized
        meshRevision = UUID()
        try? library.store.saveMesh(synthesized, for: scanID)
    }

    public func bakeActiveMeshTexture() {
        guard let library, let scanID = library.selectedScanID, !isBakingTexture else { return }
        if activeMesh == nil { ensureMeshAvailable() }
        guard let mesh = activeMesh, !mesh.isEmpty else {
            library.errorMessage = "No mesh available yet. Run topology or capture with LiDAR first."
            return
        }
        let keyframePairs: [(keyframe: PosedKeyframe, jpegData: Data)] = library.activeKeyframes.compactMap { kf in
            guard let data = try? Data(contentsOf: library.store.keyframeImageURL(for: scanID, filename: kf.filename)) else {
                return nil
            }
            return (kf, data)
        }
        guard !keyframePairs.isEmpty else {
            library.errorMessage = "No posed keyframe photos available to bake a texture atlas."
            return
        }
        isBakingTexture = true
        let bundleStore = library.store
        Task.detached(priority: .userInitiated) { [weak self] in
            let baked = MeshTextureBaker.bakeTextureAtlas(mesh: mesh, keyframes: keyframePairs, atlasSize: 1024)
            await MainActor.run {
                guard let self, let lib = self.library, lib.selectedScanID == scanID else { return }
                self.isBakingTexture = false
                if let baked {
                    self.activeMesh = baked.mesh
                    self.activeMeshTextureJPEG = baked.atlasJPEGData
                    self.meshRevision = UUID()
                    try? bundleStore.saveMesh(baked.mesh, for: scanID)
                    try? bundleStore.saveMeshTexture(baked.atlasJPEGData, for: scanID)
                    lib.statusMessage = "Baked \(baked.atlasWidth)×\(baked.atlasHeight) UV texture (\(baked.texturedTriangleCount) tris)"
                } else {
                    lib.errorMessage = "Unable to bake UV texture from available keyframes."
                }
            }
        }
    }

    public func runVisionPriorEnrichment() {
        guard let library, let scanID = library.selectedScanID, let topo = activeTopology, !isRunningVisionPriors else { return }
        let keyframePairs: [(keyframe: PosedKeyframe, jpegData: Data)] = library.activeKeyframes.compactMap { kf in
            guard let data = try? Data(contentsOf: library.store.keyframeImageURL(for: scanID, filename: kf.filename)) else {
                return nil
            }
            return (kf, data)
        }
        guard !keyframePairs.isEmpty else {
            library.statusMessage = "No posed keyframes available for Vision analysis."
            return
        }
        isRunningVisionPriors = true
        let meshSnap = activeMesh
        let roomPriors = activeRoomPlanPriors
        let bundleStore = library.store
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
                guard let self, let lib = self.library, lib.selectedScanID == scanID else { return }
                self.activeTopology = enriched
                self.isRunningVisionPriors = false
                lib.statusMessage = "Enriched \(visualSigs.count) patch(es) with on-device Vision priors"
            }
        }
    }

    public func applyProcessing(options: ProcessingOptions) {
        guard let library, let id = library.selectedScanID else { return }
        let processed = PointCloudProcessor.process(activePoints, options: options)
        guard !processed.isEmpty else {
            library.errorMessage = "Filter removed all points. Try widening the crop box or lowering thresholds."
            return
        }
        do {
            let updatedMeta = try library.store.saveEditedPoints(processed, for: id)
            let freshLabels = Array(repeating: SemanticClass.unclassified.rawValue, count: processed.count)
            let freshGroupIndices = Array(repeating: UInt16(0), count: processed.count)
            try library.store.saveLabels(freshLabels, for: id)
            try library.store.saveGroupIndices(freshGroupIndices, for: id)
            library.replaceMetadata(updatedMeta)
            activePoints = processed
            library.bim.activeLabels = freshLabels
            library.bim.activeGroupIndices = freshGroupIndices
            library.bim.selectedGroupID = nil
            activeScanRevision = UUID()
            library.store.deleteTopology(for: id)
            rebuildActiveTopology(force: true)
            library.statusMessage = "Updated scan: \(processed.count.formatted()) points remaining"
        } catch {
            library.errorMessage = error.localizedDescription
        }
    }

    public func previewIntegrityAutoCleanup(config: AutoCleanupConfig) -> AutoCleanupReport {
        IntegrityAutoCleaner.analyze(points: activePoints, labels: library?.bim.activeLabels ?? [], config: config)
    }

    @discardableResult
    public func runIntegrityAutoCleanup(config: AutoCleanupConfig) -> AutoCleanupReport? {
        guard let library, let id = library.selectedScanID else { return nil }
        let report = IntegrityAutoCleaner.analyze(points: activePoints, labels: library.bim.activeLabels, config: config)
        guard report.keptPointCount > 0 else {
            library.errorMessage = "Auto-cleanup would remove all points. Relax sensitivity settings."
            return nil
        }
        guard report.totalRemovedCount > 0 else {
            library.statusMessage = "Scan is already clean (0 noisy points detected)."
            return report
        }
        let cleaned = IntegrityAutoCleaner.apply(points: activePoints, labels: library.bim.activeLabels, report: report)
        let keptGroupIndices = report.keptIndices.map { idx in
            idx < library.bim.activeGroupIndices.count ? library.bim.activeGroupIndices[idx] : UInt16(0)
        }
        do {
            let updatedMeta = try library.store.saveEditedPoints(cleaned.points, for: id)
            try library.store.saveLabels(cleaned.labels, for: id)
            try library.store.saveGroupIndices(keptGroupIndices, for: id)
            library.replaceMetadata(updatedMeta)
            activePoints = cleaned.points
            library.bim.activeLabels = cleaned.labels
            library.bim.activeGroupIndices = keptGroupIndices
            activeScanRevision = UUID()
            library.store.deleteTopology(for: id)
            rebuildActiveTopology(force: true)
            library.statusMessage = "Auto-cleaned \(report.totalRemovedCount.formatted()) noisy points (0 raw coordinates altered)"
            return report
        } catch {
            library.errorMessage = error.localizedDescription
            return nil
        }
    }

    @discardableResult
    public func runSubmapLoopClosureStitch() -> SubmapStitchReport? {
        guard let library, let id = library.selectedScanID, !activePoints.isEmpty else { return nil }
        let result = SubmapLoopClosureStitcher.stitch(points: activePoints)
        let report = result.report
        if !report.didImprove {
            library.statusMessage = String(
                format: "Submap stitch: %.1f mm wall RMS unchanged (%d submap(s)).",
                report.beforeWallRMSmm,
                report.submapCount
            )
            return report
        }
        do {
            var updatedMeta = try library.store.saveEditedPoints(result.points, for: id)
            var quality = updatedMeta.captureQuality ?? CaptureQualitySummary()
            quality.submapStitchBeforeRMSmm = report.beforeWallRMSmm
            quality.submapStitchAfterRMSmm = report.afterWallRMSmm
            updatedMeta.captureQuality = quality
            try library.store.saveMetadata(updatedMeta)
            library.replaceMetadata(updatedMeta)
            activePoints = result.points
            activeScanRevision = UUID()
            library.store.deleteTopology(for: id)
            rebuildActiveTopology(force: true)
            library.statusMessage = String(
                format: "Stitched %d submaps: wall RMS %.1f mm → %.1f mm (raw preserved)",
                report.submapCount,
                report.beforeWallRMSmm,
                report.afterWallRMSmm
            )
            return report
        } catch {
            library.errorMessage = error.localizedDescription
            return nil
        }
    }

    public func deleteSelectedPoints(indices: [Int]) {
        guard let library, let id = library.selectedScanID, !indices.isEmpty else { return }
        let removeSet = Set(indices)
        var keptPoints: [PointVertex] = []
        var keptLabels: [UInt8] = []
        var keptGroupIndices: [UInt16] = []
        keptPoints.reserveCapacity(max(0, activePoints.count - removeSet.count))
        keptLabels.reserveCapacity(max(0, activePoints.count - removeSet.count))
        keptGroupIndices.reserveCapacity(max(0, activePoints.count - removeSet.count))

        for (idx, pt) in activePoints.enumerated() where !removeSet.contains(idx) {
            keptPoints.append(pt)
            let label = idx < library.bim.activeLabels.count ? library.bim.activeLabels[idx] : SemanticClass.unclassified.rawValue
            keptLabels.append(label)
            let gIdx = idx < library.bim.activeGroupIndices.count ? library.bim.activeGroupIndices[idx] : 0
            keptGroupIndices.append(gIdx)
        }

        guard !keptPoints.isEmpty else {
            library.errorMessage = "Cannot remove every point in the scan."
            return
        }

        do {
            let updatedMeta = try library.store.saveEditedPoints(keptPoints, for: id)
            try library.store.saveLabels(keptLabels, for: id)
            try library.store.saveGroupIndices(keptGroupIndices, for: id)
            library.replaceMetadata(updatedMeta)
            activePoints = keptPoints
            library.bim.activeLabels = keptLabels
            library.bim.activeGroupIndices = keptGroupIndices
            activeScanRevision = UUID()
            library.store.deleteTopology(for: id)
            rebuildActiveTopology(force: true)
            library.statusMessage = "Removed \(removeSet.count.formatted()) points (\(keptPoints.count.formatted()) remaining)"
        } catch {
            library.errorMessage = error.localizedDescription
        }
    }

    public func resetActiveScanToRaw() {
        guard let library, let id = library.selectedScanID else { return }
        do {
            let result = try library.store.resetToRaw(for: id)
            library.replaceMetadata(result.metadata)
            activePoints = result.points
            library.bim.reset()
            library.bim.activeLabels = Array(repeating: SemanticClass.unclassified.rawValue, count: result.points.count)
            library.bim.activeGroupIndices = Array(repeating: 0, count: result.points.count)
            activeScanRevision = UUID()
            library.store.deleteTopology(for: id)
            rebuildActiveTopology(force: true)
            library.statusMessage = "Restored original \(result.points.count.formatted()) raw points"
        } catch {
            library.errorMessage = error.localizedDescription
        }
    }
}
