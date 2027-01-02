import CoreGraphics
import Foundation
import simd

/// The 6 axis-aligned faces of an interactive 3D crop box.
public enum CropBoxFaceHandle: String, CaseIterable, Hashable, Sendable {
    case minX
    case maxX
    case minY
    case maxY
    case minZ
    case maxZ

    public var axisDirection: SIMD3<Float> {
        switch self {
        case .minX, .maxX: SIMD3<Float>(1, 0, 0)
        case .minY, .maxY: SIMD3<Float>(0, 1, 0)
        case .minZ, .maxZ: SIMD3<Float>(0, 0, 1)
        }
    }

    public var outwardNormal: SIMD3<Float> {
        switch self {
        case .minX: SIMD3<Float>(-1, 0, 0)
        case .maxX: SIMD3<Float>(1, 0, 0)
        case .minY: SIMD3<Float>(0, -1, 0)
        case .maxY: SIMD3<Float>(0, 1, 0)
        case .minZ: SIMD3<Float>(0, 0, -1)
        case .maxZ: SIMD3<Float>(0, 0, 1)
        }
    }

    public var displayLabel: String {
        switch self {
        case .minX: "-X"
        case .maxX: "+X"
        case .minY: "-Y"
        case .maxY: "+Y"
        case .minZ: "-Z"
        case .maxZ: "+Z"
        }
    }

    /// World-axis-coded color (`X` = Vermilion, `Y` = Emerald, `Z` = Cyan).
    public var baseColorRGBA: (UInt8, UInt8, UInt8, UInt8) {
        switch self {
        case .minX, .maxX: (255, 92, 68, 255)
        case .minY, .maxY: (56, 224, 128, 255)
        case .minZ, .maxZ: (56, 214, 255, 255)
        }
    }

    public func faceCenter(in box: BoundingBox3D) -> SIMD3<Float> {
        let c = box.center
        switch self {
        case .minX: return SIMD3<Float>(box.minX, c.y, c.z)
        case .maxX: return SIMD3<Float>(box.maxX, c.y, c.z)
        case .minY: return SIMD3<Float>(c.x, box.minY, c.z)
        case .maxY: return SIMD3<Float>(c.x, box.maxY, c.z)
        case .minZ: return SIMD3<Float>(c.x, c.y, box.minZ)
        case .maxZ: return SIMD3<Float>(c.x, c.y, box.maxZ)
        }
    }

    public func handleWorldPosition(in box: BoundingBox3D) -> SIMD3<Float> {
        let stem = CropBoxGripMath.stemLength(for: box)
        return faceCenter(in: box) + outwardNormal * stem
    }

    public func faceQuadCorners(in box: BoundingBox3D) -> [SIMD3<Float>] {
        switch self {
        case .minX:
            [
                SIMD3<Float>(box.minX, box.minY, box.minZ),
                SIMD3<Float>(box.minX, box.minY, box.maxZ),
                SIMD3<Float>(box.minX, box.maxY, box.maxZ),
                SIMD3<Float>(box.minX, box.maxY, box.minZ),
            ]
        case .maxX:
            [
                SIMD3<Float>(box.maxX, box.minY, box.minZ),
                SIMD3<Float>(box.maxX, box.maxY, box.minZ),
                SIMD3<Float>(box.maxX, box.maxY, box.maxZ),
                SIMD3<Float>(box.maxX, box.minY, box.maxZ),
            ]
        case .minY:
            [
                SIMD3<Float>(box.minX, box.minY, box.minZ),
                SIMD3<Float>(box.maxX, box.minY, box.minZ),
                SIMD3<Float>(box.maxX, box.minY, box.maxZ),
                SIMD3<Float>(box.minX, box.minY, box.maxZ),
            ]
        case .maxY:
            [
                SIMD3<Float>(box.minX, box.maxY, box.minZ),
                SIMD3<Float>(box.minX, box.maxY, box.maxZ),
                SIMD3<Float>(box.maxX, box.maxY, box.maxZ),
                SIMD3<Float>(box.maxX, box.maxY, box.minZ),
            ]
        case .minZ:
            [
                SIMD3<Float>(box.minX, box.minY, box.minZ),
                SIMD3<Float>(box.minX, box.maxY, box.minZ),
                SIMD3<Float>(box.maxX, box.maxY, box.minZ),
                SIMD3<Float>(box.maxX, box.minY, box.minZ),
            ]
        case .maxZ:
            [
                SIMD3<Float>(box.minX, box.minY, box.maxZ),
                SIMD3<Float>(box.maxX, box.minY, box.maxZ),
                SIMD3<Float>(box.maxX, box.maxY, box.maxZ),
                SIMD3<Float>(box.minX, box.maxY, box.maxZ),
            ]
        }
    }

    public func axisCoordinate(in box: BoundingBox3D) -> Float {
        switch self {
        case .minX: box.minX
        case .maxX: box.maxX
        case .minY: box.minY
        case .maxY: box.maxY
        case .minZ: box.minZ
        case .maxZ: box.maxZ
        }
    }
}

