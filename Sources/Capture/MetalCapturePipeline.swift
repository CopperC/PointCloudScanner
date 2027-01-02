import ARKit
import CoreVideo
import Foundation
import Metal
import simd

/// Compacted GPU-filtered world-space LiDAR sample emitted by `unprojectLiDARDepth`.
/// Layout matches `struct MetalWorldSample` in `Shaders.metal` exactly (48 bytes).
public struct MetalWorldSample: Sendable {
    public var x: Float
    public var y: Float
    public var z: Float
    public var depth: Float
    public var nx: Float
    public var ny: Float
    public var nz: Float
    public var cosIncidence: Float
    public var r: UInt8
    public var g: UInt8
    public var b: UInt8
    public var confidence: UInt8
    public var hasNormal: UInt32
    private var pad0: UInt32 = 0
    private var pad1: UInt32 = 0
    private var pad2: UInt32 = 0

    public var position: SIMD3<Float> { SIMD3(x, y, z) }
    public var normal: SIMD3<Float>? { hasNormal != 0 ? SIMD3(nx, ny, nz) : nil }
}

/// Atomic rejection counters returned from GPU depth unprojection.
public struct FrameRejectCounters: Equatable, Sendable {
    public var flyingRejected: Int = 0
    public var grazingRejected: Int = 0
    public var temporalRejected: Int = 0
    public var rimMasked: Int = 0
}

private struct MetalUnprojectStatsRaw {
    var outCount: UInt32
    var flyingRejected: UInt32
    var grazingRejected: UInt32
    var temporalRejected: UInt32
    var rimMasked: UInt32
}

private struct MetalUnprojectUniforms {
    var localToWorld: simd_float4x4
    var localToWorldRot: simd_float3x3
    var depthSize: SIMD2<UInt32>
    var ySize: SIMD2<UInt32>
    var fx: Float
    var fy: Float
    var cx: Float
    var cy: Float
    var scaleX: Float
    var scaleY: Float
    var minDepth: Float
    var maxDepth: Float
    var minCosIncidence: Float
    var rimBorderFraction: Float
    var flyingMaxGradient: Float
    var flyingRelativeRatio: Float
    var rawSmoothMaxDelta: Float
    var rawSmoothRelativeRatio: Float
    var stride: UInt32
    var minConfidence: UInt32
    var enableRimMask: UInt32
    var enableRawSmoothGate: UInt32
    var enableFlyingPixelFilter: UInt32
    var enableGrazingGate: UInt32
    var enableHuberNormals: UInt32
    var hasConfidenceMap: UInt32
    var hasRawDepthMap: UInt32
    var hasRawConfidenceMap: UInt32
    var maxOutSamples: UInt32
}

public struct FrameProcessInput: Sendable {
    public let shouldUnproject: Bool
    public let config: CaptureConfiguration
    public let effectiveStride: Int
    public let viewProjectionMatrix: simd_float4x4
    public let displayTransform: simd_float3x3

    public init(
        shouldUnproject: Bool,
        config: CaptureConfiguration,
        effectiveStride: Int,
        viewProjectionMatrix: simd_float4x4,
        displayTransform: simd_float3x3
    ) {
        self.shouldUnproject = shouldUnproject
        self.config = config
        self.effectiveStride = effectiveStride
        self.viewProjectionMatrix = viewProjectionMatrix
        self.displayTransform = displayTransform
    }
}

/// Zero-copy `CVMetalTextureCache` camera renderer + GPU LiDAR depth unprojection pipeline.
/// Runs inside `session(_:didUpdate frame:)` and releases `ARFrame` immediately before returning,
/// completely eliminating camera buffer-pool starvation and shifting filtering/normals off CPU.
private final class GPUCompletionBox: @unchecked Sendable {
    let textures: [CVMetalTexture]
    let samplesBuffer: MTLBuffer?
    let statsBuffer: MTLBuffer?

