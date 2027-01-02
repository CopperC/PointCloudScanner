import CoreGraphics
import Foundation
import simd

/// Standard CAD camera orientations accessible via the ViewCube and Magic Keyboard shortcuts.
public enum CameraViewPreset: String, CaseIterable, Identifiable, Sendable {
    case homeIso
    case top
    case bottom
    case front
    case back
    case left
    case right

    public var id: String { rawValue }

    public var shortLabel: String {
        switch self {
        case .homeIso: "ISO"
        case .top: "TOP"
        case .bottom: "BOT"
        case .front: "FRT"
        case .back: "BCK"
        case .left: "LFT"
        case .right: "RGT"
        }
    }

    public var displayName: String {
        switch self {
        case .homeIso: "Home Isometric"
        case .top: "Top (Plan)"
        case .bottom: "Bottom (RCP)"
        case .front: "Front"
        case .back: "Back"
        case .left: "Left"
        case .right: "Right"
        }
    }

    public var isOrthogonalFace: Bool {
        self != .homeIso
    }

    public static var cubeFaces: [CameraViewPreset] {
        [.top, .bottom, .front, .back, .left, .right]
    }
}

/// Lightweight orientation snapshot pushed from the Metal camera to the SwiftUI ViewCube & compass ring.
public struct CameraOrientationState: Equatable, Sendable {
    public var yaw: Float
    public var pitch: Float
    public var isOrthographic: Bool

    public init(yaw: Float = 0.68, pitch: Float = 0.42, isOrthographic: Bool = false) {
        self.yaw = yaw
        self.pitch = pitch
        self.isOrthographic = isOrthographic
    }
}

/// One-shot imperative command sent from SwiftUI HUD/ViewCube/keyboard to `OrbitCameraController`.
public struct CameraCommand: Equatable, Sendable {
    public enum Kind: Equatable, Sendable {
        case fitHome
        case preset(CameraViewPreset, autoOrtho: Bool)
        case orbitDelta(dx: Float, dy: Float)
        case setOrthographic(Bool)
        case focusBounds(BoundingBox3D)
    }

    public let id: UUID
    public let kind: Kind

    public init(id: UUID = UUID(), kind: Kind) {
        self.id = id
        self.kind = kind
    }
}

/// Interactive right-handed Y-up perspective/orthographic orbit camera with raycasting and screen projection.
public struct OrbitCameraController: Sendable {
    public var target: SIMD3<Float>
    public var yaw: Float
    public var pitch: Float
    public var distance: Float
    public var fovRadians: Float
    public var nearPlane: Float
    public var farPlane: Float
    public var isOrthographic: Bool

    public init(
        target: SIMD3<Float> = SIMD3<Float>(0, 1.0, 0),
        yaw: Float = 0.68,
        pitch: Float = 0.42,
        distance: Float = 6.2,
        fovRadians: Float = 55.0 * .pi / 180.0,
        nearPlane: Float = 0.05,
        farPlane: Float = 120.0,
        isOrthographic: Bool = false
    ) {
        self.target = target
        self.yaw = yaw
        self.pitch = pitch
        self.distance = distance
        self.fovRadians = fovRadians
        self.nearPlane = nearPlane
        self.farPlane = farPlane
        self.isOrthographic = isOrthographic
    }

    public var orientationState: CameraOrientationState {
        CameraOrientationState(yaw: yaw, pitch: pitch, isOrthographic: isOrthographic)
    }

    public var eyePosition: SIMD3<Float> {
        let cosPitch = cos(pitch)
        let offset = SIMD3<Float>(
            distance * cosPitch * sin(yaw),
            distance * sin(pitch),
            distance * cosPitch * cos(yaw)
        )
        return target + offset
    }

