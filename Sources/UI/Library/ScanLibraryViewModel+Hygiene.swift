import Foundation
import simd

public extension ScanLibraryViewModel {
    func ensureMeshAvailable() {
        guard activeMesh == nil, let scanID = selectedScanID, let topo = activeTopology else { return }
        let synthesized = ReconstructedMesh.synthesizeFromTopology(topo, points: activePoints)
        guard !synthesized.isEmpty else { return }
        activeMesh = synthesized
        meshRevision = UUID()
        try? store.saveMesh(synthesized, for: scanID)
    }

    func bakeActiveMeshTexture() {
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

    func runVisionPriorEnrichment() {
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

    func applyProcessing(options: ProcessingOptions) {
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

    func previewIntegrityAutoCleanup(config: AutoCleanupConfig) -> AutoCleanupReport {
        IntegrityAutoCleaner.analyze(points: activePoints, labels: activeLabels, config: config)
    }

    @discardableResult
    func runIntegrityAutoCleanup(config: AutoCleanupConfig) -> AutoCleanupReport? {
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
    func runSubmapLoopClosureStitch() -> SubmapStitchReport? {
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

    func deleteSelectedPoints(indices: [Int]) {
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

    func resetActiveScanToRaw() {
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
}
