import Foundation
import Observation
import simd

/// Per-document `@Observable` session isolating point-cloud hygiene, submap stitching, mesh synthesis,
/// UV texture baking, and Vision prior conditioning with zero dependency on `ScanLibraryViewModel`.
@MainActor
@Observable
public final class HygieneConditioningSession {
    weak var document: ScanDocumentSession?

    public var activePoints: [PointVertex] = []
    public var activeTopology: SceneTopologyGraph?
    public var activeMesh: ReconstructedMesh?
    public var activeMeshTextureJPEG: Data?
    public var activeRoomPlanPriors: [RoomPlanPriorObject] = []
    public var hasSavedWorldMap = false
    public var isBakingTexture = false
    public var isRunningVisionPriors = false
    public var isBuildingTopology = false
    public var isProcessing = false
    public var meshRevision = UUID()
    public var activeScanRevision = UUID()

    private var topologyBuildTask: Task<Void, Never>?

    public init() {}

    public func cancelBackgroundTasks() {
        topologyBuildTask?.cancel()
    }

    public func rebuildActiveTopology(force: Bool = false) {
        topologyBuildTask?.cancel()
        guard let document else {
            activeTopology = nil
            isBuildingTopology = false
            return
        }
        let scanID = document.id
        let snapshot = activePoints
        guard snapshot.count >= 40 else {
            activeTopology = nil
            isBuildingTopology = false
            return
        }

        if !force, let cached = document.store.loadTopology(for: scanID), cached.analyzedPointCount == snapshot.count {
            activeTopology = cached
            isBuildingTopology = false
            return
        }

        isBuildingTopology = true
        let meshSnap = activeMesh
        let roomPriors = activeRoomPlanPriors
        let bundleStore = document.store
        topologyBuildTask = Task.detached(priority: .userInitiated) { [weak self] in
            var graph = SceneTopologyGraph.build(points: snapshot)
            if meshSnap != nil || !roomPriors.isEmpty {
                graph = SceneTopologyGraph.attachNeuralPriors(to: graph, mesh: meshSnap, roomPlanPriors: roomPriors)
            }
            guard !Task.isCancelled else { return }
            try? bundleStore.saveTopology(graph, for: scanID)
            await MainActor.run {
                guard let self, self.document?.id == scanID, self.activePoints.count == snapshot.count else {
                    return
                }
                self.activeTopology = graph
                self.isBuildingTopology = false
            }
        }
    }

    public func ensureMeshAvailable() {
        guard activeMesh == nil, let document, let topo = activeTopology else { return }
        let synthesized = ReconstructedMesh.synthesizeFromTopology(topo, points: activePoints)
        guard !synthesized.isEmpty else { return }
        activeMesh = synthesized
        meshRevision = UUID()
        try? document.store.saveMesh(synthesized, for: document.id)
    }

    public func bakeActiveMeshTexture() {
        guard let document, !isBakingTexture else { return }
        let scanID = document.id
        if activeMesh == nil { ensureMeshAvailable() }
        guard let mesh = activeMesh, !mesh.isEmpty else {
            document.publishError("No mesh available yet. Run topology or capture with LiDAR first.")
            return
        }
        let keyframePairs: [(keyframe: PosedKeyframe, jpegData: Data)] = document.activeKeyframes.compactMap { kf in
            guard let data = try? Data(contentsOf: document.store.keyframeImageURL(for: scanID, filename: kf.filename)) else {
                return nil
            }
            return (kf, data)
        }
        guard !keyframePairs.isEmpty else {
            document.publishError("No posed keyframe photos available to bake a texture atlas.")
            return
        }
        isBakingTexture = true
        let bundleStore = document.store
        Task.detached(priority: .userInitiated) { [weak self] in
            let baked = MeshTextureBaker.bakeTextureAtlas(mesh: mesh, keyframes: keyframePairs, atlasSize: 1024)
            await MainActor.run {
                guard let self, let doc = self.document, doc.id == scanID else { return }
                self.isBakingTexture = false
                if let baked {
                    self.activeMesh = baked.mesh
                    self.activeMeshTextureJPEG = baked.atlasJPEGData
                    self.meshRevision = UUID()
                    try? bundleStore.saveMesh(baked.mesh, for: scanID)
                    try? bundleStore.saveMeshTexture(baked.atlasJPEGData, for: scanID)
                    doc.publishStatus("Baked \(baked.atlasWidth)×\(baked.atlasHeight) UV texture (\(baked.texturedTriangleCount) tris)")
                } else {
                    doc.publishError("Unable to bake UV texture from available keyframes.")
                }
            }
        }
    }