    /// Returns a gimbal-safe world up vector near vertical plan (`TOP`) and ceiling (`BOTTOM`) views.
    private var safeUpVector: SIMD3<Float> {
        if abs(pitch) > 1.54 {
            let sign: Float = pitch > 0 ? 1.0 : -1.0
            return SIMD3<Float>(-sin(yaw) * sign, 0, -cos(yaw) * sign)
        }
        return SIMD3<Float>(0, 1, 0)
    }

    public mutating func fit(bounds: BoundingBox3D) {
        let size = bounds.size
        let radius = max(simd_length(size) * 0.5, 0.5)
        target = bounds.center
        distance = max(1.2, radius / sin(fovRadians * 0.45) * 1.15)
        yaw = 0.62
        pitch = 0.44
    }

    public mutating func focus(on bounds: BoundingBox3D) {
        let size = bounds.size
        let radius = max(simd_length(size) * 0.5, 0.35)
        target = bounds.center
        distance = max(0.9, radius / sin(fovRadians * 0.45) * 1.25)
    }

    public mutating func setStandardView(
        _ preset: CameraViewPreset,
        bounds: BoundingBox3D? = nil,
        autoOrtho: Bool = true
    ) {
        switch preset {
        case .homeIso:
            if let bounds {
                fit(bounds: bounds)
            } else {
                yaw = 0.62
                pitch = 0.44
            }
            isOrthographic = false
        case .top:
            yaw = 0.0
            pitch = 1.565
        case .bottom:
            yaw = 0.0
            pitch = -1.565
        case .front:
            yaw = 0.0
            pitch = 0.0
        case .back:
            yaw = .pi
            pitch = 0.0
        case .right:
            yaw = .pi * 0.5
            pitch = 0.0
        case .left:
            yaw = -.pi * 0.5
            pitch = 0.0
        }
        if autoOrtho, preset.isOrthogonalFace {
            isOrthographic = true
        }
    }

    public mutating func orbit(deltaX: Float, deltaY: Float) {
        yaw -= deltaX * 0.008
        pitch = max(-1.565, min(1.565, pitch + deltaY * 0.008))
    }

    public mutating func pan(deltaX: Float, deltaY: Float, viewportHeight: Float) {
        let forward = simd_normalize(target - eyePosition)
        let refUp = safeUpVector
        let right = simd_normalize(simd_cross(forward, refUp))
        let up = simd_normalize(simd_cross(right, forward))
        let scale = (2.0 * distance * tan(fovRadians * 0.5)) / max(viewportHeight, 1.0)
        target -= right * (deltaX * scale)
        target += up * (deltaY * scale)
    }

    public mutating func zoom(scale: Float) {
        guard scale > 0.01 else { return }
        distance = max(0.35, min(50.0, distance / scale))
    }

    public var viewMatrix: simd_float4x4 {
        Self.lookAt(eye: eyePosition, center: target, up: safeUpVector)
    }

    public func projectionMatrix(aspect: Float) -> simd_float4x4 {
        let safeAspect = max(aspect, 0.01)
        if isOrthographic {
            let halfH = max(0.15, distance * tan(fovRadians * 0.5))
            let halfW = halfH * safeAspect
            let span = max(farPlane, distance * 4.0)
            return Self.orthographicRightHanded(
                halfWidth: halfW,
                halfHeight: halfH,
                nearZ: -span,
                farZ: span
            )
        }
        return Self.perspectiveRightHanded(
            fovYRadians: fovRadians,
            aspect: safeAspect,
            nearZ: nearPlane,
            farZ: farPlane
        )
    }

    public func viewProjectionMatrix(aspect: Float) -> simd_float4x4 {
        projectionMatrix(aspect: aspect) * viewMatrix
    }

