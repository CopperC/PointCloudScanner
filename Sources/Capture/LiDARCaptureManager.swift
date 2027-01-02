import ARKit
import AVFoundation
import CoreImage
import Foundation
import Observation
import os
import simd
import UIKit

public enum CaptureSessionMode: String, CaseIterable, Identifiable, Sendable {
    case lidarCloud = "LiDAR Cloud"
    case roomPlanPass = "RoomPlan Pass"
    case objectCapture = "Object Capture"

    public var id: String { rawValue }
}

public struct CaptureTelemetrySnapshot: Sendable {
    public let patchBatch: LivePointPatchBatch?
    public let pointCount: Int
    public let fps: Double
    public let trackingStatus: String
    public let isVelocityWarning: Bool
    public let isLowLightWarning: Bool
    public let ambientLumens: Double?
    public let thermalState: ProcessInfo.ThermalState
    public let flyingPixelsRejected: Int
    public let grazingPixelsRejected: Int
    public let temporalLagRejected: Int
    public let rimMaskedPixels: Int
    public let centerTargetDepthMeters: Float?
    public let reachedPointBudget: Bool

    public init(
        patchBatch: LivePointPatchBatch?,
        pointCount: Int,
        fps: Double,
        trackingStatus: String,
        isVelocityWarning: Bool,
        isLowLightWarning: Bool,
        ambientLumens: Double?,
        thermalState: ProcessInfo.ThermalState,
        flyingPixelsRejected: Int,
        grazingPixelsRejected: Int = 0,
        temporalLagRejected: Int = 0,
        rimMaskedPixels: Int = 0,
        centerTargetDepthMeters: Float? = nil,
        reachedPointBudget: Bool
    ) {
        self.patchBatch = patchBatch
        self.pointCount = pointCount
        self.fps = fps
        self.trackingStatus = trackingStatus
        self.isVelocityWarning = isVelocityWarning
        self.isLowLightWarning = isLowLightWarning
        self.ambientLumens = ambientLumens
        self.thermalState = thermalState
        self.flyingPixelsRejected = flyingPixelsRejected
        self.grazingPixelsRejected = grazingPixelsRejected
        self.temporalLagRejected = temporalLagRejected
        self.rimMaskedPixels = rimMaskedPixels
        self.centerTargetDepthMeters = centerTargetDepthMeters
        self.reachedPointBudget = reachedPointBudget
    }
}

/// Thread-safe, non-blocking background ARKit depth unprojector & slot-indexed voxel accumulator.
/// Enforces velocity/pose-delta gates, flying-pixel rejection, thermal stride scaling, and inverse-distance depth² weighting.
private final class BackgroundDepthProcessor: @unchecked Sendable {
    private let queue = DispatchQueue(label: "com.appdev.PointCloudScanner.lidarCapture", qos: .userInitiated)
    private let stateLock = OSAllocatedUnfairLock(initialState: State())

    private struct MeshAnchorSnapshot: Sendable {
        let vertices: [SIMD3<Float>]
        let normals: [SIMD3<Float>]
        let indices: [UInt32]
        let classifications: [UInt8]
        let transform: simd_float4x4
    }

    private struct State {
        var isBusy = false
        var isCapturing = false
        var isPaused = false
        var configuration = CaptureConfiguration()
        var lastPublishTime: TimeInterval = 0
        var lastFrameTimestamp: TimeInterval = 0
        var lastIngestTimestamp: TimeInterval = 0
        var lastFrameTransform: simd_float4x4?
        var lastIngestedTransform: simd_float4x4?
        var smoothedFPS: Double = 0
        var flyingPixelsRejected = 0
        var grazingPixelsRejected = 0
        var temporalLagRejected = 0
        var rimMaskedPixels = 0
        var velocitySkipped = 0
        var poseDeltaSkipped = 0
        var lowLightSamples = 0
        var totalLightSamples = 0
        var minAmbientLumens: Double?
        var sumAmbientLumens: Double = 0
        var reachedBudget = false
        var peakThermalState: ProcessInfo.ThermalState = .nominal
        var activeSubmapAnchorID: UUID?
        var activeSubmapInverseTransform: simd_float4x4?
        var lastSubmapAnchorPosition: SIMD3<Float>?
        var meshSnapshots: [UUID: MeshAnchorSnapshot] = [:]
    }

    /// Owned exclusively by `queue`
    private var voxelGrid = SpatialVoxelGrid(voxelSize: 0.02)

    func configureAndStart(configuration: CaptureConfiguration) {
        stateLock.withLock { state in
            state = State()
            state.configuration = configuration
            state.isCapturing = true
        }
        queue.async { [self] in
            voxelGrid = SpatialVoxelGrid(voxelSize: configuration.voxelSizeMeters, minimumCapacity: 60000)
        }
    }

    func updateConfiguration(_ configuration: CaptureConfiguration) {
        stateLock.withLock { $0.configuration = configuration }
    }

    func setPaused(_ paused: Bool) {
        stateLock.withLock { $0.isPaused = paused }
    }

    func setActiveSubmapAnchor(id: UUID, transform: simd_float4x4, position: SIMD3<Float>) {
        stateLock.withLock { state in
            state.activeSubmapAnchorID = id
            state.activeSubmapInverseTransform = transform.inverse
            state.lastSubmapAnchorPosition = position
        }
    }

    func lastSubmapAnchorPosition() -> SIMD3<Float>? {
        stateLock.withLock { $0.lastSubmapAnchorPosition }
    }

    func handleAnchorUpdates(_ anchors: [ARAnchor]) {
        var submapUpdates: [(UUID, simd_float4x4)] = []
        for anchor in anchors where !(anchor is ARMeshAnchor) {
            submapUpdates.append((anchor.identifier, anchor.transform))
        }
        let frozenSubmap = submapUpdates
        guard !frozenSubmap.isEmpty else { return }
        let activeID = stateLock.withLock { $0.activeSubmapAnchorID }
        for (id, t) in frozenSubmap where id == activeID {
            stateLock.withLock { $0.activeSubmapInverseTransform = t.inverse }
        }
        queue.async { [self] in
            for (id, t) in frozenSubmap {
                voxelGrid.applyAnchorTransformUpdate(anchorID: id, newTransform: t)
            }
        }
    }

    /// Snapshots `ARMeshAnchor`s once at session completion rather than deep-copying every tick.
    func setFinalMeshAnchors(_ meshAnchors: [ARMeshAnchor]) {
        var snaps: [UUID: MeshAnchorSnapshot] = [:]
        for anchor in meshAnchors {
            if let snap = Self.snapshotMeshAnchor(anchor) {
                snaps[anchor.identifier] = snap
            }
        }
        let frozenSnaps = snaps
        stateLock.withLock { $0.meshSnapshots = frozenSnaps }
    }

    private static func snapshotMeshAnchor(_ anchor: ARMeshAnchor) -> MeshAnchorSnapshot? {
        let geom = anchor.geometry
        let vCount = geom.vertices.count
        let fCount = geom.faces.count
        guard vCount > 0, fCount > 0 else { return nil }

        var verts: [SIMD3<Float>] = []
        verts.reserveCapacity(vCount)
        let vBase = geom.vertices.buffer.contents()
        for i in 0 ..< vCount {
            let ptr = vBase.advanced(by: geom.vertices.offset + i * geom.vertices.stride).assumingMemoryBound(to: SIMD3<Float>.self)
            verts.append(ptr.pointee)
        }

        var norms: [SIMD3<Float>] = []
        norms.reserveCapacity(vCount)
        let nBase = geom.normals.buffer.contents()
        for i in 0 ..< vCount {
            let ptr = nBase.advanced(by: geom.normals.offset + i * geom.normals.stride).assumingMemoryBound(to: SIMD3<Float>.self)
            norms.append(ptr.pointee)
        }

        var inds: [UInt32] = []
        inds.reserveCapacity(fCount * 3)
        let fBase = geom.faces.buffer.contents()
        let bpi = geom.faces.bytesPerIndex
        for f in 0 ..< fCount {
            for k in 0 ..< 3 {
                let off = (f * 3 + k) * bpi
                if bpi == 4 {
                    inds.append(fBase.advanced(by: off).assumingMemoryBound(to: UInt32.self).pointee)
                } else {
                    inds.append(UInt32(fBase.advanced(by: off).assumingMemoryBound(to: UInt16.self).pointee))
                }
            }
        }

        var classes: [UInt8] = []
        if let clsSrc = geom.classification {
            classes.reserveCapacity(fCount)
            let cBase = clsSrc.buffer.contents()
            for f in 0 ..< fCount {
                let raw = cBase.advanced(by: clsSrc.offset + f * clsSrc.stride).assumingMemoryBound(to: UInt8.self).pointee
                classes.append(raw <= AppleMeshClass.door.rawValue ? raw : 0)
            }
        }

        return MeshAnchorSnapshot(vertices: verts, normals: norms, indices: inds, classifications: classes, transform: anchor.transform)
    }

    func stopAndExtract(completion: @escaping @Sendable ([PointVertex], ReconstructedMesh?, CaptureQualitySummary) -> Void) {
        let snapshotState = stateLock.withLock { state -> State in
            state.isCapturing = false
            state.isPaused = false
            return state
        }
        let useHygiene = snapshotState.configuration.enableDynamicHygiene
        let autoStitch = snapshotState.configuration.autoStitchSubmapsOnFinish
        let meshSnaps = Array(snapshotState.meshSnapshots.values)
        queue.async { [self] in
            let extracted = voxelGrid.extractPoints(pruneTentative: useHygiene)
            var finalPoints = extracted
            var stitchReport: SubmapStitchReport?
            if autoStitch, extracted.count >= 60000 {
                let res = SubmapLoopClosureStitcher.stitch(points: extracted)
                finalPoints = res.points
                stitchReport = res.report
            }
            let mesh = buildMergedMesh(from: meshSnaps)
            var quality = Self.buildQualitySummary(from: snapshotState)
            quality.rayCarvedVoxelCount = voxelGrid.rayCarvedCount
            quality.loopClosureUpdatesCount = voxelGrid.anchorRealignedCount
            quality.huberBackfaceRejectedCount = voxelGrid.backfaceRejectedCount
            quality.capturedMeshTriangleCount = mesh?.triangleCount ?? 0
            if let sr = stitchReport {
                quality.submapStitchBeforeRMSmm = sr.beforeWallRMSmm
                quality.submapStitchAfterRMSmm = sr.afterWallRMSmm
            }
            completion(finalPoints, mesh, quality)
        }
    }

    private func buildMergedMesh(from snapshots: [MeshAnchorSnapshot]) -> ReconstructedMesh? {
        guard !snapshots.isEmpty else { return nil }
        var verts: [MeshVertex] = []
        var inds: [UInt32] = []
        var classes: [UInt8] = []

        for snap in snapshots {
            let base = UInt32(verts.count)
            let t = snap.transform
            let rot = simd_float3x3(
                SIMD3(t.columns.0.x, t.columns.0.y, t.columns.0.z),
                SIMD3(t.columns.1.x, t.columns.1.y, t.columns.1.z),
                SIMD3(t.columns.2.x, t.columns.2.y, t.columns.2.z)
            )
            for i in snap.vertices.indices {
                let lv = snap.vertices[i]
                let wp4 = t * SIMD4<Float>(lv.x, lv.y, lv.z, 1.0)
                let wp = SIMD3<Float>(wp4.x, wp4.y, wp4.z)
                let ln = i < snap.normals.count ? snap.normals[i] : SIMD3<Float>(0, 1, 0)
                let wn = simd_length(rot * ln) > 1e-5 ? simd_normalize(rot * ln) : SIMD3<Float>(0, 1, 0)
                let rgb = voxelGrid.colorForNearestPoint(to: wp) ?? (192, 198, 210)
                verts.append(MeshVertex(position: wp, normal: wn, color: (rgb.r, rgb.g, rgb.b, 255)))
            }
            for idx in snap.indices {
                inds.append(base + idx)
            }
            classes.append(contentsOf: snap.classifications)
        }

        guard !verts.isEmpty, inds.count >= 3 else { return nil }
        return ReconstructedMesh(vertices: verts, indices: inds, faceClassifications: classes, hasUVTexture: false)
    }