    init(textures: [CVMetalTexture], samplesBuffer: MTLBuffer? = nil, statsBuffer: MTLBuffer? = nil) {
        self.textures = textures
        self.samplesBuffer = samplesBuffer
        self.statsBuffer = statsBuffer
    }
}

public final class MetalCapturePipeline: @unchecked Sendable {
    private static let maxCompactedSamples = 65536

    private let device: MTLDevice
    private let commandQueue: MTLCommandQueue
    private let textureCache: CVMetalTextureCache
    private let ycbcrPipeline: MTLComputePipelineState
    private let unprojectPipeline: MTLComputePipelineState
    private let sharedCameraState: SharedARCameraState

    private var cameraRGBATexture: MTLTexture?
    private var sampleBuffers: [MTLBuffer] = []
    private var statsBuffers: [MTLBuffer] = []
    private var bufferCursor = 0
    private let pipelineLock = NSLock()

    public init?(sharedCameraState: SharedARCameraState) {
        guard let device = MTLCreateSystemDefaultDevice(),
              let commandQueue = device.makeCommandQueue(),
              let library = device.makeDefaultLibrary(),
              let ycbcrFn = library.makeFunction(name: "convertYCbCrToRGBA"),
              let unprojectFn = library.makeFunction(name: "unprojectLiDARDepth"),
              let ycbcrPipeline = try? device.makeComputePipelineState(function: ycbcrFn),
              let unprojectPipeline = try? device.makeComputePipelineState(function: unprojectFn) else {
            return nil
        }

        var cache: CVMetalTextureCache?
        guard CVMetalTextureCacheCreate(nil, nil, device, nil, &cache) == kCVReturnSuccess,
              let createdCache = cache else {
            return nil
        }

        self.device = device
        self.commandQueue = commandQueue
        textureCache = createdCache
        self.ycbcrPipeline = ycbcrPipeline
        self.unprojectPipeline = unprojectPipeline
        self.sharedCameraState = sharedCameraState

        let sampleBytes = Self.maxCompactedSamples * MemoryLayout<MetalWorldSample>.stride
        for _ in 0 ..< 2 {
            guard let sb = device.makeBuffer(length: sampleBytes, options: .storageModeShared),
                  let st = device.makeBuffer(length: MemoryLayout<MetalUnprojectStatsRaw>.stride, options: .storageModeShared) else {
                return nil
            }
            sampleBuffers.append(sb)
            statsBuffers.append(st)
        }
    }