    /// Generates a world-space ray from a 2D point in UIKit view coordinates (top-left origin).
    /// Produces perspective rays when `isOrthographic == false` and parallel rays when `isOrthographic == true`.
    public func ray(fromScreenPoint point: CGPoint, viewportSize: CGSize) -> (origin: SIMD3<Float>, direction: SIMD3<Float>) {
        let width = max(Float(viewportSize.width), 1.0)
        let height = max(Float(viewportSize.height), 1.0)
        let ndcX = (2.0 * Float(point.x) / width) - 1.0
        let ndcY = 1.0 - (2.0 * Float(point.y) / height)

        let vp = viewProjectionMatrix(aspect: width / height)
        let invVP = simd_inverse(vp)

        let nearClip = invVP * SIMD4<Float>(ndcX, ndcY, 0.0, 1.0)
        let farClip = invVP * SIMD4<Float>(ndcX, ndcY, 1.0, 1.0)

        let nearWorld = SIMD3<Float>(nearClip.x, nearClip.y, nearClip.z) / nearClip.w
        let farWorld = SIMD3<Float>(farClip.x, farClip.y, farClip.z) / farClip.w

        return (origin: nearWorld, direction: simd_normalize(farWorld - nearWorld))
    }

    /// Projects a 3D world point to 2D UIKit view coordinates (top-left origin), or nil if behind camera.
    public func project(worldPoint: SIMD3<Float>, viewportSize: CGSize) -> CGPoint? {
        let width = max(Float(viewportSize.width), 1.0)
        let height = max(Float(viewportSize.height), 1.0)
        let vp = viewProjectionMatrix(aspect: width / height)
        let clip = vp * SIMD4<Float>(worldPoint.x, worldPoint.y, worldPoint.z, 1.0)
        guard clip.w > 0.001 else { return nil }
        let ndcX = clip.x / clip.w
        let ndcY = clip.y / clip.w
        let ndcZ = clip.z / clip.w
        guard ndcZ >= 0.0, ndcZ <= 1.0 else { return nil }
        let x = CGFloat((ndcX + 1.0) * 0.5 * width)
        let y = CGFloat((1.0 - ndcY) * 0.5 * height)
        return CGPoint(x: x, y: y)
    }

    public static func lookAt(eye: SIMD3<Float>, center: SIMD3<Float>, up: SIMD3<Float>) -> simd_float4x4 {
        let z = simd_normalize(eye - center)
        let x = simd_normalize(simd_cross(up, z))
        let y = simd_cross(z, x)
        return simd_float4x4(
            SIMD4<Float>(x.x, y.x, z.x, 0),
            SIMD4<Float>(x.y, y.y, z.y, 0),
            SIMD4<Float>(x.z, y.z, z.z, 0),
            SIMD4<Float>(-simd_dot(x, eye), -simd_dot(y, eye), -simd_dot(z, eye), 1)
        )
    }

    public static func perspectiveRightHanded(
        fovYRadians: Float,
        aspect: Float,
        nearZ: Float,
        farZ: Float
    ) -> simd_float4x4 {
        let ys = 1.0 / tan(fovYRadians * 0.5)
        let xs = ys / aspect
        let zs = farZ / (nearZ - farZ)
        return simd_float4x4(
            SIMD4<Float>(xs, 0, 0, 0),
            SIMD4<Float>(0, ys, 0, 0),
            SIMD4<Float>(0, 0, zs, -1),
            SIMD4<Float>(0, 0, zs * nearZ, 0)
        )
    }

    /// Right-handed orthographic projection mapping eye-space `z ∈ [-farZ, -nearZ]` to Metal NDC `[0, 1]`.
    public static func orthographicRightHanded(
        halfWidth: Float,
        halfHeight: Float,
        nearZ: Float,
        farZ: Float
    ) -> simd_float4x4 {
        let xs = 1.0 / max(halfWidth, 1e-4)
        let ys = 1.0 / max(halfHeight, 1e-4)
        let zs = 1.0 / (nearZ - farZ)
        return simd_float4x4(
            SIMD4<Float>(xs, 0, 0, 0),
            SIMD4<Float>(0, ys, 0, 0),
            SIMD4<Float>(0, 0, zs, 0),
            SIMD4<Float>(0, 0, nearZ * zs, 1)
        )
    }
}