    func reset() {
        stateLock.withLock { state in
            state = State()
        }
        queue.async { [self] in
            voxelGrid.clear()
        }
    }

    private static func buildQualitySummary(from state: State) -> CaptureQualitySummary {
        let lowRatio = state.totalLightSamples > 0
            ? Double(state.lowLightSamples) / Double(state.totalLightSamples)
            : 0.0
        let avgLumens = state.totalLightSamples > 0
            ? state.sumAmbientLumens / Double(state.totalLightSamples)
            : nil
        let lighting: CaptureLightingQuality = if lowRatio >= 0.45 {
            .lowLightUntextured
        } else if lowRatio >= 0.12 {
            .mixedLowLight
        } else {
            .optimal
        }
        return CaptureQualitySummary(
            lightingQuality: lighting,
            isTexturedMeshEligible: lighting == .optimal,
            minAmbientIntensityLumens: state.minAmbientLumens,
            averageAmbientIntensityLumens: avgLumens,
            lowLightFrameRatio: lowRatio,
            captureProfileName: state.configuration.profile.rawValue,
            usedGravityAndHeading: state.configuration.useGravityAndHeading,
            flyingPixelsRejectedCount: state.flyingPixelsRejected,
            velocityFramesSkippedCount: state.velocitySkipped,
            poseDeltaFramesSkippedCount: state.poseDeltaSkipped,
            reachedPointBudgetLimit: state.reachedBudget,
            peakThermalState: CaptureFrameFilters.thermalLabel(state.peakThermalState),
            grazingPixelsRejectedCount: state.grazingPixelsRejected,
            temporalLagRejectedCount: state.temporalLagRejected,
            rimMaskedPixelsCount: state.rimMaskedPixels
        )
    }

    struct FrameGateDecision: Sendable {
        let shouldUnproject: Bool
        let config: CaptureConfiguration
        let effectiveStride: Int
        let fps: Double
        let trackingStatus: String
        let isLowLight: Bool
    }

    /// Evaluates pose-delta, velocity, tracking, and thermal gates synchronously inside `didUpdate`
    /// without retaining `ARFrame` across async queues.
    func evaluateFrameForGPU(
        frame: ARFrame,
        policy: ThermalMitigationPolicy,
        onTelemetry: @escaping @Sendable (CaptureTelemetrySnapshot) -> Void
    ) -> FrameGateDecision {
        let thermal = ProcessInfo.processInfo.thermalState
        let ambientLumens = frame.lightEstimate.map { Double($0.ambientIntensity) }

        let decision = stateLock.withLock { state -> (
            proceed: Bool,
            config: CaptureConfiguration,
            fps: Double,
            prevTransform: simd_float4x4?,
            lastIngestTransform: simd_float4x4?,
            dtFrame: Double,
            dtIngest: Double,
            isLowLight: Bool,
            flyingRejected: Int,
            budgetReached: Bool
        ) in
            if thermal.rawValue > state.peakThermalState.rawValue {
                state.peakThermalState = thermal
            }
            let isLow = ambientLumens.map { CaptureFrameFilters.isLowLight(ambientIntensityLumens: $0, config: state.configuration) } ?? false
            if state.isCapturing, !state.isPaused, let lumens = ambientLumens {
                state.totalLightSamples += 1
                state.sumAmbientLumens += lumens
                if let currentMin = state.minAmbientLumens {
                    state.minAmbientLumens = min(currentMin, lumens)
                } else {
                    state.minAmbientLumens = lumens
                }
                if isLow { state.lowLightSamples += 1 }
            }
            guard state.isCapturing, !state.isPaused, !state.isBusy else {
                return (false, state.configuration, state.smoothedFPS, nil, nil, 0, 0, isLow, state.flyingPixelsRejected, state.reachedBudget)
            }
            let now = frame.timestamp
            let dtFrame = state.lastFrameTimestamp > 0 ? (now - state.lastFrameTimestamp) : 0
            if dtFrame > 0 {
                state.smoothedFPS = state.smoothedFPS == 0 ? (1.0 / dtFrame) : (0.85 * state.smoothedFPS + 0.15 * (1.0 / dtFrame))
            }
            let dtIngest = state.lastIngestTimestamp > 0 ? (now - state.lastIngestTimestamp) : 99.0
            let prevTransform = state.lastFrameTransform
            let lastIngest = state.lastIngestedTransform
            state.lastFrameTimestamp = now
            state.lastFrameTransform = frame.camera.transform
            return (true, state.configuration, state.smoothedFPS, prevTransform, lastIngest, dtFrame, dtIngest, isLow, state.flyingPixelsRejected, state.reachedBudget)
        }

        let baseStride = max(decision.config.pixelStride, policy.minimumDepthStride)
        let effectiveStride = CaptureFrameFilters.thermalAdjustedStride(baseStride: baseStride, thermalState: thermal)
        guard decision.proceed else {
            return FrameGateDecision(shouldUnproject: false, config: decision.config, effectiveStride: effectiveStride, fps: decision.fps, trackingStatus: "Ready", isLowLight: decision.isLowLight)
        }

        let trackingStatus: String
        switch frame.camera.trackingState {
        case .normal:
            trackingStatus = decision.isLowLight ? "LiDAR Only (Low Light)" : "Scanning (LiDAR)"
        case .notAvailable:
            return FrameGateDecision(shouldUnproject: false, config: decision.config, effectiveStride: effectiveStride, fps: decision.fps, trackingStatus: "Unavailable", isLowLight: decision.isLowLight)
        case let .limited(reason):
            switch reason {
            case .initializing: trackingStatus = "Initializing..."
            case .excessiveMotion: trackingStatus = "Slow down movement"
            case .insufficientFeatures: trackingStatus = "Aim at textured surfaces"
            case .relocalizing: trackingStatus = "Relocalizing..."
            @unknown default: trackingStatus = "Limited tracking"
            }
            onTelemetry(CaptureTelemetrySnapshot(
                patchBatch: nil,
                pointCount: -1,
                fps: decision.fps,
                trackingStatus: trackingStatus,
                isVelocityWarning: reason == .excessiveMotion,
                isLowLightWarning: decision.isLowLight,
                ambientLumens: ambientLumens,
                thermalState: thermal,
                flyingPixelsRejected: decision.flyingRejected,
                reachedPointBudget: decision.budgetReached
            ))
            return FrameGateDecision(shouldUnproject: false, config: decision.config, effectiveStride: effectiveStride, fps: decision.fps, trackingStatus: trackingStatus, isLowLight: decision.isLowLight)
        }

        let motionSample = PoseMotionSample(
            previousTransform: decision.prevTransform,
            lastIngestedTransform: decision.lastIngestTransform,
            currentTransform: frame.camera.transform,
            dtFrame: decision.dtFrame,
            timeSinceLastIngest: decision.dtIngest
        )
        switch CaptureFrameFilters.evaluatePoseMotion(sample: motionSample, config: decision.config) {
        case .skipVelocityTooFast:
            let skipped = stateLock.withLock { state -> Int in
                state.velocitySkipped += 1
                return state.flyingPixelsRejected
            }
            onTelemetry(CaptureTelemetrySnapshot(
                patchBatch: nil,
                pointCount: -1,
                fps: decision.fps,
                trackingStatus: "Slow down for crisp edges",
                isVelocityWarning: true,
                isLowLightWarning: decision.isLowLight,
                ambientLumens: ambientLumens,
                thermalState: thermal,
                flyingPixelsRejected: skipped,
                reachedPointBudget: decision.budgetReached
            ))
            return FrameGateDecision(shouldUnproject: false, config: decision.config, effectiveStride: effectiveStride, fps: decision.fps, trackingStatus: trackingStatus, isLowLight: decision.isLowLight)
        case .skipPoseUnchanged:
            stateLock.withLock { $0.poseDeltaSkipped += 1 }
            return FrameGateDecision(shouldUnproject: false, config: decision.config, effectiveStride: effectiveStride, fps: decision.fps, trackingStatus: trackingStatus, isLowLight: decision.isLowLight)
        case .ingest:
            stateLock.withLock { state in
                state.lastIngestTimestamp = frame.timestamp
                state.lastIngestedTransform = frame.camera.transform
                state.isBusy = true
            }
            return FrameGateDecision(shouldUnproject: true, config: decision.config, effectiveStride: effectiveStride, fps: decision.fps, trackingStatus: trackingStatus, isLowLight: decision.isLowLight)
        }
    }

    func markIdle() {
        stateLock.withLock { $0.isBusy = false }
    }

    func ingestGPUCompactedSamples(
        _ samples: [MetalWorldSample],
        rejects: FrameRejectCounters,
        meta: (camOrigin: SIMD3<Float>, timestamp: TimeInterval, ambientLumens: Double?, decision: FrameGateDecision, centerDepth: Float?),
        onTelemetry: @escaping @Sendable (CaptureTelemetrySnapshot) -> Void
    ) {
        let thermal = ProcessInfo.processInfo.thermalState
        let submap = stateLock.withLock { ($0.activeSubmapAnchorID, $0.activeSubmapInverseTransform) }
        queue.async { [self] in
            defer { stateLock.withLock { $0.isBusy = false } }
            let cap = meta.decision.config.pointBudgetLimit
            let dynamicHygiene = meta.decision.config.enableDynamicHygiene
            let huber = meta.decision.config.enableHuberSurfelFusion
            var reachedBudget = false
            for (idx, s) in samples.enumerated() {
                let pt = PointVertex(x: s.x, y: s.y, z: s.z, r: s.r, g: s.g, b: s.b, confidence: s.confidence)
                if dynamicHygiene, s.confidence >= 2, (idx & 0x03) == 0 {
                    voxelGrid.carveFreeSpace(from: meta.camOrigin, to: pt.position)
                }
                let patch = voxelGrid.insert(
                    pt,
                    context: VoxelInsertContext(
                        sensorDepthMeters: s.depth,
                        anchorID: submap.0,
                        anchorInverseTransform: submap.1,
                        maxSlots: cap,
                        surfaceNormal: s.normal,
                        cosIncidence: s.cosIncidence,
                        enableHuberSurfel: huber
                    )
                )
                if patch == nil {
                    reachedBudget = true
                    break
                }
            }
            let didReachBudget = reachedBudget || voxelGrid.count >= cap
            let totals = stateLock.withLock { state -> (flying: Int, grazing: Int, temporal: Int, rim: Int) in
                state.flyingPixelsRejected += rejects.flyingRejected
                state.grazingPixelsRejected += rejects.grazingRejected
                state.temporalLagRejected += rejects.temporalRejected
                state.rimMaskedPixels += rejects.rimMasked
                if didReachBudget { state.reachedBudget = true }
                return (state.flyingPixelsRejected, state.grazingPixelsRejected, state.temporalLagRejected, state.rimMaskedPixels)
            }
            let shouldPublish = stateLock.withLock { state -> Bool in
                if didReachBudget || meta.timestamp - state.lastPublishTime >= 0.10 {
                    state.lastPublishTime = meta.timestamp
                    return true
                }
                return false
            }
            if shouldPublish {
                let batch = voxelGrid.consumePendingPatchBatch()
                onTelemetry(CaptureTelemetrySnapshot(
                    patchBatch: batch,
                    pointCount: voxelGrid.count,
                    fps: meta.decision.fps,
                    trackingStatus: meta.decision.trackingStatus,
                    isVelocityWarning: false,
                    isLowLightWarning: meta.decision.isLowLight,
                    ambientLumens: meta.ambientLumens,
                    thermalState: thermal,
                    flyingPixelsRejected: totals.flying,
                    grazingPixelsRejected: totals.grazing,
                    temporalLagRejected: totals.temporal,
                    rimMaskedPixels: totals.rim,
                    centerTargetDepthMeters: meta.centerDepth,
                    reachedPointBudget: didReachBudget
                ))
            }
        }
    }