    public func runVisionPriorEnrichment() {
        guard let document, let topo = activeTopology, !isRunningVisionPriors else { return }
        let scanID = document.id
        let keyframePairs: [(keyframe: PosedKeyframe, jpegData: Data)] = document.activeKeyframes.compactMap { kf in
            guard let data = try? Data(contentsOf: document.store.keyframeImageURL(for: scanID, filename: kf.filename)) else {
                return nil
            }
            return (kf, data)
        }
        guard !keyframePairs.isEmpty else {
            document.publishStatus("No posed keyframes available for Vision analysis.")
            return
        }
        isRunningVisionPriors = true
        let meshSnap = activeMesh
        let roomPriors = activeRoomPlanPriors
        let bundleStore = document.store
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
                guard let self, let doc = self.document, doc.id == scanID else { return }
                self.activeTopology = enriched
                self.isRunningVisionPriors = false
                doc.publishStatus("Enriched \(visualSigs.count) patch(es) with on-device Vision priors")
            }
        }
    }

    public func applyProcessing(
        options: ProcessingOptions,
        boundsPolicy: PostCropBIMBoundsPolicy = .lockAuthoredIntent
    ) {
        guard let document else { return }
        let tracked = PointCloudProcessor.processTrackingIndices(activePoints, options: options)
        guard !tracked.points.isEmpty else {
            document.publishError("Filter removed all points. Try widening the crop box or lowering thresholds.")
            return
        }
        do {
            try document.commitPointSubset(
                points: tracked.points,
                keptSourceIndices: tracked.keptIndices,
                boundsPolicy: boundsPolicy,
                status: "Updated scan: \(tracked.points.count.formatted()) points remaining"
            )
        } catch {
            document.publishError(error.localizedDescription)
        }
    }

    public func applyProcessingAsync(
        options: ProcessingOptions,
        boundsPolicy: PostCropBIMBoundsPolicy = .lockAuthoredIntent
    ) async {
        guard let document, !isProcessing else { return }
        isProcessing = true
        defer { isProcessing = false }
        let scanID = document.id
        let snapshot = activePoints
        let tracked = await Task.detached(priority: .userInitiated) {
            PointCloudProcessor.processTrackingIndices(snapshot, options: options)
        }.value
        guard document.id == scanID else { return }
        guard !tracked.points.isEmpty else {
            document.publishError("Filter removed all points. Try widening the crop box or lowering thresholds.")
            return
        }
        do {
            try document.commitPointSubset(
                points: tracked.points,
                keptSourceIndices: tracked.keptIndices,
                boundsPolicy: boundsPolicy,
                status: "Updated scan: \(tracked.points.count.formatted()) points remaining"
            )
        } catch {
            document.publishError(error.localizedDescription)
        }
    }

    public func previewIntegrityAutoCleanup(config: AutoCleanupConfig) -> AutoCleanupReport {
        IntegrityAutoCleaner.analyze(points: activePoints, labels: document?.bim.activeLabels ?? [], config: config)
    }

    public func runIntegrityAutoCleanupAsync(config: AutoCleanupConfig) async -> AutoCleanupReport? {
        guard let document, !isProcessing else { return nil }
        isProcessing = true
        defer { isProcessing = false }
        let scanID = document.id
        let pointsSnap = activePoints
        let labelsSnap = document.bim.activeLabels
        let analysis = await Task.detached(priority: .userInitiated) { () -> (report: AutoCleanupReport, points: [PointVertex]) in
            let report = IntegrityAutoCleaner.analyze(points: pointsSnap, labels: labelsSnap, config: config)
            let cleaned = report.keptPointCount > 0 && report.totalRemovedCount > 0
                ? IntegrityAutoCleaner.apply(points: pointsSnap, labels: labelsSnap, report: report).points
                : pointsSnap
            return (report, cleaned)
        }.value
        guard document.id == scanID else { return nil }
        let report = analysis.report
        guard report.keptPointCount > 0 else {
            document.publishError("Auto-cleanup would remove all points. Relax sensitivity settings.")
            return nil
        }
        guard report.totalRemovedCount > 0 else {
            document.publishStatus("Scan is already clean (0 noisy points detected).")
            return report
        }
        do {
            try document.commitPointSubset(
                points: analysis.points,
                keptSourceIndices: report.keptIndices,
                status: "Auto-cleaned \(report.totalRemovedCount.formatted()) noisy points (0 raw coordinates altered)"
            )
            return report
        } catch {
            document.publishError(error.localizedDescription)
            return nil
        }
    }

    @discardableResult
    public func runIntegrityAutoCleanup(config: AutoCleanupConfig) -> AutoCleanupReport? {
        guard let document else { return nil }
        let report = IntegrityAutoCleaner.analyze(points: activePoints, labels: document.bim.activeLabels, config: config)
        guard report.keptPointCount > 0 else {
            document.publishError("Auto-cleanup would remove all points. Relax sensitivity settings.")
            return nil
        }
        guard report.totalRemovedCount > 0 else {
            document.publishStatus("Scan is already clean (0 noisy points detected).")
            return report
        }
        let cleaned = IntegrityAutoCleaner.apply(points: activePoints, labels: document.bim.activeLabels, report: report)
        do {
            try document.commitPointSubset(
                points: cleaned.points,
                keptSourceIndices: report.keptIndices,
                status: "Auto-cleaned \(report.totalRemovedCount.formatted()) noisy points (0 raw coordinates altered)"
            )
            return report
        } catch {
            document.publishError(error.localizedDescription)
            return nil
        }
    }

    public func runSubmapLoopClosureStitchAsync() async -> SubmapStitchReport? {
        guard let document, !activePoints.isEmpty, !isProcessing else { return nil }
        isProcessing = true
        defer { isProcessing = false }
        let scanID = document.id
        let snapshot = activePoints
        let result = await Task.detached(priority: .userInitiated) {
            SubmapLoopClosureStitcher.stitch(points: snapshot)
        }.value
        guard document.id == scanID else { return nil }
        let report = result.report
        if !report.didImprove {
            document.publishStatus(String(
                format: "Submap stitch: %.1f mm wall RMS unchanged (%d submap(s)).",
                report.beforeWallRMSmm,
                report.submapCount
            ))
            return report
        }
        do {
            try document.commitCoordinateTransform(
                points: result.points,
                mutateMetadata: { updatedMeta in
                    var quality = updatedMeta.captureQuality ?? CaptureQualitySummary()
                    quality.submapStitchBeforeRMSmm = report.beforeWallRMSmm
                    quality.submapStitchAfterRMSmm = report.afterWallRMSmm
                    updatedMeta.captureQuality = quality
                },
                status: String(
                    format: "Stitched %d submaps: wall RMS %.1f mm → %.1f mm (raw preserved)",
                    report.submapCount,
                    report.beforeWallRMSmm,
                    report.afterWallRMSmm
                )
            )
            return report
        } catch {
            document.publishError(error.localizedDescription)
            return nil
        }
    }

    @discardableResult
    public func runSubmapLoopClosureStitch() -> SubmapStitchReport? {
        guard let document, !activePoints.isEmpty else { return nil }
        let result = SubmapLoopClosureStitcher.stitch(points: activePoints)
        let report = result.report
        if !report.didImprove {
            document.publishStatus(String(
                format: "Submap stitch: %.1f mm wall RMS unchanged (%d submap(s)).",
                report.beforeWallRMSmm,
                report.submapCount
            ))
            return report
        }
        do {
            try document.commitCoordinateTransform(
                points: result.points,
                mutateMetadata: { updatedMeta in
                    var quality = updatedMeta.captureQuality ?? CaptureQualitySummary()
                    quality.submapStitchBeforeRMSmm = report.beforeWallRMSmm
                    quality.submapStitchAfterRMSmm = report.afterWallRMSmm
                    updatedMeta.captureQuality = quality
                },
                status: String(
                    format: "Stitched %d submaps: wall RMS %.1f mm → %.1f mm (raw preserved)",
                    report.submapCount,
                    report.beforeWallRMSmm,
                    report.afterWallRMSmm
                )
            )
            return report
        } catch {
            document.publishError(error.localizedDescription)
            return nil
        }
    }

    public func deleteSelectedPoints(
        indices: [Int],
        boundsPolicy: PostCropBIMBoundsPolicy = .lockAuthoredIntent
    ) {
        guard let document, !indices.isEmpty else { return }
        let removeSet = Set(indices)
        var keptPoints: [PointVertex] = []
        var keptIndices: [Int] = []
        let targetCap = max(0, activePoints.count - removeSet.count)
        keptPoints.reserveCapacity(targetCap)
        keptIndices.reserveCapacity(targetCap)

        for (idx, pt) in activePoints.enumerated() where !removeSet.contains(idx) {
            keptPoints.append(pt)
            keptIndices.append(idx)
        }

        guard !keptPoints.isEmpty else {
            document.publishError("Cannot remove every point in the scan.")
            return
        }

        do {
            try document.commitPointSubset(
                points: keptPoints,
                keptSourceIndices: keptIndices,
                boundsPolicy: boundsPolicy,
                status: "Removed \(removeSet.count.formatted()) points (\(keptPoints.count.formatted()) remaining)"
            )
        } catch {
            document.publishError(error.localizedDescription)
        }
    }

    public func resetActiveScanToRaw() {
        guard let document else { return }
        let id = document.id
        do {
            document.undoController.recordPointStep("Reset to Raw", from: document)
            let result = try document.store.resetToRaw(for: id)
            document.updateMetadata(result.metadata)
            activePoints = result.points
            document.bim.reset()
            document.bim.activeLabels = Array(repeating: SemanticClass.unclassified.rawValue, count: result.points.count)
            document.bim.activeGroupIndices = Array(repeating: 0, count: result.points.count)
            activeScanRevision = UUID()
            document.store.deleteTopology(for: id)
            rebuildActiveTopology(force: true)
            document.publishStatus("Restored original \(result.points.count.formatted()) raw points")
        } catch {
            document.publishError(error.localizedDescription)
        }
    }
}
