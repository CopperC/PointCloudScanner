import CoreGraphics
import Foundation
import simd

/// Interactive right-handed Y-up perspective orbit camera with raycasting and screen projection.
public struct OrbitCameraController: Sendable {
    public var target: SIMD3<Float>
    public var yaw: Float
    public var pitch: Float
    public var distance: Float
    public var fovRadians: Float
    public var nearPlane: Float
    public var farPlane: Float

    public init(
        target: SIMD3<Float> = SIMD3<Float>(0, 1.0, 0),
        yaw: Float = 0.68,
        pitch: Float = 0.42,
        distance: Float = 6.2,
        fovRadians: Float = 55.0 * .pi / 180.0,
        nearPlane: Float = 0.05,
        farPlane: Float = 120.0
    ) {
        self.target = target
        self.yaw = yaw
        self.pitch = pitch
        self.distance = distance
        self.fovRadians = fovRadians
        self.nearPlane = nearPlane
        self.farPlane = farPlane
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

    public mutating func fit(bounds: BoundingBox3D) {
        let size = bounds.size
        let radius = max(simd_length(size) * 0.5, 0.5)
        target = bounds.center
        distance = max(1.2, radius / sin(fovRadians * 0.45) * 1.15)
        yaw = 0.62
        pitch = 0.44
    }

    public mutating func orbit(deltaX: Float, deltaY: Float) {
        yaw -= deltaX * 0.008
        pitch = max(-1.48, min(1.48, pitch + deltaY * 0.008))
    }

    public mutating func pan(deltaX: Float, deltaY: Float, viewportHeight: Float) {
        let forward = simd_normalize(target - eyePosition)
        let worldUp = SIMD3<Float>(0, 1, 0)
        let right = simd_normalize(simd_cross(forward, worldUp))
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
        Self.lookAt(eye: eyePosition, center: target, up: SIMD3<Float>(0, 1, 0))
    }

    public func projectionMatrix(aspect: Float) -> simd_float4x4 {
        Self.perspectiveRightHanded(
            fovYRadians: fovRadians,
            aspect: max(aspect, 0.01),
            nearZ: nearPlane,
            farZ: farPlane
        )
    }

    public func viewProjectionMatrix(aspect: Float) -> simd_float4x4 {
        projectionMatrix(aspect: aspect) * viewMatrix
    }

    /// Generates a world-space ray from a 2D point in UIKit view coordinates (top-left origin).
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
}