    func tryEnqueue(
        frame: ARFrame,
        onTelemetry: @escaping @Sendable (CaptureTelemetrySnapshot) -> Void
    ) {
        let thermal = ProcessInfo.processInfo.thermalState
        let ambientLumens = frame.lightEstimate.map { Double($0.ambientIntensity) }

        let decision = stateLock.withLock { state -> (
            proceed: Bool,
            config: CaptureConfiguration,
            fps: Double,
            prevTransform: simd_float4x4?,
            lastIngestTransform: simd_float4x4?,
            dtFrame: Double,
            dtIngest: Double,
            isLowLight: Bool,
            flyingRejected: Int,
            budgetReached: Bool
        ) in
            if thermal.rawValue > state.peakThermalState.rawValue {
                state.peakThermalState = thermal
            }
            let isLow = ambientLumens.map { CaptureFrameFilters.isLowLight(ambientIntensityLumens: $0, config: state.configuration) } ?? false
            if state.isCapturing, !state.isPaused, let lumens = ambientLumens {
                state.totalLightSamples += 1
                state.sumAmbientLumens += lumens
                if let currentMin = state.minAmbientLumens {
                    state.minAmbientLumens = min(currentMin, lumens)
                } else {
                    state.minAmbientLumens = lumens
                }
                if isLow { state.lowLightSamples += 1 }
            }

            guard state.isCapturing, !state.isPaused, !state.isBusy else {
                return (false, state.configuration, state.smoothedFPS, nil, nil, 0, 0, isLow, state.flyingPixelsRejected, state.reachedBudget)
            }
            let now = frame.timestamp
            let dtFrame = state.lastFrameTimestamp > 0 ? (now - state.lastFrameTimestamp) : 0
            if dtFrame > 0 {
                state.smoothedFPS = state.smoothedFPS == 0 ? (1.0 / dtFrame) : (0.85 * state.smoothedFPS + 0.15 * (1.0 / dtFrame))
            }
            let dtIngest = state.lastIngestTimestamp > 0 ? (now - state.lastIngestTimestamp) : 99.0
            let prevTransform = state.lastFrameTransform
            let lastIngest = state.lastIngestedTransform
            state.lastFrameTimestamp = now
            state.lastFrameTransform = frame.camera.transform
            state.isBusy = true
            return (true, state.configuration, state.smoothedFPS, prevTransform, lastIngest, dtFrame, dtIngest, isLow, state.flyingPixelsRejected, state.reachedBudget)
        }

        guard decision.proceed else { return }

        let trackingStatus: String
        switch frame.camera.trackingState {
        case .normal:
            trackingStatus = decision.isLowLight ? "LiDAR Only (Low Light)" : "Scanning (LiDAR)"
        case .notAvailable:
            stateLock.withLock { $0.isBusy = false }
            return
        case let .limited(reason):
            switch reason {
            case .initializing: trackingStatus = "Initializing..."
            case .excessiveMotion: trackingStatus = "Slow down movement"
            case .insufficientFeatures: trackingStatus = "Aim at textured surfaces"
            case .relocalizing: trackingStatus = "Relocalizing..."
            @unknown default: trackingStatus = "Limited tracking"
            }
            stateLock.withLock { $0.isBusy = false }
            onTelemetry(CaptureTelemetrySnapshot(
                patchBatch: nil,
                pointCount: -1,
                fps: decision.fps,
                trackingStatus: trackingStatus,
                isVelocityWarning: reason == .excessiveMotion,
                isLowLightWarning: decision.isLowLight,
                ambientLumens: ambientLumens,
                thermalState: thermal,
                flyingPixelsRejected: decision.flyingRejected,
                reachedPointBudget: decision.budgetReached
            ))
            return
        }

        // #1 Pre-smear velocity & pose-delta gates (skips pixel-buffer locking when rejected)
        let motionSample = PoseMotionSample(
            previousTransform: decision.prevTransform,
            lastIngestedTransform: decision.lastIngestTransform,
            currentTransform: frame.camera.transform,
            dtFrame: decision.dtFrame,
            timeSinceLastIngest: decision.dtIngest
        )
        let gate = CaptureFrameFilters.evaluatePoseMotion(sample: motionSample, config: decision.config)
        switch gate {
        case .skipVelocityTooFast:
            let skippedState = stateLock.withLock { state -> Int in
                state.velocitySkipped += 1
                state.isBusy = false
                return state.flyingPixelsRejected
            }
            onTelemetry(CaptureTelemetrySnapshot(
                patchBatch: nil,
                pointCount: -1,
                fps: decision.fps,
                trackingStatus: "Slow down for crisp edges",
                isVelocityWarning: true,
                isLowLightWarning: decision.isLowLight,
                ambientLumens: ambientLumens,
                thermalState: thermal,
                flyingPixelsRejected: skippedState,
                reachedPointBudget: decision.budgetReached
            ))
            return
        case .skipPoseUnchanged:
            stateLock.withLock { $0.poseDeltaSkipped += 1; $0.isBusy = false }
            return
        case .ingest:
            stateLock.withLock { state in
                state.lastIngestTimestamp = frame.timestamp
                state.lastIngestedTransform = frame.camera.transform
            }
        }

        let effectiveStride = CaptureFrameFilters.thermalAdjustedStride(baseStride: decision.config.pixelStride, thermalState: thermal)
        let config = decision.config
        let fps = decision.fps

        queue.async { [self] in
            defer {
                stateLock.withLock { $0.isBusy = false }
            }
            let stats = ingest(frame: frame, config: config, effectiveStride: effectiveStride)
            let totals = stateLock.withLock { state -> (flying: Int, grazing: Int, temporal: Int, rim: Int) in
                state.flyingPixelsRejected += stats.flyingRejected
                state.grazingPixelsRejected += stats.grazingRejected
                state.temporalLagRejected += stats.temporalRejected
                state.rimMaskedPixels += stats.rimMasked
                if stats.reachedBudget { state.reachedBudget = true }
                return (state.flyingPixelsRejected, state.grazingPixelsRejected, state.temporalLagRejected, state.rimMaskedPixels)
            }

            let shouldPublish = stateLock.withLock { state -> Bool in
                let now = frame.timestamp
                if stats.reachedBudget || now - state.lastPublishTime >= 0.10 {
                    state.lastPublishTime = now
                    return true
                }
                return false
            }

            if shouldPublish {
                let batch = voxelGrid.consumePendingPatchBatch()
                onTelemetry(CaptureTelemetrySnapshot(
                    patchBatch: batch,
                    pointCount: voxelGrid.count,
                    fps: fps,
                    trackingStatus: trackingStatus,
                    isVelocityWarning: false,
                    isLowLightWarning: decision.isLowLight,
                    ambientLumens: ambientLumens,
                    thermalState: thermal,
                    flyingPixelsRejected: totals.flying,
                    grazingPixelsRejected: totals.grazing,
                    temporalLagRejected: totals.temporal,
                    rimMaskedPixels: totals.rim,
                    centerTargetDepthMeters: stats.centerMedianDepth,
                    reachedPointBudget: stats.reachedBudget
                ))
            }
        }
    }

    private struct IngestFrameStats {
        var flyingRejected = 0
        var grazingRejected = 0
        var temporalRejected = 0
        var rimMasked = 0
        var centerMedianDepth: Float?
        var reachedBudget = false
    }