/// Live 3D point readout produced when hovering an Apple Pencil or trackpad pointer over the point cloud.
public struct Hovered3DPoint: Equatable, Sendable {
    public var screenPoint: CGPoint
    public var worldPosition: SIMD3<Float>
    public var elevationAFFMeters: Float

    public init(screenPoint: CGPoint, worldPosition: SIMD3<Float>, elevationAFFMeters: Float) {
        self.screenPoint = screenPoint
        self.worldPosition = worldPosition
        self.elevationAFFMeters = elevationAFFMeters
    }
}

/// Pure geometric math for hit-testing and dragging the 6 interactive 3D crop box handles.
public enum CropBoxGripMath {
    public static func stemLength(for box: BoundingBox3D) -> Float {
        let diag = simd_length(box.size)
        return max(0.06, min(0.22, diag * 0.05))
    }

    public static func gripRadius(for box: BoundingBox3D, isHighlighted: Bool) -> Float {
        let diag = simd_length(box.size)
        let base = max(0.045, min(0.14, diag * 0.028))
        return isHighlighted ? base * 1.35 : base
    }

    public static func hitTestHandle(
        screenPoint: CGPoint,
        viewportSize: CGSize,
        camera: OrbitCameraController,
        box: BoundingBox3D,
        hitRadiusPt: CGFloat = 28
    ) -> CropBoxFaceHandle? {
        var bestHandle: CropBoxFaceHandle?
        var bestScreenDist = hitRadiusPt
        var bestDepth = Float.greatestFiniteMagnitude
        let eye = camera.eyePosition

        for handle in CropBoxFaceHandle.allCases {
            let worldPos = handle.handleWorldPosition(in: box)
            guard let projected = camera.project(worldPoint: worldPos, viewportSize: viewportSize) else {
                continue
            }
            let dx = projected.x - screenPoint.x
            let dy = projected.y - screenPoint.y
            let screenDist = hypot(dx, dy)
            guard screenDist <= hitRadiusPt else { continue }
            let depth = simd_distance(eye, worldPos)

            let isCloser = screenDist + 4.0 < bestScreenDist
            let isTieCloserDepth = abs(screenDist - bestScreenDist) <= 4.0 && depth < bestDepth
            if bestHandle == nil || isCloser || isTieCloserDepth {
                bestHandle = handle
                bestScreenDist = screenDist
                bestDepth = depth
            }
        }
        return bestHandle
    }

    /// Computes the signed parameter `t` along `L(t) = axisOrigin + t * axisDirection`
    /// closest to the camera ray `R(s) = rayOrigin + s * rayDirection`.
    public static func projectRayOntoAxis(
        rayOrigin: SIMD3<Float>,
        rayDirection: SIMD3<Float>,
        axisOrigin: SIMD3<Float>,
        axisDirection: SIMD3<Float>
    ) -> Float? {
        let dA = simd_normalize(axisDirection)
        let dR = simd_normalize(rayDirection)
        let b = simd_dot(dA, dR)
        let denom = 1.0 - b * b
        guard denom > 1e-4 else { return nil }
        let w0 = axisOrigin - rayOrigin
        let d = simd_dot(dA, w0)
        let e = simd_dot(dR, w0)
        return (b * e - d) / denom
    }

    public static func updatedBox(
        _ box: BoundingBox3D,
        moving handle: CropBoxFaceHandle,
        toAxisCoordinate newCoord: Float,
        clampBounds: BoundingBox3D,
        minSpan: Float = 0.15
    ) -> BoundingBox3D {
        var minPt = SIMD3<Float>(box.minX, box.minY, box.minZ)
        var maxPt = SIMD3<Float>(box.maxX, box.maxY, box.maxZ)
        let pad: Float = 0.1
        let hasValidBounds = clampBounds.maxX > clampBounds.minX ||
            clampBounds.maxY > clampBounds.minY ||
            clampBounds.maxZ > clampBounds.minZ

        switch handle {
        case .minX:
            let lo = hasValidBounds ? clampBounds.minX - pad : -1000
            minPt.x = min(max(newCoord, lo), maxPt.x - minSpan)
        case .maxX:
            let hi = hasValidBounds ? clampBounds.maxX + pad : 1000
            maxPt.x = max(min(newCoord, hi), minPt.x + minSpan)
        case .minY:
            let lo = hasValidBounds ? clampBounds.minY - pad : -1000
            minPt.y = min(max(newCoord, lo), maxPt.y - minSpan)
        case .maxY:
            let hi = hasValidBounds ? clampBounds.maxY + pad : 1000
            maxPt.y = max(min(newCoord, hi), minPt.y + minSpan)
        case .minZ:
            let lo = hasValidBounds ? clampBounds.minZ - pad : -1000
            minPt.z = min(max(newCoord, lo), maxPt.z - minSpan)
        case .maxZ:
            let hi = hasValidBounds ? clampBounds.maxZ + pad : 1000
            maxPt.z = max(min(newCoord, hi), minPt.z + minSpan)
        }
        return BoundingBox3D(min: minPt, max: maxPt)
    }
}
