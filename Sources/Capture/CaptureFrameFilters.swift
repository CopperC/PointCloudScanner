import Foundation
import simd

public enum PoseGateDecision: Equatable, Sendable {
    case ingest
    case skipVelocityTooFast(linearSpeed: Float, angularSpeedDeg: Float)
    case skipPoseUnchanged
}

public struct PoseMotionSample: Sendable {
    public let previousTransform: simd_float4x4?
    public let lastIngestedTransform: simd_float4x4?
    public let currentTransform: simd_float4x4
    public let dtFrame: Double
    public let timeSinceLastIngest: Double

    public init(
        previousTransform: simd_float4x4?,
        lastIngestedTransform: simd_float4x4?,
        currentTransform: simd_float4x4,
        dtFrame: Double,
        timeSinceLastIngest: Double
    ) {
        self.previousTransform = previousTransform
        self.lastIngestedTransform = lastIngestedTransform
        self.currentTransform = currentTransform
        self.dtFrame = dtFrame
        self.timeSinceLastIngest = timeSinceLastIngest
    }
}

public enum RangeCoachingZone: String, Equatable, Sendable {
    case unknown
    case tooClose
    case optimal
    case far

    public var label: String {
        switch self {
        case .unknown: "Aim at surface"
        case .tooClose: "Too Close"
        case .optimal: "Optimal"
        case .far: "Move Closer"
        }
    }
}

public struct DepthNormalSample: Sendable {
    public let centerCam: SIMD3<Float>
    public let leftCam: SIMD3<Float>?
    public let rightCam: SIMD3<Float>?
    public let upCam: SIMD3<Float>?
    public let downCam: SIMD3<Float>?

    public init(
        centerCam: SIMD3<Float>,
        leftCam: SIMD3<Float>? = nil,
        rightCam: SIMD3<Float>? = nil,
        upCam: SIMD3<Float>? = nil,
        downCam: SIMD3<Float>? = nil
    ) {
        self.centerCam = centerCam
        self.leftCam = leftCam
        self.rightCam = rightCam
        self.upCam = upCam
        self.downCam = downCam
    }
}

public struct RawSmoothComparison: Sendable {
    public let rawDepth: Float
    public let smoothedDepth: Float
    public let rawConfidence: UInt8

    public init(rawDepth: Float, smoothedDepth: Float, rawConfidence: UInt8) {
        self.rawDepth = rawDepth
        self.smoothedDepth = smoothedDepth
        self.rawConfidence = rawConfidence
    }
}

/// Real-time pure-Swift filters keeping handheld LiDAR captures crisp, low-noise, and thermally stable.
public enum CaptureFrameFilters {
    /// Evaluates range coaching sweet spot (`0.8–3.0 m` optimal for iPhone/iPad dToF LiDAR).
    public static func evaluateRangeZone(medianDepthMeters: Float?) -> RangeCoachingZone {
        guard let d = medianDepthMeters, d.isFinite, d > 0 else { return .unknown }
        if d < 0.8 { return .tooClose }
        if d <= 3.0 { return .optimal }
        return .far
    }

    /// Returns `false` when `(col, row)` falls inside the distorted outer rim border of the depth sensor.
    public static func isInsideSensorRim(
        col: Int,
        row: Int,
        size: (width: Int, height: Int),
        borderFraction: Float
    ) -> Bool {
        let clamped = max(0.0, min(0.20, borderFraction))
        guard clamped > 0 else { return true }
        let marginX = Int(Float(size.width) * clamped)
        let marginY = Int(Float(size.height) * clamped)
        return col >= marginX && col < (size.width - marginX) && row >= marginY && row < (size.height - marginY)
    }

    /// Rejects temporal edge drag and glass/mirror multipath smear where smoothed & raw depth disagree.
    public static func isRawSmoothDisagreement(
        _ sample: RawSmoothComparison,
        config: CaptureConfiguration
    ) -> Bool {
        guard config.enableRawSmoothDisagreementGate else { return false }
        guard sample.rawDepth.isFinite, sample.rawDepth > 0 else { return true }
        if sample.rawConfidence == 0 { return true }
        let maxDelta = max(config.rawSmoothMaxDeltaMeters, sample.smoothedDepth * config.rawSmoothRelativeRatio)
        return abs(sample.rawDepth - sample.smoothedDepth) > maxDelta
    }

    /// Estimates local camera-space surface normal and `cos(incidence)` against the camera ray.
    /// Returns normal oriented toward the camera (`dot(n, -ray) >= 0`).
    public static func computeLocalCosIncidence(
        _ sample: DepthNormalSample
    ) -> (normalCam: SIMD3<Float>, cosIncidence: Float)? {
        let du: SIMD3<Float>? = if let l = sample.leftCam, let r = sample.rightCam {
            r - l
        } else if let r = sample.rightCam {
            r - sample.centerCam
        } else if let l = sample.leftCam {
            sample.centerCam - l
        } else {
            nil
        }
        let dv: SIMD3<Float>? = if let u = sample.upCam, let d = sample.downCam {
            d - u
        } else if let d = sample.downCam {
            d - sample.centerCam
        } else if let u = sample.upCam {
            sample.centerCam - u
        } else {
            nil
        }
        guard let tx = du, let ty = dv else { return nil }
        let rawN = simd_cross(tx, ty)
        let len = simd_length(rawN)
        guard len > 1e-6 else { return nil }
        var n = rawN / len
        let rayLen = simd_length(sample.centerCam)
        guard rayLen > 1e-4 else { return nil }
        let toCam = -sample.centerCam / rayLen
        var cosInc = simd_dot(n, toCam)
        if cosInc < 0 {
            n = -n
            cosInc = -cosInc
        }
        return (n, min(1.0, cosInc))
    }