    private func ingest(frame: ARFrame, config: CaptureConfiguration, effectiveStride: Int) -> IngestFrameStats {
        guard let sceneDepth = (config.useSmoothedDepth ? frame.smoothedSceneDepth : frame.sceneDepth) ?? frame.sceneDepth else {
            return IngestFrameStats()
        }
        let rawSceneDepth = config.enableRawSmoothDisagreementGate && config.useSmoothedDepth ? frame.sceneDepth : nil

        let depthMap = sceneDepth.depthMap
        let confidenceMap = sceneDepth.confidenceMap
        let rawDepthMap = rawSceneDepth?.depthMap
        let rawConfMap = rawSceneDepth?.confidenceMap
        let colorBuffer = frame.capturedImage

        CVPixelBufferLockBaseAddress(depthMap, .readOnly)
        CVPixelBufferLockBaseAddress(colorBuffer, .readOnly)
        if let confidenceMap { CVPixelBufferLockBaseAddress(confidenceMap, .readOnly) }
        if let rawDepthMap { CVPixelBufferLockBaseAddress(rawDepthMap, .readOnly) }
        if let rawConfMap { CVPixelBufferLockBaseAddress(rawConfMap, .readOnly) }
        defer {
            CVPixelBufferUnlockBaseAddress(depthMap, .readOnly)
            CVPixelBufferUnlockBaseAddress(colorBuffer, .readOnly)
            if let confidenceMap { CVPixelBufferUnlockBaseAddress(confidenceMap, .readOnly) }
            if let rawDepthMap { CVPixelBufferUnlockBaseAddress(rawDepthMap, .readOnly) }
            if let rawConfMap { CVPixelBufferUnlockBaseAddress(rawConfMap, .readOnly) }
        }

        let depthW = CVPixelBufferGetWidth(depthMap)
        let depthH = CVPixelBufferGetHeight(depthMap)
        let depthRowBytes = CVPixelBufferGetBytesPerRow(depthMap)
        guard let depthBase = CVPixelBufferGetBaseAddress(depthMap) else { return IngestFrameStats() }

        let confBase = confidenceMap.flatMap { CVPixelBufferGetBaseAddress($0) }
        let confRowBytes = confidenceMap.map { CVPixelBufferGetBytesPerRow($0) } ?? 0
        let rawDepthBase = rawDepthMap.flatMap { CVPixelBufferGetBaseAddress($0) }
        let rawDepthRowBytes = rawDepthMap.map { CVPixelBufferGetBytesPerRow($0) } ?? 0
        let rawConfBase = rawConfMap.flatMap { CVPixelBufferGetBaseAddress($0) }
        let rawConfRowBytes = rawConfMap.map { CVPixelBufferGetBytesPerRow($0) } ?? 0

        let yW = CVPixelBufferGetWidthOfPlane(colorBuffer, 0)
        let yH = CVPixelBufferGetHeightOfPlane(colorBuffer, 0)
        let yRowBytes = CVPixelBufferGetBytesPerRowOfPlane(colorBuffer, 0)
        let uvRowBytes = CVPixelBufferGetBytesPerRowOfPlane(colorBuffer, 1)
        guard let yBase = CVPixelBufferGetBaseAddressOfPlane(colorBuffer, 0),
              let uvBase = CVPixelBufferGetBaseAddressOfPlane(colorBuffer, 1) else {
            return IngestFrameStats()
        }

        let intrinsics = frame.camera.intrinsics
        let scaleX = Float(depthW) / Float(max(yW, 1))
        let scaleY = Float(depthH) / Float(max(yH, 1))
        let fx = intrinsics[0][0] * scaleX
        let fy = intrinsics[1][1] * scaleY
        let cx = intrinsics[2][0] * scaleX
        let cy = intrinsics[2][1] * scaleY

        let flipYZ = simd_float4x4(diagonal: SIMD4<Float>(1, -1, -1, 1))
        let localToWorld = frame.camera.transform * flipYZ
        let localToWorldRot = simd_float3x3(
            SIMD3(localToWorld.columns.0.x, localToWorld.columns.0.y, localToWorld.columns.0.z),
            SIMD3(localToWorld.columns.1.x, localToWorld.columns.1.y, localToWorld.columns.1.z),
            SIMD3(localToWorld.columns.2.x, localToWorld.columns.2.y, localToWorld.columns.2.z)
        )

        let stride = max(1, effectiveStride)
        let minConf = config.minimumConfidence.rawValue
        let minD = config.minDepthMeters
        let maxD = config.maxDepthMeters
        let cap = config.pointBudgetLimit
        let minCos = config.minCosIncidence

        let yPtr = yBase.assumingMemoryBound(to: UInt8.self)
        let uvPtr = uvBase.assumingMemoryBound(to: UInt8.self)
        var stats = IngestFrameStats()
        var centerDepths: [Float] = []
        centerDepths.reserveCapacity(32)
        let submap = stateLock.withLock { ($0.activeSubmapAnchorID, $0.activeSubmapInverseTransform) }
        let camOrigin = SIMD3<Float>(
            frame.camera.transform.columns.3.x,
            frame.camera.transform.columns.3.y,
            frame.camera.transform.columns.3.z
        )
        let cMinX = depthW * 3 / 8
        let cMaxX = depthW * 5 / 8
        let cMinY = depthH * 3 / 8
        let cMaxY = depthH * 5 / 8
        var sampleCounter = 0

        for row in Swift.stride(from: 0, to: depthH, by: stride) {
            let depthRow = depthBase.advanced(by: row * depthRowBytes).assumingMemoryBound(to: Float32.self)
            let confRow = confBase?.advanced(by: row * confRowBytes).assumingMemoryBound(to: UInt8.self)
            let rawDRow = rawDepthBase?.advanced(by: row * rawDepthRowBytes).assumingMemoryBound(to: Float32.self)
            let rawCRow = rawConfBase?.advanced(by: row * rawConfRowBytes).assumingMemoryBound(to: UInt8.self)
            let upRow = row >= stride ? depthBase.advanced(by: (row - stride) * depthRowBytes).assumingMemoryBound(to: Float32.self) : nil
            let downRow = row + stride < depthH ? depthBase.advanced(by: (row + stride) * depthRowBytes).assumingMemoryBound(to: Float32.self) : nil

            let colorY = min(yH - 1, Int(Float(row) / scaleY))
            let uvRow = colorY / 2

            for col in Swift.stride(from: 0, to: depthW, by: stride) {
                let d = depthRow[col]
                guard d.isFinite, d >= minD, d <= maxD else { continue }

                if row >= cMinY, row <= cMaxY, col >= cMinX, col <= cMaxX {
                    centerDepths.append(d)
                }

                // Phase B #3: Depth-map outer sensor rim vignette mask
                if config.enableSensorRimMask,
                   !CaptureFrameFilters.isInsideSensorRim(col: col, row: row, size: (depthW, depthH), borderFraction: config.sensorRimBorderFraction) {
                    stats.rimMasked += 1
                    continue
                }

                let conf = confRow?[col] ?? 2
                guard conf >= minConf else { continue }

                // Phase B #2: Raw vs. smoothed depth temporal smear / glass multipath guard
                if let rawDRow, config.enableRawSmoothDisagreementGate {
                    let cmp = RawSmoothComparison(
                        rawDepth: rawDRow[col],
                        smoothedDepth: d,
                        rawConfidence: rawCRow?[col] ?? conf
                    )
                    if CaptureFrameFilters.isRawSmoothDisagreement(cmp, config: config) {
                        stats.temporalRejected += 1
                        continue
                    }
                }

                let leftD = col >= stride ? depthRow[col - stride] : Float.nan
                let rightD = col + stride < depthW ? depthRow[col + stride] : Float.nan
                let upD = upRow?[col] ?? Float.nan
                let downD = downRow?[col] ?? Float.nan

                // #1 Zero-allocation 4-neighbor depth-discontinuity ("flying pixel") silhouette rejection
                if config.enableFlyingPixelFilter {
                    let neighbors4 = SIMD4<Float>(leftD, rightD, upD, downD)
                    if CaptureFrameFilters.isFlyingPixel(centerDepth: d, neighbors4: neighbors4, config: config) {
                        stats.flyingRejected += 1
                        continue
                    }
                }

                let camPos = SIMD3<Float>((Float(col) - cx) * d / fx, (Float(row) - cy) * d / fy, d)

                // Phase B #1: Grazing-angle cos²θ incidence gate & normal estimation
                var worldNormal: SIMD3<Float>?
                var cosInc: Float?
                if config.enableGrazingAngleGate || config.enableHuberSurfelFusion {
                    let nSample = DepthNormalSample(
                        centerCam: camPos,
                        leftCam: leftD.isFinite && leftD > 0 ? SIMD3((Float(col - stride) - cx) * leftD / fx, (Float(row) - cy) * leftD / fy, leftD) : nil,
                        rightCam: rightD.isFinite && rightD > 0 ? SIMD3((Float(col + stride) - cx) * rightD / fx, (Float(row) - cy) * rightD / fy, rightD) : nil,
                        upCam: upD.isFinite && upD > 0 ? SIMD3((Float(col) - cx) * upD / fx, (Float(row - stride) - cy) * upD / fy, upD) : nil,
                        downCam: downD.isFinite && downD > 0 ? SIMD3((Float(col) - cx) * downD / fx, (Float(row + stride) - cy) * downD / fy, downD) : nil
                    )
                    if let est = CaptureFrameFilters.computeLocalCosIncidence(nSample) {
                        if config.enableGrazingAngleGate, est.cosIncidence < minCos {
                            stats.grazingRejected += 1
                            continue
                        }
                        worldNormal = localToWorldRot * est.normalCam
                        cosInc = est.cosIncidence
                    }
                }

                let world4 = localToWorld * SIMD4<Float>(camPos.x, camPos.y, camPos.z, 1.0)
                let worldPos = SIMD3<Float>(world4.x, world4.y, world4.z)

                // Free-space ray carving (overscanning melts stale/tentative front-layer ghosts live)
                sampleCounter &+= 1
                if config.enableDynamicHygiene, conf >= 2, (sampleCounter & 0x03) == 0 {
                    voxelGrid.carveFreeSpace(from: camOrigin, to: worldPos)
                }

                let colorX = min(yW - 1, Int(Float(col) / scaleX))
                let luma = Float(yPtr[colorY * yRowBytes + colorX])
                let uvIndex = uvRow * uvRowBytes + (colorX / 2) * 2
                let cb = Float(uvPtr[uvIndex]) - 128.0
                let cr = Float(uvPtr[uvIndex + 1]) - 128.0

                let r = UInt8(clamping: Int((luma + 1.402 * cr).rounded()))
                let g = UInt8(clamping: Int((luma - 0.344136 * cb - 0.714136 * cr).rounded()))
                let b = UInt8(clamping: Int((luma + 1.772 * cb).rounded()))

                let patch = voxelGrid.insert(
                    PointVertex(x: worldPos.x, y: worldPos.y, z: worldPos.z, r: r, g: g, b: b, confidence: conf),
                    context: VoxelInsertContext(
                        sensorDepthMeters: d,
                        anchorID: submap.0,
                        anchorInverseTransform: submap.1,
                        maxSlots: cap,
                        surfaceNormal: worldNormal,
                        cosIncidence: cosInc,
                        enableHuberSurfel: config.enableHuberSurfelFusion
                    )
                )
                if patch == nil {
                    stats.reachedBudget = true
                    break
                }
            }
            if stats.reachedBudget { break }
        }
        if !centerDepths.isEmpty {
            centerDepths.sort()
            stats.centerMedianDepth = centerDepths[centerDepths.count / 2]
        }
        stats.reachedBudget = stats.reachedBudget || voxelGrid.count >= cap
        return stats
    }
}

/// Captures live metric 3D point clouds from ARKit LiDAR on Pro devices using incremental GPU streaming,
/// sharpness gates, low-light untextured warnings, torch control, thermal & point-budget guardrails,
/// `.gravityAndHeading` True North alignment, interruption recovery, and distance-based 12 MP auto-shutter keyframes.
@MainActor
@Observable
public final class LiDARCaptureManager: NSObject {
    public var configuration: CaptureConfiguration {
        didSet {
            backgroundProcessor.updateConfiguration(configuration)
        }
    }

    public private(set) var isLiDARSupported: Bool
    public private(set) var deviceCapability: DeviceCaptureCapability
    public private(set) var isSceneMeshSupported: Bool
    public private(set) var isTorchAvailable: Bool
    public private(set) var isTorchOn = false
    public private(set) var isCapturing = false
    public private(set) var isPaused = false
    public private(set) var isSessionInterrupted = false
    public private(set) var pointCount = 0
    public private(set) var estimatedFPS: Double = 0
    public private(set) var trackingStatus = "Ready"
    public private(set) var livePoints: [PointVertex] = []
    public private(set) var livePatchBatch: LivePointPatchBatch?
    public private(set) var liveRevision = UUID()
    public private(set) var liveARViewProjectionMatrix: simd_float4x4?
    public private(set) var capturedKeyframes: [(keyframe: PosedKeyframe, jpegData: Data)] = []
    public private(set) var isCapturingKeyframe = false
    public private(set) var isLowLightWarningActive = false
    public private(set) var currentAmbientLumens: Double?
    public private(set) var isVelocityWarningActive = false
    public private(set) var thermalState: ProcessInfo.ThermalState = .nominal
    public private(set) var flyingPixelsRejectedCount = 0
    public private(set) var centerTargetDepthMeters: Float?
    public private(set) var rangeCoachingZone: RangeCoachingZone = .unknown
    public private(set) var didAutoPauseForBudget = false
    public private(set) var lastCaptureQuality = CaptureQualitySummary()
    public private(set) var lastCapturedMesh: ReconstructedMesh?
    public private(set) var lastRoomPlanPriors: [RoomPlanPriorObject] = []
    public private(set) var lastWorldMapData: Data?
    public var resumeWorldMapData: Data?
    public private(set) var isRelocalizedToWorldMap = false
    public var isAwaitingWorldMapRelocalization: Bool {
        resumeWorldMapData != nil && !isRelocalizedToWorldMap
    }

    private var sawRelocalizingState = false
    private var normalTrackingStartTime: TimeInterval?
    public var isRoomPlanSupported: Bool { RoomPlanHybridBridge.isSupported }
    public var isObjectCaptureSupported: Bool { ObjectCaptureBridge.isSupported }
    public let sharedARCameraState: SharedARCameraState
    public let thermalGovernor = ThermalPowerGovernor()
    public let objectCaptureBridge = ObjectCaptureBridge()
    public var objectCaptureTargetMode: ObjectCaptureTargetMode = .onDevice
    public var onAutoBudgetReached: (([PointVertex], CaptureQualitySummary) -> Void)?
    public var onThermalEmergencyPause: (([PointVertex], CaptureQualitySummary) -> Void)?
    public private(set) var lastObjectCaptureResult: ReconstructedObjectCaptureResult?
    public private(set) var emptyCaptureWarning: String?
    public var thermalBannerMessage: String? { thermalGovernor.policy.bannerMessage }
    public var demoPreset: SyntheticRoomPreset = .studioRoom