    /// Encodes zero-copy camera conversion and (optionally) GPU LiDAR depth unprojection.
    /// Returns `true` if GPU depth unprojection was dispatched, `false` if unavailable/skipped.
    @discardableResult
    public func processCameraAndDepth(
        frame: ARFrame,
        input: FrameProcessInput,
        onSamplesReady: (@Sendable ([MetalWorldSample], FrameRejectCounters, Float?) -> Void)?
    ) -> Bool {
        pipelineLock.lock()
        defer { pipelineLock.unlock() }

        guard let commandBuffer = commandQueue.makeCommandBuffer() else { return false }
        let colorBuffer = frame.capturedImage

        guard let yCVTex = makeTexture(from: colorBuffer, pixelFormat: .r8Unorm, planeIndex: 0),
              let cbcrCVTex = makeTexture(from: colorBuffer, pixelFormat: .rg8Unorm, planeIndex: 1),
              let yTex = CVMetalTextureGetTexture(yCVTex),
              let cbcrTex = CVMetalTextureGetTexture(cbcrCVTex) else {
            return false
        }

        let targetCamW = min(1280, yTex.width)
        let targetCamH = max(1, Int((Float(yTex.height) * Float(targetCamW) / Float(max(1, yTex.width))).rounded()))
        if cameraRGBATexture == nil || cameraRGBATexture?.width != targetCamW || cameraRGBATexture?.height != targetCamH {
            let desc = MTLTextureDescriptor.texture2DDescriptor(
                pixelFormat: .rgba8Unorm,
                width: targetCamW,
                height: targetCamH,
                mipmapped: false
            )
            desc.usage = [.shaderWrite, .shaderRead]
            desc.storageMode = .private
            cameraRGBATexture = device.makeTexture(descriptor: desc)
        }

        var retainedCVTextures: [CVMetalTexture] = [yCVTex, cbcrCVTex]

        if let outRGBA = cameraRGBATexture, let enc = commandBuffer.makeComputeCommandEncoder() {
            enc.setComputePipelineState(ycbcrPipeline)
            enc.setTexture(yTex, index: 0)
            enc.setTexture(cbcrTex, index: 1)
            enc.setTexture(outRGBA, index: 2)
            let tg = MTLSize(width: 16, height: 16, depth: 1)
            let grid = MTLSize(
                width: (outRGBA.width + 15) / 16,
                height: (outRGBA.height + 15) / 16,
                depth: 1
            )
            enc.dispatchThreadgroups(grid, threadsPerThreadgroup: tg)
            enc.endEncoding()
            sharedCameraState.update(
                viewProjectionMatrix: input.viewProjectionMatrix,
                cameraTexture: outRGBA,
                displayTransform: input.displayTransform
            )
        }

        var dispatchedUnproject = false
        var slotIdx = 0
        var centerMedianDepth: Float?

        if input.shouldUnproject,
           let onSamplesReady,
           let sceneDepth = (input.config.useSmoothedDepth ? frame.smoothedSceneDepth : frame.sceneDepth) ?? frame.sceneDepth {
            let depthMap = sceneDepth.depthMap
            if let depthCVTex = makeTexture(from: depthMap, pixelFormat: .r32Float, planeIndex: 0),
               let depthTex = CVMetalTextureGetTexture(depthCVTex) {
                retainedCVTextures.append(depthCVTex)
                let confCVTex = sceneDepth.confidenceMap.flatMap { makeTexture(from: $0, pixelFormat: .r8Uint, planeIndex: 0) }
                if let confCVTex { retainedCVTextures.append(confCVTex) }
                let rawScene = input.config.enableRawSmoothDisagreementGate && input.config.useSmoothedDepth ? frame.sceneDepth : nil
                let rawDepthCVTex = rawScene.flatMap { makeTexture(from: $0.depthMap, pixelFormat: .r32Float, planeIndex: 0) }
                if let rawDepthCVTex { retainedCVTextures.append(rawDepthCVTex) }
                let rawConfCVTex = rawScene?.confidenceMap.flatMap { makeTexture(from: $0, pixelFormat: .r8Uint, planeIndex: 0) }
                if let rawConfCVTex { retainedCVTextures.append(rawConfCVTex) }

                centerMedianDepth = Self.sampleCenterMedianDepth(depthMap: depthMap)
                slotIdx = bufferCursor
                bufferCursor = (bufferCursor + 1) % sampleBuffers.count
                let outSampleBuf = sampleBuffers[slotIdx]
                let statsBuf = statsBuffers[slotIdx]
                memset(statsBuf.contents(), 0, MemoryLayout<MetalUnprojectStatsRaw>.stride)

                var uniforms = Self.buildUniforms(
                    frame: frame,
                    sizes: (depth: (depthTex.width, depthTex.height), y: (yTex.width, yTex.height)),
                    config: input.config,
                    stride: max(1, input.effectiveStride),
                    hasFlags: (
                        conf: confCVTex != nil,
                        rawDepth: rawDepthCVTex != nil,
                        rawConf: rawConfCVTex != nil
                    )
                )

                if let enc = commandBuffer.makeComputeCommandEncoder() {
                    enc.setComputePipelineState(unprojectPipeline)
                    enc.setTexture(depthTex, index: 0)
                    enc.setTexture(confCVTex.flatMap { CVMetalTextureGetTexture($0) } ?? depthTex, index: 1)
                    enc.setTexture(rawDepthCVTex.flatMap { CVMetalTextureGetTexture($0) } ?? depthTex, index: 2)
                    enc.setTexture(rawConfCVTex.flatMap { CVMetalTextureGetTexture($0) } ?? depthTex, index: 3)
                    enc.setTexture(yTex, index: 4)
                    enc.setTexture(cbcrTex, index: 5)
                    enc.setBytes(&uniforms, length: MemoryLayout<MetalUnprojectUniforms>.stride, index: 0)
                    enc.setBuffer(outSampleBuf, offset: 0, index: 1)
                    enc.setBuffer(statsBuf, offset: 0, index: 2)

                    let effW = (depthTex.width + uniforms.stride.intValue - 1) / uniforms.stride.intValue
                    let effH = (depthTex.height + uniforms.stride.intValue - 1) / uniforms.stride.intValue
                    let tg = MTLSize(width: 16, height: 16, depth: 1)
                    let groups = MTLSize(width: max(1, (effW + 15) / 16), height: max(1, (effH + 15) / 16), depth: 1)
                    enc.dispatchThreadgroups(groups, threadsPerThreadgroup: tg)
                    enc.endEncoding()
                    dispatchedUnproject = true
                }

                if dispatchedUnproject {
                    let capturedDepth = centerMedianDepth
                    let box = GPUCompletionBox(textures: retainedCVTextures, samplesBuffer: outSampleBuf, statsBuffer: statsBuf)
                    commandBuffer.addCompletedHandler { _ in
                        guard let capturedStats = box.statsBuffer,
                              let capturedSamples = box.samplesBuffer else { return }
                        let rawStats = capturedStats.contents().assumingMemoryBound(to: MetalUnprojectStatsRaw.self).pointee
                        let count = min(Int(rawStats.outCount), Self.maxCompactedSamples)
                        var copied: [MetalWorldSample] = []
                        if count > 0 {
                            let srcPtr = capturedSamples.contents().assumingMemoryBound(to: MetalWorldSample.self)
                            copied = Array(UnsafeBufferPointer(start: srcPtr, count: count))
                        }
                        let rejects = FrameRejectCounters(
                            flyingRejected: Int(rawStats.flyingRejected),
                            grazingRejected: Int(rawStats.grazingRejected),
                            temporalRejected: Int(rawStats.temporalRejected),
                            rimMasked: Int(rawStats.rimMasked)
                        )
                        onSamplesReady(copied, rejects, capturedDepth)
                    }
                }
            }
        }

        if !dispatchedUnproject {
            let box = GPUCompletionBox(textures: retainedCVTextures)
            commandBuffer.addCompletedHandler { _ in
                _ = box.textures.count
            }
        }

        commandBuffer.commit()
        return dispatchedUnproject
    }