    /// Evaluates linear/angular speed to prevent motion smear and skips redundant stationary frames.
    public static func evaluatePoseMotion(sample: PoseMotionSample, config: CaptureConfiguration) -> PoseGateDecision {
        if config.enableVelocityGate, let prev = sample.previousTransform, sample.dtFrame > 0.002 {
            let trans = translationDistance(from: prev, to: sample.currentTransform)
            let rotDeg = rotationAngleDegrees(from: prev, to: sample.currentTransform)
            let linearSpeed = trans / Float(sample.dtFrame)
            let angularSpeed = rotDeg / Float(sample.dtFrame)
            if linearSpeed > config.maxLinearSpeedMetersPerSec || angularSpeed > config.maxAngularSpeedDegPerSec {
                return .skipVelocityTooFast(linearSpeed: linearSpeed, angularSpeedDeg: angularSpeed)
            }
        }

        if config.enablePoseDeltaGate, let lastIngest = sample.lastIngestedTransform {
            let trans = translationDistance(from: lastIngest, to: sample.currentTransform)
            let rotDeg = rotationAngleDegrees(from: lastIngest, to: sample.currentTransform)
            if trans < config.minPoseTranslationMeters,
               rotDeg < config.minPoseRotationDegrees,
               sample.timeSinceLastIngest < config.steadyHeartbeatSeconds {
                return .skipPoseUnchanged
            }
        }

        return .ingest
    }

    /// Rejects depth-discontinuity "flying pixels" along foreground pipe, conduit, and doorway silhouettes.
    public static func isFlyingPixel(
        centerDepth: Float,
        neighbors: [Float],
        config: CaptureConfiguration
    ) -> Bool {
        guard config.enableFlyingPixelFilter else { return false }
        let threshold = max(config.flyingPixelMaxGradientMeters, centerDepth * config.flyingPixelRelativeRatio)
        for neighbor in neighbors where neighbor.isFinite && neighbor > 0 {
            if abs(centerDepth - neighbor) > threshold {
                return true
            }
        }
        return false
    }

    /// Zero-allocation SIMD4 overload for tight per-pixel CPU fallback loops.
    public static func isFlyingPixel(
        centerDepth: Float,
        neighbors4: SIMD4<Float>,
        config: CaptureConfiguration
    ) -> Bool {
        guard config.enableFlyingPixelFilter else { return false }
        let threshold = max(config.flyingPixelMaxGradientMeters, centerDepth * config.flyingPixelRelativeRatio)
        for lane in 0 ..< 4 {
            let n = neighbors4[lane]
            if n.isFinite, n > 0, abs(centerDepth - n) > threshold {
                return true
            }
        }
        return false
    }

    public static func isLowLight(ambientIntensityLumens: Double, config: CaptureConfiguration) -> Bool {
        ambientIntensityLumens < config.lowLightThresholdLumens
    }

    public static func thermalAdjustedStride(baseStride: Int, thermalState: ProcessInfo.ThermalState) -> Int {
        switch thermalState {
        case .nominal, .fair:
            max(1, baseStride)
        case .serious:
            max(baseStride, 3)
        case .critical:
            max(baseStride, 4)
        @unknown default:
            max(1, baseStride)
        }
    }

    public static func thermalLabel(_ thermalState: ProcessInfo.ThermalState) -> String {
        switch thermalState {
        case .nominal: "Nominal"
        case .fair: "Fair"
        case .serious: "Serious"
        case .critical: "Critical"
        @unknown default: "Unknown"
        }
    }

    public static func translationDistance(from a: simd_float4x4, to b: simd_float4x4) -> Float {
        let pa = SIMD3<Float>(a.columns.3.x, a.columns.3.y, a.columns.3.z)
        let pb = SIMD3<Float>(b.columns.3.x, b.columns.3.y, b.columns.3.z)
        return simd_distance(pa, pb)
    }

    public static func rotationAngleDegrees(from a: simd_float4x4, to b: simd_float4x4) -> Float {
        let ra = simd_float3x3(
            SIMD3<Float>(a.columns.0.x, a.columns.0.y, a.columns.0.z),
            SIMD3<Float>(a.columns.1.x, a.columns.1.y, a.columns.1.z),
            SIMD3<Float>(a.columns.2.x, a.columns.2.y, a.columns.2.z)
        )
        let rb = simd_float3x3(
            SIMD3<Float>(b.columns.0.x, b.columns.0.y, b.columns.0.z),
            SIMD3<Float>(b.columns.1.x, b.columns.1.y, b.columns.1.z),
            SIMD3<Float>(b.columns.2.x, b.columns.2.y, b.columns.2.z)
        )
        let rel = ra.transpose * rb
        let trace = rel[0][0] + rel[1][1] + rel[2][2]
        let cosAngle = max(-1.0, min(1.0, (trace - 1.0) * 0.5))
        return acos(cosAngle) * 180.0 / .pi
    }
}