    public var pointBudgetRatio: Double {
        Double(pointCount) / Double(max(1, configuration.pointBudgetLimit))
    }

    public var isNearPointBudget: Bool {
        pointBudgetRatio >= 0.80
    }

    private let backgroundProcessor = BackgroundDepthProcessor()
    private let metalCapturePipeline: MetalCapturePipeline?
    private let viewportLock = OSAllocatedUnfairLock(initialState: (size: CGSize(width: 1170, height: 2532), orientation: UIInterfaceOrientation.portrait))
    private let policyLock = OSAllocatedUnfairLock<ThermalMitigationPolicy>(
        initialState: ThermalMitigationPolicy.evaluate(
            thermalState: ProcessInfo.processInfo.thermalState,
            isLowPowerMode: ProcessInfo.processInfo.isLowPowerModeEnabled
        )
    )
    private let ciContext = CIContext()
    private let lightImpact = UIImpactFeedbackGenerator(style: .light)
    private let warningHaptic = UINotificationFeedbackGenerator()

    private var arSession: ARSession?
    private var defaultARSession: ARSession?
    public private(set) var roomPlanBridge: RoomPlanHybridBridge?
    public private(set) var finalizationPhase: CaptureFinalizationPhase = .idle
    private var demoTimer: Timer?
    private var demoVoxelGrid = SpatialVoxelGrid(voxelSize: 0.02)
    private var demoSourcePoints: [PointVertex] = []
    private var demoCursor = 0
    private var lastWarningHapticTime: TimeInterval = 0
    private var didFire80PercentHaptic = false
    private var lastAutoKeyframePosition: SIMD3<Float>?
    private var lastAutoKeyframeTime: TimeInterval = 0
    private var isStoppingForBudget = false