    private func makeTexture(
        from buffer: CVPixelBuffer,
        pixelFormat: MTLPixelFormat,
        planeIndex: Int
    ) -> CVMetalTexture? {
        let isPlanar = CVPixelBufferIsPlanar(buffer)
        let w = isPlanar ? CVPixelBufferGetWidthOfPlane(buffer, planeIndex) : CVPixelBufferGetWidth(buffer)
        let h = isPlanar ? CVPixelBufferGetHeightOfPlane(buffer, planeIndex) : CVPixelBufferGetHeight(buffer)
        var texOut: CVMetalTexture?
        let status = CVMetalTextureCacheCreateTextureFromImage(
            nil,
            textureCache,
            buffer,
            nil,
            pixelFormat,
            w,
            h,
            planeIndex,
            &texOut
        )
        return status == kCVReturnSuccess ? texOut : nil
    }

    private static func buildUniforms(
        frame: ARFrame,
        sizes: (depth: (Int, Int), y: (Int, Int)),
        config: CaptureConfiguration,
        stride: Int,
        hasFlags: (conf: Bool, rawDepth: Bool, rawConf: Bool)
    ) -> MetalUnprojectUniforms {
        let depthSize = sizes.depth
        let ySize = sizes.y
        let flipYZ = simd_float4x4(diagonal: SIMD4<Float>(1, -1, -1, 1))
        let localToWorld = frame.camera.transform * flipYZ
        let rot = simd_float3x3(
            SIMD3(localToWorld.columns.0.x, localToWorld.columns.0.y, localToWorld.columns.0.z),
            SIMD3(localToWorld.columns.1.x, localToWorld.columns.1.y, localToWorld.columns.1.z),
            SIMD3(localToWorld.columns.2.x, localToWorld.columns.2.y, localToWorld.columns.2.z)
        )
        let k = frame.camera.intrinsics
        let scaleX = Float(depthSize.0) / Float(max(ySize.0, 1))
        let scaleY = Float(depthSize.1) / Float(max(ySize.1, 1))
        return MetalUnprojectUniforms(
            localToWorld: localToWorld,
            localToWorldRot: rot,
            depthSize: SIMD2(UInt32(depthSize.0), UInt32(depthSize.1)),
            ySize: SIMD2(UInt32(ySize.0), UInt32(ySize.1)),
            fx: k[0][0] * scaleX,
            fy: k[1][1] * scaleY,
            cx: k[2][0] * scaleX,
            cy: k[2][1] * scaleY,
            scaleX: scaleX,
            scaleY: scaleY,
            minDepth: config.minDepthMeters,
            maxDepth: config.maxDepthMeters,
            minCosIncidence: config.minCosIncidence,
            rimBorderFraction: config.sensorRimBorderFraction,
            flyingMaxGradient: config.flyingPixelMaxGradientMeters,
            flyingRelativeRatio: config.flyingPixelRelativeRatio,
            rawSmoothMaxDelta: config.rawSmoothMaxDeltaMeters,
            rawSmoothRelativeRatio: config.rawSmoothRelativeRatio,
            stride: UInt32(stride),
            minConfidence: UInt32(config.minimumConfidence.rawValue),
            enableRimMask: config.enableSensorRimMask ? 1 : 0,
            enableRawSmoothGate: config.enableRawSmoothDisagreementGate ? 1 : 0,
            enableFlyingPixelFilter: config.enableFlyingPixelFilter ? 1 : 0,
            enableGrazingGate: config.enableGrazingAngleGate ? 1 : 0,
            enableHuberNormals: config.enableHuberSurfelFusion ? 1 : 0,
            hasConfidenceMap: hasFlags.conf ? 1 : 0,
            hasRawDepthMap: hasFlags.rawDepth ? 1 : 0,
            hasRawConfidenceMap: hasFlags.rawConf ? 1 : 0,
            maxOutSamples: UInt32(Self.maxCompactedSamples)
        )
    }

    private static func sampleCenterMedianDepth(depthMap: CVPixelBuffer) -> Float? {
        CVPixelBufferLockBaseAddress(depthMap, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(depthMap, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(depthMap) else { return nil }
        let w = CVPixelBufferGetWidth(depthMap)
        let h = CVPixelBufferGetHeight(depthMap)
        let rowBytes = CVPixelBufferGetBytesPerRow(depthMap)
        var samples: [Float] = []
        samples.reserveCapacity(25)
        for r in stride(from: h * 3 / 8, to: h * 5 / 8, by: max(1, h / 16)) {
            let rowPtr = base.advanced(by: r * rowBytes).assumingMemoryBound(to: Float32.self)
            for c in stride(from: w * 3 / 8, to: w * 5 / 8, by: max(1, w / 16)) {
                let d = rowPtr[c]
                if d.isFinite, d > 0.05 { samples.append(d) }
            }
        }
        guard !samples.isEmpty else { return nil }
        samples.sort()
        return samples[samples.count / 2]
    }
}

private extension UInt32 {
    var intValue: Int { Int(self) }
}
