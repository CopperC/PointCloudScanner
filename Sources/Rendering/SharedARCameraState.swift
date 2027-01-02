import Foundation
import Metal
import simd

/// Lock-protected bridge publishing 60 Hz ARKit camera matrices and zero-copy Metal camera textures
/// directly to `PointCloudRenderer.draw(in:)` without waking SwiftUI or `@MainActor`.
public final class SharedARCameraState: @unchecked Sendable {
    public struct Snapshot: @unchecked Sendable {
        public let viewProjectionMatrix: simd_float4x4?
        public let cameraTexture: MTLTexture?
        public let displayTransform: simd_float3x3

        public init(
            viewProjectionMatrix: simd_float4x4? = nil,
            cameraTexture: MTLTexture? = nil,
            displayTransform: simd_float3x3 = matrix_identity_float3x3
        ) {
            self.viewProjectionMatrix = viewProjectionMatrix
            self.cameraTexture = cameraTexture
            self.displayTransform = displayTransform
        }
    }

    private let lock = NSLock()
    private var state = Snapshot()

    public init() {}

    public func update(
        viewProjectionMatrix: simd_float4x4?,
        cameraTexture: MTLTexture?,
        displayTransform: simd_float3x3
    ) {
        lock.lock()
        state = Snapshot(
            viewProjectionMatrix: viewProjectionMatrix,
            cameraTexture: cameraTexture,
            displayTransform: displayTransform
        )
        lock.unlock()
    }

    public func snapshot() -> Snapshot {
        lock.lock()
        defer { lock.unlock() }
        return state
    }

    public func clear() {
        lock.lock()
        state = Snapshot()
        lock.unlock()
    }
}