    override public init() {
        let cameraState = SharedARCameraState()
        sharedARCameraState = cameraState
        metalCapturePipeline = MetalCapturePipeline(sharedCameraState: cameraState)
        let budget = CaptureConfiguration.recommendedPointBudget(isPad: UIDevice.current.userInterfaceIdiom == .pad)
        configuration = CaptureProfile.standardRoom.makeConfiguration(pointBudgetLimit: budget)
        #if targetEnvironment(simulator)
            isLiDARSupported = false
            deviceCapability = .simulatorDemo
            isSceneMeshSupported = false
            isTorchAvailable = false
        #else
            let lidarSupported = ARWorldTrackingConfiguration.supportsFrameSemantics(.sceneDepth)
            isLiDARSupported = lidarSupported
            deviceCapability = lidarSupported ? .lidarDualSensor : .cameraPhotogrammetryOnly
            isSceneMeshSupported = ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh)
            let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back)
            isTorchAvailable = device?.hasTorch ?? false
        #endif
        super.init()
        let initialPolicy = thermalGovernor.policy
        thermalState = thermalGovernor.thermalState
        policyLock.withLock { $0 = initialPolicy }
        thermalGovernor.onPolicyChanged = { [weak self] nextPolicy in
            self?.handleThermalPolicyChange(nextPolicy)
        }
    }

    private func handleThermalPolicyChange(_ nextPolicy: ThermalMitigationPolicy) {
        policyLock.withLock { $0 = nextPolicy }
        thermalState = thermalGovernor.thermalState

        #if !targetEnvironment(simulator)
            if isTorchOn {
                if nextPolicy.torchMaxLevel <= 0.01 {
                    toggleTorch()
                } else if let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
                          device.hasTorch {
                    try? device.lockForConfiguration()
                    try? device.setTorchModeOn(level: nextPolicy.torchMaxLevel)
                    device.unlockForConfiguration()
                }
            }
        #endif

        if sessionMode == .objectCapture {
            if !nextPolicy.allowSceneMesh || nextPolicy.shouldEmergencyPauseAndSnapshot {
                objectCaptureBridge.pause()
            }
        } else if isLiDARSupported, isCapturing {
            if nextPolicy.shouldEmergencyPauseAndSnapshot, !isStoppingForBudget {
                isStoppingForBudget = true
                warningHaptic.notificationOccurred(.warning)
                stopCapture { [weak self] points in
                    guard let self else { return }
                    onThermalEmergencyPause?(points, lastCaptureQuality)
                }
                return
            }
            reconfigureLiveSession()
        }
    }

    public func startPreviewIfNeeded() {
        guard isLiDARSupported, sessionMode == .lidarCloud, !isCapturing else { return }
        if let existing = defaultARSession {
            arSession = existing
            existing.delegate = self
            existing.run(makeARConfiguration(), options: [])
            return
        }
        let session = ARSession()
        arSession = session
        defaultARSession = session
        session.delegate = self
        session.run(makeARConfiguration(), options: [])
    }

    /// Configures a Stage 2 relocalized `LiDAR Cloud` pass (`MEP 1cm`) targeting an existing
    /// RoomPlan envelope scan's `ARWorldMap` coordinate origin.
    public func prepareRelocalizedMEPAppend(worldMapData: Data?) {
        resumeWorldMapData = worldMapData
        isRelocalizedToWorldMap = false
        sawRelocalizingState = false
        normalTrackingStartTime = nil
        selectSessionMode(.lidarCloud)
        applyProfile(.detailMEP)
    }

    /// Cleanly releases camera ownership across `ARSession`, `RoomCaptureSession`, and `ObjectCaptureSession`
    /// before switching capture modes so no two frameworks contend for the rear sensor.
    public func selectSessionMode(_ newMode: CaptureSessionMode) {
        if newMode == sessionMode, newMode != .roomPlanPass || roomPlanBridge != nil {
            return
        }
        arSession?.pause()
        defaultARSession?.pause()
        roomPlanBridge?.cancel()
        objectCaptureBridge.cancel()
        sharedARCameraState.clear()
        emptyCaptureWarning = nil
        lastObjectCaptureResult = nil
        sessionMode = newMode

        switch newMode {
        case .lidarCloud:
            roomPlanBridge = nil
            trackingStatus = isLiDARSupported ? "LiDAR Ready — Tap Start" : "Ready"
            startPreviewIfNeeded()
        case .roomPlanPass:
            #if canImport(RoomPlan) && !targetEnvironment(simulator)
                if RoomPlanHybridBridge.isSupported {
                    roomPlanBridge = RoomPlanHybridBridge()
                    arSession = roomPlanBridge?.arSession
                }
            #endif
            liveRoomPlanObjectCount = 0
            trackingStatus = "RoomPlan Ready — Tap Start"
        case .objectCapture:
            roomPlanBridge = nil
            trackingStatus = "Object Capture Ready — Tap Start"
        }
    }

    public func applyProfile(_ profile: CaptureProfile) {
        let budget = CaptureConfiguration.recommendedPointBudget(isPad: UIDevice.current.userInterfaceIdiom == .pad)
        var next = profile.makeConfiguration(pointBudgetLimit: budget)
        next.useGravityAndHeading = configuration.useGravityAndHeading
        next.enableSceneMeshOverlay = configuration.enableSceneMeshOverlay
        next.autoShutterEnabled = configuration.autoShutterEnabled
        next.autoShutterDistanceMeters = configuration.autoShutterDistanceMeters
        configuration = next
    }

    public func toggleTorch() {
        #if !targetEnvironment(simulator)
            guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
                  device.hasTorch else {
                isTorchOn = false
                return
            }
            do {
                try device.lockForConfiguration()
                if isTorchOn {
                    device.torchMode = .off
                    isTorchOn = false
                } else if thermalGovernor.policy.torchMaxLevel > 0.01 {
                    try device.setTorchModeOn(level: thermalGovernor.policy.torchMaxLevel)
                    isTorchOn = true
                }
                device.unlockForConfiguration()
            } catch {
                isTorchOn = false
            }
        #endif
    }

    public func reconfigureLiveSession() {
        guard isLiDARSupported, isCapturing, let session = arSession else { return }
        session.run(makeARConfiguration(), options: [])
    }

    public func updateViewport(size: CGSize, orientation: UIInterfaceOrientation) {
        guard size.width > 1, size.height > 1 else { return }
        viewportLock.withLock { state in
            state.size = size
            state.orientation = orientation
        }
    }

    public var sessionMode: CaptureSessionMode = .lidarCloud
    public var liveRoomPlanObjectCount: Int = 0
    public var activeDisplaySession: ARSession? { arSession }

    public func attachSession(_ session: ARSession) {
        defaultARSession = session
        if arSession == nil {
            arSession = session
            session.delegate = self
        }
    }

    public func startCapture() {
        emptyCaptureWarning = nil
        lastObjectCaptureResult = nil
        livePoints = []
        livePatchBatch = LivePointPatchBatch(totalCount: 0, patches: [])
        pointCount = 0
        capturedKeyframes = []
        isCapturingKeyframe = false
        isLowLightWarningActive = false
        currentAmbientLumens = nil
        isVelocityWarningActive = false
        isSessionInterrupted = false
        flyingPixelsRejectedCount = 0
        didAutoPauseForBudget = false
        didFire80PercentHaptic = false
        isStoppingForBudget = false
        lastAutoKeyframePosition = nil
        lastAutoKeyframeTime = 0
        isRelocalizedToWorldMap = false
        sawRelocalizingState = false
        normalTrackingStartTime = nil
        thermalState = ProcessInfo.processInfo.thermalState
        isCapturing = true
        isPaused = false
        liveRevision = UUID()
        UIApplication.shared.isIdleTimerDisabled = true
        lightImpact.impactOccurred()

        if isLiDARSupported {
            lastCapturedMesh = nil
            lastRoomPlanPriors = []
            lastWorldMapData = nil

            #if canImport(RealityKit) && !targetEnvironment(simulator)
                if sessionMode == .objectCapture, isObjectCaptureSupported {
                    defaultARSession?.pause()
                    arSession?.pause()
                    roomPlanBridge?.cancel()
                    roomPlanBridge = nil
                    sharedARCameraState.clear()
                    trackingStatus = "Object Capture — Frame Equipment"
                    objectCaptureBridge.start(targetMode: objectCaptureTargetMode)
                    return
                }
            #endif

            #if canImport(RoomPlan) && !targetEnvironment(simulator)
                if sessionMode == .roomPlanPass, RoomPlanHybridBridge.isSupported {
                    defaultARSession?.pause()
                    arSession?.pause()
                    objectCaptureBridge.cancel()
                    sharedARCameraState.clear()
                    let bridge = roomPlanBridge ?? RoomPlanHybridBridge()
                    bridge.onLiveMetricsChanged = { [weak self] walls, openings, objects in
                        guard let self else { return }
                        liveRoomPlanObjectCount = walls + openings + objects
                        trackingStatus = "RoomPlan: \(walls)W · \(openings)O · \(objects)Obj"
                    }
                    roomPlanBridge = bridge
                    arSession = bridge.arSession
                    liveRoomPlanObjectCount = 0
                    trackingStatus = "RoomPlan Pass — Scan Room"
                    bridge.start()
                    return
                }
            #endif

            trackingStatus = resumeWorldMapData != nil ? "Relocalizing World Map..." : "Starting LiDAR..."
            backgroundProcessor.configureAndStart(configuration: configuration)
            setWhiteBalanceLocked(configuration.lockWhiteBalanceDuringScan)
            startARSession()
        } else {
            trackingStatus = "Simulated LiDAR Capture"
            lastCapturedMesh = nil
            lastRoomPlanPriors = []
            lastWorldMapData = nil
            demoVoxelGrid = SpatialVoxelGrid(voxelSize: configuration.voxelSizeMeters, minimumCapacity: 50000)
            startDemoCaptureStream()
        }
    }

    private func setWhiteBalanceLocked(_ locked: Bool) {
        #if !targetEnvironment(simulator)
            guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back) else { return }
            do {
                try device.lockForConfiguration()
                if locked, device.isWhiteBalanceModeSupported(.locked) {
                    device.whiteBalanceMode = .locked
                } else if device.isWhiteBalanceModeSupported(.continuousAutoWhiteBalance) {
                    device.whiteBalanceMode = .continuousAutoWhiteBalance
                }
                device.unlockForConfiguration()
            } catch {}
        #endif
    }

    public func togglePause() {
        guard isCapturing else { return }
        isPaused.toggle()
        if sessionMode == .objectCapture {
            if isPaused {
                objectCaptureBridge.pause()
            } else {
                objectCaptureBridge.resume()
            }
            trackingStatus = isPaused ? "Paused" : "Object Capture"
            return
        }
        backgroundProcessor.setPaused(isPaused)
        trackingStatus = isPaused ? "Paused" : (isLiDARSupported ? "Scanning (LiDAR)" : "Simulated LiDAR Capture")
    }

    public func skipRoomPlanBeautification() {
        roomPlanBridge?.skipBeautificationAndUseLiveDraft()
    }

    public func dismissFinalization() {
        finalizationPhase = .idle
    }

    public func stopCapture(completion: @escaping @MainActor ([PointVertex]) -> Void) {
        isCapturing = false
        isPaused = false
        demoTimer?.invalidate()
        demoTimer = nil
        UIApplication.shared.isIdleTimerDisabled = false
        if isTorchOn { toggleTorch() }
        setWhiteBalanceLocked(false)
        let startedAt = Date()

        if isLiDARSupported, sessionMode == .objectCapture {
            trackingStatus = "Reconstructing Object..."
            var steps = CaptureFinalizationState.initialSteps(for: .objectCapture)
            let shotCount = objectCaptureBridge.capturedImageCount
            steps = CaptureFinalizationState.updatingStep(steps, id: "shots", status: .completed, detail: "\(shotCount) shots captured")
            steps = CaptureFinalizationState.updatingStep(steps, id: "reconstruct", status: .active, detail: "Packaging photogrammetry / over-capture…")
            finalizationPhase = .processing(mode: .objectCapture, startedAt: startedAt, steps: steps, canSkipBeautify: false)

            Task { @MainActor [weak self] in
                guard let self else { return }
                let result = await objectCaptureBridge.finishAndReconstruct()
                lastObjectCaptureResult = result
                if let result {
                    steps = CaptureFinalizationState.updatingStep(
                        steps,
                        id: "reconstruct",
                        status: .completed,
                        detail: result.usdzURL != nil ? "On-device USDZ reconstructed" : "Over-capture ready for Mac/Cloud"
                    )
                    steps = CaptureFinalizationState.updatingStep(
                        steps,
                        id: "validate",
                        status: .completed,
                        detail: "\(result.capturedImageCount) shots verified"
                    )
                    finalizationPhase = .readyForHandoff(
                        summary: CaptureFinalizationSummary(
                            mode: .objectCapture,
                            keyframeCount: result.capturedImageCount,
                            elapsedSeconds: Date().timeIntervalSince(startedAt),
                            usdzURL: result.usdzURL
                        ),
                        steps: steps
                    )
                    trackingStatus = "Object Capture Complete (\(result.capturedImageCount) shots)"
                } else {
                    emptyCaptureWarning = "Object Capture stopped before finishing reconstruction."
                    trackingStatus = "Object Capture Stopped"
                    finalizationPhase = .failed(mode: .objectCapture, message: emptyCaptureWarning ?? "Object Capture stopped early.")
                }
                completion([])
            }
            return
        }

        if isLiDARSupported, sessionMode == .roomPlanPass {
            let bridge = roomPlanBridge
            let initialSteps = CaptureFinalizationState.initialSteps(for: .roomPlanPass, roomElementCount: liveRoomPlanObjectCount)
            var currentSteps = initialSteps
            trackingStatus = "Processing RoomPlan + WorldMap..."
            finalizationPhase = .processing(mode: .roomPlanPass, startedAt: startedAt, steps: currentSteps, canSkipBeautify: false)

            let finishRoomPlan: @MainActor ([RoomPlanPriorObject], Data?) -> Void = { [weak self] priors, mapData in
                guard let self else { return }
                // Release RoomPlanBridge only AFTER async WorldMap + RoomBuilder callbacks have delivered
                roomPlanBridge = nil
                lastRoomPlanPriors = priors
                lastWorldMapData = mapData

                let walls = priors.filter { $0.suggestedSemanticClass == .wall || $0.suggestedSemanticClass == .floor }.count
                let openings = priors.filter {
                    $0.suggestedSemanticClass == .door || $0.suggestedSemanticClass == .window || $0.suggestedSemanticClass == .penetration
                }.count
                let fixtures = max(0, priors.count - walls - openings)

                currentSteps = CaptureFinalizationState.updatingStep(
                    currentSteps,
                    id: "roombuilder",
                    status: priors.isEmpty ? .warning : .completed,
                    detail: "\(walls) walls/slabs · \(openings) openings · \(fixtures) fixtures"
                )
                currentSteps = CaptureFinalizationState.updatingStep(
                    currentSteps,
                    id: "ifc_shell",
                    status: .active,
                    detail: "Generating IFC4 shell & hosted openings…"
                )
                finalizationPhase = .processing(mode: .roomPlanPass, startedAt: startedAt, steps: currentSteps, canSkipBeautify: false)

                let peakThermal = CaptureFrameFilters.thermalLabel(ProcessInfo.processInfo.thermalState)
                Task { @MainActor [weak self] in
                    let shell = await Task.detached(priority: .userInitiated) {
                        RoomPlanIFCAuthoringEngine.buildIFCShell(from: priors, spacingMeters: 0.05)
                    }.value
                    guard let self else { return }
                    let finalPoints = shell.points
                    // RoomPlan uses gravity-leveled local UCS (`ENGCRS` LoGeoRef10), never compass heading
                    var quality = CaptureQualitySummary(
                        lightingQuality: .optimal,
                        captureProfileName: "RoomPlan Pass",
                        usedGravityAndHeading: false,
                        peakThermalState: peakThermal,
                        capturedRoomPlanObjectCount: priors.count,
                        hasLiDARDetailPass: false
                    )
                    quality.capturedRoomPlanObjectCount = priors.count
                    livePoints = finalPoints
                    livePatchBatch = nil
                    pointCount = finalPoints.count
                    lastCapturedMesh = nil
                    lastCaptureQuality = quality
                    liveRevision = UUID()
                    if finalPoints.isEmpty {
                        let msg = "No walls or room elements were detected. Pan slowly across walls and corners before tapping Finish."
                        emptyCaptureWarning = msg
                        trackingStatus = "No room elements detected"
                        finalizationPhase = .failed(mode: .roomPlanPass, message: msg)
                    } else {
                        currentSteps = CaptureFinalizationState.updatingStep(
                            currentSteps,
                            id: "ifc_shell",
                            status: .completed,
                            detail: "\(shell.groups.count) IFC elements · \(shell.openings.count) openings"
                        )
                        trackingStatus = "RoomPlan: \(shell.groups.count) IFC elems, \(shell.openings.count) openings"
                        finalizationPhase = .readyForHandoff(
                            summary: CaptureFinalizationSummary(
                                mode: .roomPlanPass,
                                wallCount: walls,
                                openingCount: openings,
                                fixtureCount: fixtures,
                                pointCount: finalPoints.count,
                                worldMapBytes: mapData?.count ?? 0,
                                elapsedSeconds: Date().timeIntervalSince(startedAt),
                                isTexturedMeshEligible: true
                            ),
                            steps: currentSteps
                        )
                    }
                    completion(finalPoints)
                }
            }

            if let bridge {
                bridge.stopAndExportPriorsWithWorldMap(
                    onStageUpdate: { [weak self] stage, bytes in
                        guard let self else { return }
                        switch stage {
                        case "worldmap_done":
                            if let bytes, bytes > 0 {
                                let mb = Double(bytes) / 1_048_576.0
                                currentSteps = CaptureFinalizationState.updatingStep(
                                    currentSteps,
                                    id: "worldmap",
                                    status: .completed,
                                    detail: String(format: "Locked (%.1f MB) — Stage 2 MEP Ready", mb)
                                )
                            } else {
                                currentSteps = CaptureFinalizationState.updatingStep(
                                    currentSteps,
                                    id: "worldmap",
                                    status: .warning,
                                    detail: "Local frame only (no ARWorldMap returned)"
                                )
                            }
                            finalizationPhase = .processing(mode: .roomPlanPass, startedAt: startedAt, steps: currentSteps, canSkipBeautify: false)
                        case "roombuilder_start":
                            currentSteps = CaptureFinalizationState.updatingStep(
                                currentSteps,
                                id: "roombuilder",
                                status: .active,
                                detail: "Refining \(liveRoomPlanObjectCount) detected room elements…"
                            )
                            finalizationPhase = .processing(mode: .roomPlanPass, startedAt: startedAt, steps: currentSteps, canSkipBeautify: false)
                            Task { @MainActor [weak self] in
                                try? await Task.sleep(for: .milliseconds(4000))
                                guard let self,
                                      case let .processing(mode, sAt, st, _) = finalizationPhase,
                                      mode == .roomPlanPass else { return }
                                finalizationPhase = .processing(mode: mode, startedAt: sAt, steps: st, canSkipBeautify: true)
                            }
                        default:
                            break
                        }
                    },
                    completion: finishRoomPlan
                )
            } else {
                finishRoomPlan([], nil)
            }
            return
        }

        if isLiDARSupported {
            let activeSession = arSession
            var currentSteps = CaptureFinalizationState.initialSteps(for: .lidarCloud)
            finalizationPhase = .processing(mode: .lidarCloud, startedAt: startedAt, steps: currentSteps, canSkipBeautify: false)

            // Harvest final ARMeshAnchors once on stop instead of deep-copying every delegate tick
            if let frameAnchors = activeSession?.currentFrame?.anchors {
                backgroundProcessor.setFinalMeshAnchors(frameAnchors.compactMap { $0 as? ARMeshAnchor })
            }
            let finishBlock: @MainActor (Data?) -> Void = { [weak self] mapData in
                guard let self else { return }
                lastWorldMapData = mapData
                let mapMB = Double(mapData?.count ?? 0) / 1_048_576.0
                currentSteps = CaptureFinalizationState.updatingStep(
                    currentSteps,
                    id: "worldmap",
                    status: (mapData?.isEmpty == false) ? .completed : .warning,
                    detail: (mapData?.isEmpty == false) ? String(format: "Locked (%.1f MB)", mapMB) : "Local anchor only"
                )
                currentSteps = CaptureFinalizationState.updatingStep(
                    currentSteps,
                    id: "extract",
                    status: .active,
                    detail: "Extracting voxel cloud & submap loop-closure stitch…"
                )
                finalizationPhase = .processing(mode: .lidarCloud, startedAt: startedAt, steps: currentSteps, canSkipBeautify: false)
                let baseSteps = currentSteps
                activeSession?.pause()
                backgroundProcessor.stopAndExtract { [weak self] rawExtracted, mesh, quality in
                    Task { @MainActor in
                        guard let self else { return }
                        self.livePoints = rawExtracted
                        self.livePatchBatch = nil
                        self.pointCount = rawExtracted.count
                        self.lastCapturedMesh = mesh
                        self.lastCaptureQuality = quality
                        self.liveRevision = UUID()
                        if rawExtracted.isEmpty {
                            let msg = "No LiDAR points captured yet. Move slowly 0.8–3.0 m from surfaces before tapping Finish."
                            self.emptyCaptureWarning = msg
                            self.trackingStatus = "No points captured"
                            self.finalizationPhase = .failed(mode: .lidarCloud, message: msg)
                        } else {
                            var doneSteps = CaptureFinalizationState.updatingStep(
                                baseSteps,
                                id: "extract",
                                status: .completed,
                                detail: "\(rawExtracted.count.formatted()) metric points ready"
                            )
                            doneSteps = CaptureFinalizationState.updatingStep(
                                doneSteps,
                                id: "scorecard",
                                status: .completed,
                                detail: quality.isTexturedMeshEligible ? "RGB Optimal" : "Low-Light RGB"
                            )
                            self.trackingStatus = "Captured \(rawExtracted.count.formatted()) points"
                            self.finalizationPhase = .readyForHandoff(
                                summary: CaptureFinalizationSummary(
                                    mode: .lidarCloud,
                                    pointCount: rawExtracted.count,
                                    keyframeCount: self.capturedKeyframes.count,
                                    meshTriangleCount: mesh?.triangleCount ?? 0,
                                    worldMapBytes: mapData?.count ?? 0,
                                    elapsedSeconds: Date().timeIntervalSince(startedAt),
                                    isTexturedMeshEligible: quality.isTexturedMeshEligible
                                ),
                                steps: doneSteps
                            )
                        }
                        completion(rawExtracted)
                    }
                }
            }
            if let activeSession {
                activeSession.getCurrentWorldMap { worldMap, _ in
                    let data = worldMap.flatMap { try? NSKeyedArchiver.archivedData(withRootObject: $0, requiringSecureCoding: true) }
                    Task { @MainActor in
                        finishBlock(data)
                    }
                }
            } else {
                finishBlock(nil)
            }
        } else {
            let finalPoints = demoVoxelGrid.extractPoints()
            let quality = CaptureQualitySummary(
                lightingQuality: isLowLightWarningActive ? .lowLightUntextured : .optimal,
                captureProfileName: configuration.profile.rawValue,
                usedGravityAndHeading: configuration.useGravityAndHeading,
                flyingPixelsRejectedCount: flyingPixelsRejectedCount,
                reachedPointBudgetLimit: didAutoPauseForBudget,
                peakThermalState: CaptureFrameFilters.thermalLabel(ProcessInfo.processInfo.thermalState)
            )
            livePoints = finalPoints
            livePatchBatch = nil
            pointCount = finalPoints.count
            lastCaptureQuality = quality
            liveRevision = UUID()
            if finalPoints.isEmpty {
                let msg = "No simulated points captured yet. Wait a moment after pressing Start before tapping Finish."
                emptyCaptureWarning = msg
                trackingStatus = "No points captured"
                finalizationPhase = .failed(mode: .lidarCloud, message: msg)
            } else {
                var steps = CaptureFinalizationState.initialSteps(for: .lidarCloud)
                steps = CaptureFinalizationState.updatingStep(steps, id: "worldmap", status: .completed, detail: "Simulated local anchor")
                steps = CaptureFinalizationState.updatingStep(steps, id: "extract", status: .completed, detail: "\(finalPoints.count.formatted()) points extracted")
                steps = CaptureFinalizationState.updatingStep(steps, id: "scorecard", status: .completed, detail: quality.isTexturedMeshEligible ? "RGB Optimal" : "Low-Light RGB")
                trackingStatus = "Captured \(finalPoints.count.formatted()) points"
                finalizationPhase = .readyForHandoff(
                    summary: CaptureFinalizationSummary(
                        mode: .lidarCloud,
                        pointCount: finalPoints.count,
                        keyframeCount: capturedKeyframes.count,
                        elapsedSeconds: Date().timeIntervalSince(startedAt),
                        isTexturedMeshEligible: quality.isTexturedMeshEligible
                    ),
                    steps: steps
                )
            }
            completion(finalPoints)
        }
    }

    public func captureKeyframePhoto(caption: String = "") {
        guard !isCapturingKeyframe else { return }
        let idx = capturedKeyframes.count + 1
        let resolvedCaption = caption.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "Field Photo \(idx)"
            : caption

        if isLiDARSupported, let session = arSession {
            isCapturingKeyframe = true
            let context = ciContext
            session.captureHighResolutionFrame { [weak self] frame, _ in
                guard let frame else {
                    Task { @MainActor in
                        self?.isCapturingKeyframe = false
                    }
                    return
                }
                let vpOrientation = self?.viewportLock.withLock { $0.orientation } ?? .portrait
                let exifValue = switch vpOrientation {
                case .portrait: 6
                case .portraitUpsideDown: 8
                case .landscapeLeft: 3
                default: 1
                }
                let encoded = MetricKeyframeEncoder.encode(frame: frame, orientation: exifValue, ciContext: context)
                let buffer = frame.capturedImage
                let imgW = CVPixelBufferGetWidth(buffer)
                let imgH = CVPixelBufferGetHeight(buffer)
                let t = frame.camera.transform
                let k = frame.camera.intrinsics
                let camPos = SIMD3<Float>(t.columns.3.x, t.columns.3.y, t.columns.3.z)
                let camForward = -SIMD3<Float>(t.columns.2.x, t.columns.2.y, t.columns.2.z)
                let camUp = SIMD3<Float>(t.columns.1.x, t.columns.1.y, t.columns.1.z)
                let tCols = [
                    t.columns.0.x, t.columns.0.y, t.columns.0.z, t.columns.0.w,
                    t.columns.1.x, t.columns.1.y, t.columns.1.z, t.columns.1.w,
                    t.columns.2.x, t.columns.2.y, t.columns.2.z, t.columns.2.w,
                    t.columns.3.x, t.columns.3.y, t.columns.3.z, t.columns.3.w,
                ]
                let kCols = [
                    k.columns.0.x, k.columns.0.y, k.columns.0.z,
                    k.columns.1.x, k.columns.1.y, k.columns.1.z,
                    k.columns.2.x, k.columns.2.y, k.columns.2.z,
                ]
                let keyframeID = UUID()
                let ext = encoded?.fileExtension ?? "heic"
                let filename = "keyframe_\(keyframeID.uuidString.prefix(8).lowercased()).\(ext)"
                let keyframe = PosedKeyframe(
                    id: keyframeID,
                    filename: filename,
                    caption: resolvedCaption,
                    imageWidth: imgW,
                    imageHeight: imgH,
                    cameraPosition: camPos,
                    cameraForward: camForward,
                    cameraUp: camUp,
                    transformColumns: tCols,
                    intrinsicsColumns: kCols,
                    isHighResHardwarePhoto: true,
                    exifOrientation: exifValue
                )
                Task { @MainActor in
                    guard let self else { return }
                    if let data = encoded?.data {
                        self.capturedKeyframes.append((keyframe: keyframe, jpegData: data))
                        self.lightImpact.impactOccurred()
                    }
                    self.isCapturingKeyframe = false
                }
            }
        } else {
            let previewPts = demoVoxelGrid.extractPoints()
            guard !previewPts.isEmpty,
                  let jpeg = ScanThumbnailRenderer.renderJPEG(points: previewPts, width: 960, height: 640) else {
                return
            }
            var cam = OrbitCameraController()
            cam.fit(bounds: BoundingBox3D.compute(from: previewPts))
            let eye = cam.eyePosition
            let forward = simd_normalize(cam.target - eye)
            let keyframeID = UUID()
            let filename = "keyframe_\(keyframeID.uuidString.prefix(8).lowercased()).jpg"
            let identity4: [Float] = [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, eye.x, eye.y, eye.z, 1]
            let approxK: [Float] = [700, 0, 0, 0, 700, 0, 480, 320, 1]
            let kf = PosedKeyframe(
                id: keyframeID,
                filename: filename,
                caption: resolvedCaption,
                imageWidth: 960,
                imageHeight: 640,
                cameraPosition: eye,
                cameraForward: forward,
                cameraUp: SIMD3<Float>(0, 1, 0),
                transformColumns: identity4,
                intrinsicsColumns: approxK,
                isHighResHardwarePhoto: false
            )
            capturedKeyframes.append((keyframe: kf, jpegData: jpeg))
            lightImpact.impactOccurred()
        }
    }

    public func reset() {
        demoTimer?.invalidate()
        demoTimer = nil
        arSession?.pause()
        defaultARSession?.pause()
        roomPlanBridge?.cancel()
        roomPlanBridge = nil
        objectCaptureBridge.cancel()
        finalizationPhase = .idle
        emptyCaptureWarning = nil
        UIApplication.shared.isIdleTimerDisabled = false
        if isTorchOn { toggleTorch() }
        backgroundProcessor.reset()
        demoVoxelGrid.clear()
        isCapturing = false
        isPaused = false
        isSessionInterrupted = false
        isCapturingKeyframe = false
        capturedKeyframes = []
        livePoints = []
        livePatchBatch = nil
        pointCount = 0
        estimatedFPS = 0
        isLowLightWarningActive = false
        currentAmbientLumens = nil
        isVelocityWarningActive = false
        flyingPixelsRejectedCount = 0
        didAutoPauseForBudget = false
        didFire80PercentHaptic = false
        isStoppingForBudget = false
        liveARViewProjectionMatrix = nil
        sharedARCameraState.clear()
        liveRevision = UUID()
        trackingStatus = "Ready"
    }

    private func triggerDebouncedWarningHaptic() {
        let now = Date().timeIntervalSinceReferenceDate
        guard now - lastWarningHapticTime >= 2.5 else { return }
        lastWarningHapticTime = now
        warningHaptic.notificationOccurred(.warning)
    }

    private nonisolated static func applyEXIFOrientation(_ jpegData: Data, orientation: Int) -> Data? {
        guard let src = CGImageSourceCreateWithData(jpegData as CFData, nil) else { return nil }
        let out = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(out, "public.jpeg" as CFString, 1, nil) else { return nil }
        let props: [CFString: Any] = [kCGImagePropertyOrientation: orientation]
        CGImageDestinationAddImageFromSource(dest, src, 0, props as CFDictionary)
        guard CGImageDestinationFinalize(dest) else { return nil }
        return out as Data
    }

    private func makeARConfiguration() -> ARWorldTrackingConfiguration {
        let config = ARWorldTrackingConfiguration()
        let policy = thermalGovernor.policy
        // Match Apple RoomPlan's internal `.gravity` ARWorldMap coordinate frame when relocalizing Stage 2 MEP scans
        if resumeWorldMapData != nil {
            config.worldAlignment = .gravity
        } else {
            config.worldAlignment = configuration.useGravityAndHeading ? .gravityAndHeading : .gravity
        }
        // Keep planeDetection off so Scene Geometry preserves unflattened MEP/trim/jamb detail
        config.planeDetection = []
        if configuration.useSmoothedDepth,
           ARWorldTrackingConfiguration.supportsFrameSemantics(.smoothedSceneDepth) {
            config.frameSemantics.insert(.smoothedSceneDepth)
            if configuration.enableRawSmoothDisagreementGate,
               ARWorldTrackingConfiguration.supportsFrameSemantics(.sceneDepth) {
                config.frameSemantics.insert(.sceneDepth)
            }
        } else if ARWorldTrackingConfiguration.supportsFrameSemantics(.sceneDepth) {
            config.frameSemantics.insert(.sceneDepth)
        }
        // Thermal-gated Scene Reconstruction: drop classification at .fair and mesh at .serious/.critical
        if !policy.allowSceneMesh {
            config.sceneReconstruction = []
        } else if policy.allowMeshClassification,
                  configuration.enableSceneMeshOverlay || configuration.profile != .largeSpace,
                  ARWorldTrackingConfiguration.supportsSceneReconstruction(.meshWithClassification) {
            config.sceneReconstruction = .meshWithClassification
        } else if ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh) {
            config.sceneReconstruction = .mesh
        }
        if let mapData = resumeWorldMapData,
           let worldMap = try? NSKeyedUnarchiver.unarchivedObject(ofClass: ARWorldMap.self, from: mapData) {
            config.initialWorldMap = worldMap
        }
        return config
    }

    private func startARSession() {
        roomPlanBridge = nil
        objectCaptureBridge.cancel()
        let session = defaultARSession ?? arSession ?? ARSession()
        defaultARSession = session
        arSession = session
        session.delegate = self
        session.run(makeARConfiguration(), options: resumeWorldMapData == nil ? [.resetTracking, .removeExistingAnchors] : [])
    }

    private func startDemoCaptureStream() {
        demoTimer?.invalidate()
        demoSourcePoints = SyntheticRoomGenerator.generate(
            preset: demoPreset,
            voxelSize: max(0.03, configuration.voxelSizeMeters),
            includeOutliers: true,
            seed: UInt64(Date().timeIntervalSince1970)
        )
        demoCursor = 0
        estimatedFPS = 30.0

        let timer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.stepDemoCapture()
            }
        }
        demoTimer = timer
    }

    private func stepDemoCapture() {
        guard isCapturing, !isPaused else { return }
        guard demoCursor < demoSourcePoints.count else {
            trackingStatus = "Demo Room Complete (\(pointCount.formatted()) pts)"
            return
        }

        let batchSize = 1800
        let end = min(demoCursor + batchSize, demoSourcePoints.count)
        let minConf = configuration.minimumConfidence.rawValue
        let cap = configuration.pointBudgetLimit
        for i in demoCursor ..< end {
            let pt = demoSourcePoints[i]
            if pt.confidence >= minConf {
                demoVoxelGrid.insert(pt, sensorDepthMeters: 2.0, maxSlots: cap)
            }
        }
        demoCursor = end
        if let patch = demoVoxelGrid.consumePendingPatchBatch() {
            livePatchBatch = patch
            pointCount = patch.totalCount
        }
    }

    private func applyTelemetry(_ telemetry: CaptureTelemetrySnapshot) {
        estimatedFPS = telemetry.fps
        trackingStatus = telemetry.trackingStatus
        thermalState = telemetry.thermalState
        flyingPixelsRejectedCount = telemetry.flyingPixelsRejected
        centerTargetDepthMeters = telemetry.centerTargetDepthMeters
        rangeCoachingZone = CaptureFrameFilters.evaluateRangeZone(medianDepthMeters: telemetry.centerTargetDepthMeters)
        currentAmbientLumens = telemetry.ambientLumens

        let lowLightTransition = telemetry.isLowLightWarning && !isLowLightWarningActive
        isLowLightWarningActive = telemetry.isLowLightWarning
        isVelocityWarningActive = telemetry.isVelocityWarning

        if lowLightTransition || telemetry.isVelocityWarning {
            triggerDebouncedWarningHaptic()
        }

        if let batch = telemetry.patchBatch {
            livePatchBatch = batch
            pointCount = batch.totalCount
        } else if telemetry.pointCount >= 0 {
            pointCount = telemetry.pointCount
        }

        if isNearPointBudget, !didFire80PercentHaptic {
            didFire80PercentHaptic = true
            triggerDebouncedWarningHaptic()
        }

        if telemetry.reachedPointBudget, isCapturing, !isStoppingForBudget {
            isStoppingForBudget = true
            didAutoPauseForBudget = true
            warningHaptic.notificationOccurred(.warning)
            stopCapture { [weak self] points in
                guard let self else { return }
                onAutoBudgetReached?(points, lastCaptureQuality)
            }
        }
    }

    private func maybeAutoCaptureKeyframe(cameraTransform: simd_float4x4, timestamp: TimeInterval) {
        let policy = thermalGovernor.policy
        guard isLiDARSupported, isCapturing, !isPaused,
              configuration.autoShutterEnabled,
              policy.allowAutoShutter,
              !isVelocityWarningActive,
              !isLowLightWarningActive,
              !isCapturingKeyframe else {
            return
        }
        let pos = SIMD3<Float>(cameraTransform.columns.3.x, cameraTransform.columns.3.y, cameraTransform.columns.3.z)
        guard let lastPos = lastAutoKeyframePosition else {
            lastAutoKeyframePosition = pos
            lastAutoKeyframeTime = timestamp
            return
        }
        let effectiveDist = configuration.autoShutterDistanceMeters * max(1.0, policy.autoShutterDistanceMultiplier)
        let dist = simd_distance(pos, lastPos)
        if dist >= effectiveDist, timestamp - lastAutoKeyframeTime >= 2.5 {
            lastAutoKeyframePosition = pos
            lastAutoKeyframeTime = timestamp
            captureKeyframePhoto(caption: "Auto Keyframe \(capturedKeyframes.count + 1)")
        }
    }
}

extension LiDARCaptureManager: ARSessionDelegate {
    private func maybeDropSubmapAnchor(cameraTransform: simd_float4x4) {
        guard isLiDARSupported, isCapturing, !isPaused, configuration.enableDynamicHygiene, let session = arSession else { return }
        let pos = SIMD3<Float>(cameraTransform.columns.3.x, cameraTransform.columns.3.y, cameraTransform.columns.3.z)
        if let last = backgroundProcessor.lastSubmapAnchorPosition(), simd_distance(pos, last) < 2.0 {
            return
        }
        let anchor = ARAnchor(name: "SubmapAnchor", transform: cameraTransform)
        session.add(anchor: anchor)
        backgroundProcessor.setActiveSubmapAnchor(id: anchor.identifier, transform: anchor.transform, position: pos)
    }

    public nonisolated func session(_ session: ARSession, didAdd anchors: [ARAnchor]) {
        backgroundProcessor.handleAnchorUpdates(anchors)
    }

    public nonisolated func session(_ session: ARSession, didUpdate anchors: [ARAnchor]) {
        backgroundProcessor.handleAnchorUpdates(anchors)
    }

    public nonisolated func session(_ session: ARSession, didUpdate frame: ARFrame) {
        let vpState = viewportLock.withLock { $0 }
        let policy = policyLock.withLock { $0 }
        let viewMat = frame.camera.viewMatrix(for: vpState.orientation)
        let projMat = frame.camera.projectionMatrix(
            for: vpState.orientation,
            viewportSize: vpState.size,
            zNear: 0.05,
            zFar: 50.0
        )
        let vpMatrix = projMat * viewMat
        let camTransform = frame.camera.transform
        let timestamp = frame.timestamp
        let isNormal = frame.camera.trackingState == .normal
        let ambientLumens = frame.lightEstimate.map { Double($0.ambientIntensity) }
        let camOrigin = SIMD3<Float>(camTransform.columns.3.x, camTransform.columns.3.y, camTransform.columns.3.z)

        // Invert ARKit displayTransform so fullscreen quad UVs sample the rotated/cropped camera buffer cleanly
        let dt = frame.displayTransform(for: vpState.orientation, viewportSize: vpState.size).inverted()
        let uvTransform = simd_float3x3(
            SIMD3(Float(dt.a), Float(dt.b), 0),
            SIMD3(Float(dt.c), Float(dt.d), 0),
            SIMD3(Float(dt.tx), Float(dt.ty), 1)
        )

        if let pipeline = metalCapturePipeline {
            let decision = backgroundProcessor.evaluateFrameForGPU(frame: frame, policy: policy) { [weak self] telemetry in
                Task { @MainActor in
                    self?.applyTelemetry(telemetry)
                }
            }
            let input = FrameProcessInput(
                shouldUnproject: decision.shouldUnproject,
                config: decision.config,
                effectiveStride: decision.effectiveStride,
                viewProjectionMatrix: vpMatrix,
                displayTransform: uvTransform
            )
            let dispatched = pipeline.processCameraAndDepth(frame: frame, input: input) { [weak self] samples, rejects, centerDepth in
                guard let self else { return }
                backgroundProcessor.ingestGPUCompactedSamples(
                    samples,
                    rejects: rejects,
                    meta: (camOrigin, timestamp, ambientLumens, decision, centerDepth)
                ) { telemetry in
                    Task { @MainActor in
                        self.applyTelemetry(telemetry)
                    }
                }
            }
            if decision.shouldUnproject, !dispatched {
                backgroundProcessor.markIdle()
            }
        } else {
            // Fallback only if Metal compute pipeline failed to initialize
            sharedARCameraState.update(
                viewProjectionMatrix: vpMatrix,
                cameraTexture: nil,
                displayTransform: uvTransform
            )
            backgroundProcessor.tryEnqueue(frame: frame) { [weak self] telemetry in
                Task { @MainActor in
                    self?.applyTelemetry(telemetry)
                }
            }
        }

        // Track ARWorldMap relocalization status cleanly before declaring UCS locked
        let trackingState = frame.camera.trackingState
        let mappingStatus = frame.worldMappingStatus
        if case .limited(.relocalizing) = trackingState {
            Task { @MainActor [weak self] in
                guard let self, resumeWorldMapData != nil else { return }
                sawRelocalizingState = true
                normalTrackingStartTime = nil
                isRelocalizedToWorldMap = false
            }
        } else if isNormal {
            Task { @MainActor [weak self] in
                guard let self else { return }
                if resumeWorldMapData != nil, !isRelocalizedToWorldMap {
                    if sawRelocalizingState {
                        isRelocalizedToWorldMap = true
                        trackingStatus = "✓ Locked to RoomPlan UCS"
                    } else if mappingStatus != .notAvailable {
                        if let start = normalTrackingStartTime {
                            if timestamp - start >= 1.2 {
                                isRelocalizedToWorldMap = true
                                trackingStatus = "✓ Locked to RoomPlan UCS"
                            }
                        } else {
                            normalTrackingStartTime = timestamp
                        }
                    }
                }
                maybeDropSubmapAnchor(cameraTransform: camTransform)
                maybeAutoCaptureKeyframe(cameraTransform: camTransform, timestamp: timestamp)
            }
        }
    }

    public nonisolated func sessionWasInterrupted(_ session: ARSession) {
        Task { @MainActor [weak self] in
            guard let self else { return }
            isSessionInterrupted = true
            backgroundProcessor.setPaused(true)
            trackingStatus = "Session Interrupted — Paused"
        }
    }

    public nonisolated func sessionInterruptionEnded(_ session: ARSession) {
        Task { @MainActor [weak self] in
            guard let self else { return }
            isSessionInterrupted = false
            if isCapturing, !isPaused {
                backgroundProcessor.setPaused(false)
            }
            trackingStatus = "Relocalizing — Pan Slowly..."
        }
    }

    public nonisolated func sessionShouldAttemptRelocalization(_ session: ARSession) -> Bool {
        true
    }
}
