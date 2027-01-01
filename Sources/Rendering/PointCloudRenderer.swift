import Metal
import MetalKit
import simd

private struct MetalMeshVertex {
    var x: Float
    var y: Float
    var z: Float
    var nx: Float
    var ny: Float
    var nz: Float
    var r: UInt8
    var g: UInt8
    var b: UInt8
    var a: UInt8
    var u: Float
    var v: Float
}

private struct MeshUniforms {
    var viewProjectionMatrix: simd_float4x4
    var minElevation: Float
    var maxElevation: Float
    var useTexture: UInt32
    var isWireframe: UInt32
}

private struct PointUniforms {
    var viewProjectionMatrix: simd_float4x4
    var pointSize: Float
    var minElevation: Float
    var maxElevation: Float
    var colorMode: UInt32
    var minConfidence: UInt32
    var cropEnabled: UInt32
    var hasFlagsBuffer: UInt32
    var hasDeviationBuffer: UInt32 = 0
    var cropMin: SIMD4<Float>
    var cropMax: SIMD4<Float>
}

@MainActor
public final class PointCloudRenderer: NSObject, MTKViewDelegate {
    private let device: MTLDevice
    private let commandQueue: MTLCommandQueue
    private let pointPipeline: MTLRenderPipelineState
    private let linePipeline: MTLRenderPipelineState
    private let meshPipeline: MTLRenderPipelineState
    private let meshSampler: MTLSamplerState
    private let depthState: MTLDepthStencilState
    private let translucentDepthState: MTLDepthStencilState

    private var pointBuffer: MTLBuffer?
    private var flagsBuffer: MTLBuffer?
    private var dummyFlagsBuffer: MTLBuffer
    private var deviationBuffer: MTLBuffer?
    private var meshVertexBuffer: MTLBuffer?
    private var meshIndexBuffer: MTLBuffer?
    private var meshIndexCount: Int = 0
    private var meshTexture: MTLTexture?
    private var meshHasUV: Bool = false
    private var cachedPoints: [PointVertex] = []
    private var pointCount: Int = 0
    private var pointBufferCapacity: Int = 0
    private var gridBuffer: MTLBuffer?
    private var gridVertexCount: Int = 0
    private var overlayLineBuffer: MTLBuffer?
    private var overlayLineVertexCount: Int = 0
    private var planeTriangleBuffer: MTLBuffer?
    private var planeTriangleVertexCount: Int = 0

    public var camera = OrbitCameraController()
    public private(set) var scene = RenderSceneSnapshot()
    public var bounds: BoundingBox3D = .empty
    public var onCameraChanged: ((OrbitCameraController, CGSize) -> Void)?

    private var viewportSize: CGSize = .zero

    public init?(mtkView: MTKView) {
        guard let device = mtkView.device ?? MTLCreateSystemDefaultDevice(),
              let commandQueue = device.makeCommandQueue(),
              let library = device.makeDefaultLibrary(),
              let pointVert = library.makeFunction(name: "pointVertexShader"),
              let pointFrag = library.makeFunction(name: "pointFragmentShader"),
              let lineVert = library.makeFunction(name: "lineVertexShader"),
              let lineFrag = library.makeFunction(name: "lineFragmentShader"),
              let meshVert = library.makeFunction(name: "meshVertexShader"),
              let meshFrag = library.makeFunction(name: "meshFragmentShader") else {
            return nil
        }

        self.device = device
        self.commandQueue = commandQueue
        mtkView.device = device
        mtkView.colorPixelFormat = .bgra8Unorm
        mtkView.depthStencilPixelFormat = .depth32Float
        mtkView.clearColor = MTLClearColor(red: 0.07, green: 0.08, blue: 0.11, alpha: 1.0)

        let pointDesc = MTLRenderPipelineDescriptor()
        pointDesc.vertexFunction = pointVert
        pointDesc.fragmentFunction = pointFrag
        pointDesc.colorAttachments[0].pixelFormat = mtkView.colorPixelFormat
        pointDesc.colorAttachments[0].isBlendingEnabled = true
        pointDesc.colorAttachments[0].sourceRGBBlendFactor = .sourceAlpha
        pointDesc.colorAttachments[0].destinationRGBBlendFactor = .oneMinusSourceAlpha
        pointDesc.depthAttachmentPixelFormat = mtkView.depthStencilPixelFormat

        let lineDesc = MTLRenderPipelineDescriptor()
        lineDesc.vertexFunction = lineVert
        lineDesc.fragmentFunction = lineFrag
        lineDesc.colorAttachments[0].pixelFormat = mtkView.colorPixelFormat
        lineDesc.colorAttachments[0].isBlendingEnabled = true
        lineDesc.colorAttachments[0].sourceRGBBlendFactor = .sourceAlpha
        lineDesc.colorAttachments[0].destinationRGBBlendFactor = .oneMinusSourceAlpha
        lineDesc.depthAttachmentPixelFormat = mtkView.depthStencilPixelFormat

        let meshDesc = MTLRenderPipelineDescriptor()
        meshDesc.vertexFunction = meshVert
        meshDesc.fragmentFunction = meshFrag
        meshDesc.colorAttachments[0].pixelFormat = mtkView.colorPixelFormat
        meshDesc.colorAttachments[0].isBlendingEnabled = true
        meshDesc.colorAttachments[0].sourceRGBBlendFactor = .sourceAlpha
        meshDesc.colorAttachments[0].destinationRGBBlendFactor = .oneMinusSourceAlpha
        meshDesc.depthAttachmentPixelFormat = mtkView.depthStencilPixelFormat

        let samplerDesc = MTLSamplerDescriptor()
        samplerDesc.minFilter = .linear
        samplerDesc.magFilter = .linear
        samplerDesc.sAddressMode = .clampToEdge
        samplerDesc.tAddressMode = .clampToEdge

        let depthDesc = MTLDepthStencilDescriptor()
        depthDesc.depthCompareFunction = .less
        depthDesc.isDepthWriteEnabled = true

        let translucentDepthDesc = MTLDepthStencilDescriptor()
        translucentDepthDesc.depthCompareFunction = .lessEqual
        translucentDepthDesc.isDepthWriteEnabled = false

        var zeroByte: UInt8 = 0
        guard let pointPipeline = try? device.makeRenderPipelineState(descriptor: pointDesc),
              let linePipeline = try? device.makeRenderPipelineState(descriptor: lineDesc),
              let meshPipeline = try? device.makeRenderPipelineState(descriptor: meshDesc),
              let meshSampler = device.makeSamplerState(descriptor: samplerDesc),
              let depthState = device.makeDepthStencilState(descriptor: depthDesc),
              let translucentDepthState = device.makeDepthStencilState(descriptor: translucentDepthDesc),
              let dummyFlags = device.makeBuffer(bytes: &zeroByte, length: 1, options: .storageModeShared) else {
            return nil
        }

        self.pointPipeline = pointPipeline
        self.linePipeline = linePipeline
        self.meshPipeline = meshPipeline
        self.meshSampler = meshSampler
        self.depthState = depthState
        self.translucentDepthState = translucentDepthState
        dummyFlagsBuffer = dummyFlags

        super.init()
        buildFloorGrid()
        mtkView.delegate = self
    }

    public func apply(snapshot: RenderSceneSnapshot) {
        scene = snapshot
        updatePointFlags(labels: snapshot.pointLabels, planarSelection: snapshot.planarSelection)
        updatePointDeviations(snapshot.pointDeviations)
        rebuildOverlays()
    }

    public func updatePoints(_ points: [PointVertex], fitCamera: Bool) {
        cachedPoints = points
        pointCount = points.count
        pointBufferCapacity = points.count
        bounds = BoundingBox3D.compute(from: points)

        if points.isEmpty {
            pointBuffer = nil
        } else {
            let byteCount = points.count * MemoryLayout<PointVertex>.stride
            pointBuffer = points.withUnsafeBytes { raw in
                device.makeBuffer(bytes: raw.baseAddress!, length: byteCount, options: .storageModeShared)
            }
        }

        if fitCamera, !points.isEmpty {
            camera.fit(bounds: bounds)
            notifyCameraChanged()
        }
    }

    public func updateMesh(_ mesh: ReconstructedMesh?, textureJPEG: Data?) {
        guard let mesh, !mesh.isEmpty else {
            meshVertexBuffer = nil
            meshIndexBuffer = nil
            meshIndexCount = 0
            meshTexture = nil
            meshHasUV = false
            return
        }

        let gpuVerts = mesh.vertices.map { v in
            MetalMeshVertex(
                x: v.positionX, y: v.positionY, z: v.positionZ,
                nx: v.normalX, ny: v.normalY, nz: v.normalZ,
                r: v.r, g: v.g, b: v.b, a: v.a,
                u: v.u, v: 1.0 - v.v
            )
        }
        meshVertexBuffer = gpuVerts.withUnsafeBytes { raw in
            guard let base = raw.baseAddress else { return nil }
            return device.makeBuffer(bytes: base, length: raw.count, options: .storageModeShared)
        }
        meshIndexBuffer = mesh.indices.withUnsafeBytes { raw in
            guard let base = raw.baseAddress else { return nil }
            return device.makeBuffer(bytes: base, length: raw.count, options: .storageModeShared)
        }
        meshIndexCount = mesh.indices.count
        meshHasUV = mesh.hasUVTexture

        if let texData = textureJPEG, mesh.hasUVTexture {
            let loader = MTKTextureLoader(device: device)
            meshTexture = try? loader.newTexture(data: texData, options: [.SRGB: false, .origin: MTKTextureLoader.Origin.topLeft])
        } else {
            meshTexture = nil
        }
    }

    /// Patches only modified voxel slots in-place inside a geometrically growing `MTLBuffer`,
    /// avoiding full-cloud reallocations during large live LiDAR walks.
    public func applyIncrementalPatches(_ batch: LivePointPatchBatch) {
        guard batch.totalCount > 0 else {
            pointBuffer = nil
            pointCount = 0
            pointBufferCapacity = 0
            cachedPoints = []
            bounds = .empty
            return
        }

        let stride = MemoryLayout<PointVertex>.stride
        if pointBuffer == nil || batch.totalCount > pointBufferCapacity {
            var newCap = max(65536, pointBufferCapacity == 0 ? 65536 : pointBufferCapacity * 2)
            while newCap < batch.totalCount {
                newCap *= 2
            }
            guard let newBuffer = device.makeBuffer(length: newCap * stride, options: .storageModeShared) else {
                return
            }
            if let oldBuffer = pointBuffer, pointCount > 0 {
                memcpy(newBuffer.contents(), oldBuffer.contents(), pointCount * stride)
            }
            pointBuffer = newBuffer
            pointBufferCapacity = newCap
        }

        guard let buffer = pointBuffer else { return }
        let ptr = buffer.contents().assumingMemoryBound(to: PointVertex.self)
        let hadBounds = pointCount > 0
        var minX = hadBounds ? bounds.minX : Float.greatestFiniteMagnitude
        var minY = hadBounds ? bounds.minY : Float.greatestFiniteMagnitude
        var minZ = hadBounds ? bounds.minZ : Float.greatestFiniteMagnitude
        var maxX = hadBounds ? bounds.maxX : -Float.greatestFiniteMagnitude
        var maxY = hadBounds ? bounds.maxY : -Float.greatestFiniteMagnitude
        var maxZ = hadBounds ? bounds.maxZ : -Float.greatestFiniteMagnitude

        for patch in batch.patches where patch.slotIndex >= 0 && patch.slotIndex < pointBufferCapacity {
            let v = patch.vertex
            ptr[patch.slotIndex] = v
            minX = min(minX, v.x)
            minY = min(minY, v.y)
            minZ = min(minZ, v.z)
            maxX = max(maxX, v.x)
            maxY = max(maxY, v.y)
            maxZ = max(maxZ, v.z)
        }

        pointCount = batch.totalCount
        if minX <= maxX, minY <= maxY, minZ <= maxZ {
            bounds = BoundingBox3D(min: SIMD3(minX, minY, minZ), max: SIMD3(maxX, maxY, maxZ))
        }
    }

    /// Uploads packed per-point class & selection flags (bits 0..5 = classID 0..63, bit 6 = core selected, bit 7 = fringe selected).
    public func updatePointFlags(labels: [UInt8], planarSelection: PlanarSelectionModel?) {
        guard pointCount > 0 else {
            flagsBuffer = nil
            return
        }
        var packed = Array(repeating: UInt8(0), count: pointCount)
        let copyCount = min(labels.count, pointCount)
        for i in 0 ..< copyCount {
            packed[i] = labels[i] & 0x3F
        }

        if let plane = planarSelection {
            switch plane.polarity {
            case .inner:
                let showCore = plane.mode != .sevenPoint || plane.zoneMode != .peelShell
                let showFringe = plane.mode == .sevenPoint && plane.zoneMode != .coreOnly
                if showCore {
                    for idx in plane.coreIndices where idx < pointCount {
                        packed[idx] |= 0x40
                    }
                }
                if showFringe {
                    for idx in plane.fringeIndices where idx < pointCount {
                        packed[idx] |= 0x80
                    }
                }
            case .outer:
                for idx in plane.outerFootprintIndices where idx < pointCount {
                    packed[idx] |= 0x80
                }
            case .invert:
                for idx in plane.invertedIndices where idx < pointCount {
                    packed[idx] |= 0x40
                }
            }
        } else if !scene.previewHighlightIndices.isEmpty {
            for idx in scene.previewHighlightIndices where idx >= 0 && idx < pointCount {
                packed[idx] |= 0x40
            }
        } else if !scene.multiSelectedBIMTargets.isEmpty {
            let selectedGroupOffsets: Set<UInt16> = Set(
                scene.classifiedGroups.enumerated().compactMap { idx, group in
                    scene.multiSelectedBIMTargets.contains(.group(group.id)) ? UInt16(idx + 1) : nil
                }
            )
            if !selectedGroupOffsets.isEmpty, scene.groupIndices.count == pointCount {
                for i in 0 ..< pointCount where selectedGroupOffsets.contains(scene.groupIndices[i]) {
                    packed[i] |= 0x40
                }
            }
        } else if let selID = scene.selectedGroupID,
                  let gIdx = scene.classifiedGroups.firstIndex(where: { $0.id == selID }) {
            let encoded = UInt16(gIdx + 1)
            var matched = 0
            if scene.groupIndices.count == pointCount {
                for i in 0 ..< pointCount where scene.groupIndices[i] == encoded {
                    packed[i] |= 0x40
                    matched += 1
                }
            }
            if matched == 0,
               cachedPoints.count == pointCount,
               let summary = scene.classifiedGroups[gIdx].planeSummary {
                let n = simd_length(summary.normal) > 1e-5 ? simd_normalize(summary.normal) : SIMD3<Float>(0, 0, 1)
                let frame = summary.resolvedLocalFrame(fallbackBounds: scene.classifiedGroups[gIdx].bounds)
                let slabTol = max(0.08, summary.depthThicknessMeters + 0.04)
                let pad: Float = 0.06
                for i in 0 ..< pointCount {
                    let rel = cachedPoints[i].position - summary.origin
                    guard abs(simd_dot(rel, n)) <= slabTol else { continue }
                    let u = simd_dot(rel, frame.axisU)
                    let v = simd_dot(rel, frame.axisV)
                    if u >= frame.minU - pad, u <= frame.maxU + pad,
                       v >= frame.minV - pad, v <= frame.maxV + pad {
                        packed[i] |= 0x40
                    }
                }
            }
        }

        flagsBuffer = packed.withUnsafeBytes { raw in
            device.makeBuffer(bytes: raw.baseAddress!, length: packed.count, options: .storageModeShared)
        }
    }

    public func updatePointDeviations(_ bytes: [UInt8]) {
        guard !bytes.isEmpty, bytes.count == pointCount else {
            deviationBuffer = nil
            return
        }
        if let existing = deviationBuffer, existing.length == bytes.count {
            bytes.withUnsafeBytes { raw in
                if let base = raw.baseAddress {
                    existing.contents().copyMemory(from: base, byteCount: bytes.count)
                }
            }
            return
        }
        deviationBuffer = bytes.withUnsafeBytes { raw in
            guard let base = raw.baseAddress else { return nil }
            return device.makeBuffer(bytes: base, length: bytes.count, options: .storageModeShared)
        }
    }

    public func rebuildOverlays() {
        let geometry = SceneOverlayGeometryBuilder.buildOverlays(from: scene)
        overlayLineVertexCount = geometry.lines.count
        if geometry.lines.isEmpty {
            overlayLineBuffer = nil
        } else {
            let byteCount = geometry.lines.count * MemoryLayout<OverlayLineVertex>.stride
            overlayLineBuffer = geometry.lines.withUnsafeBytes { raw in
                device.makeBuffer(bytes: raw.baseAddress!, length: byteCount, options: .storageModeShared)
            }
        }

        planeTriangleVertexCount = geometry.triangles.count
        if geometry.triangles.isEmpty {
            planeTriangleBuffer = nil
        } else {
            let byteCount = geometry.triangles.count * MemoryLayout<OverlayLineVertex>.stride
            planeTriangleBuffer = geometry.triangles.withUnsafeBytes { raw in
                device.makeBuffer(bytes: raw.baseAddress!, length: byteCount, options: .storageModeShared)
            }
        }
    }

    private func buildFloorGrid() {
        let lines = SceneOverlayGeometryBuilder.buildFloorGrid()
        gridVertexCount = lines.count
        let byteCount = lines.count * MemoryLayout<OverlayLineVertex>.stride
        gridBuffer = lines.withUnsafeBytes { raw in
            device.makeBuffer(bytes: raw.baseAddress!, length: byteCount, options: .storageModeShared)
        }
    }

    public func notifyCameraChanged() {
        onCameraChanged?(camera, viewportSize)
    }

    public func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {
        viewportSize = view.bounds.size
        notifyCameraChanged()
    }

    public func draw(in view: MTKView) {
        viewportSize = view.bounds.size
        view.clearColor = scene.transparentBackground
            ? MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
            : MTLClearColor(red: 0.07, green: 0.08, blue: 0.11, alpha: 1.0)
        guard let drawable = view.currentDrawable,
              let passDesc = view.currentRenderPassDescriptor,
              let commandBuffer = commandQueue.makeCommandBuffer(),
              let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: passDesc) else {
            return
        }

        let aspect = Float(max(view.drawableSize.width, 1) / max(view.drawableSize.height, 1))
        let cropMinVec = scene.cropPreviewBox.map { SIMD4<Float>($0.minX, $0.minY, $0.minZ, 1) } ?? .zero
        let cropMaxVec = scene.cropPreviewBox.map { SIMD4<Float>($0.maxX, $0.maxY, $0.maxZ, 1) } ?? .zero
        let vpMatrix = scene.externalViewProjectionMatrix ?? camera.viewProjectionMatrix(aspect: aspect)

        var uniforms = PointUniforms(
            viewProjectionMatrix: vpMatrix,
            pointSize: scene.pointSize,
            minElevation: bounds.minY,
            maxElevation: max(bounds.maxY, bounds.minY + 0.1),
            colorMode: scene.colorMode.rawValue,
            minConfidence: UInt32(scene.minConfidence.rawValue),
            cropEnabled: scene.cropPreviewBox == nil ? 0 : 1,
            hasFlagsBuffer: flagsBuffer == nil ? 0 : 1,
            hasDeviationBuffer: deviationBuffer == nil ? 0 : 1,
            cropMin: cropMinVec,
            cropMax: cropMaxVec
        )

        encoder.setDepthStencilState(depthState)

        if scene.showFloorGrid, let gridBuffer, gridVertexCount > 0 {
            encoder.setRenderPipelineState(linePipeline)
            encoder.setVertexBuffer(gridBuffer, offset: 0, index: 0)
            encoder.setVertexBytes(&uniforms, length: MemoryLayout<PointUniforms>.stride, index: 1)
            encoder.drawPrimitives(type: .line, vertexStart: 0, vertexCount: gridVertexCount)
        }

        if scene.meshDisplayMode != .hidden,
           let meshVertexBuffer,
           let meshIndexBuffer,
           meshIndexCount >= 3 {
            let useTex = (scene.meshDisplayMode == .textured && meshHasUV && meshTexture != nil)
            var meshUniforms = MeshUniforms(
                viewProjectionMatrix: vpMatrix,
                minElevation: bounds.minY,
                maxElevation: max(bounds.maxY, bounds.minY + 0.1),
                useTexture: useTex ? 1 : 0,
                isWireframe: scene.meshDisplayMode == .wireframe ? 1 : 0
            )
            encoder.setRenderPipelineState(meshPipeline)
            encoder.setTriangleFillMode(scene.meshDisplayMode == .wireframe ? .lines : .fill)
            encoder.setVertexBuffer(meshVertexBuffer, offset: 0, index: 0)
            encoder.setVertexBytes(&meshUniforms, length: MemoryLayout<MeshUniforms>.stride, index: 1)
            encoder.setFragmentBytes(&meshUniforms, length: MemoryLayout<MeshUniforms>.stride, index: 1)
            if let meshTexture {
                encoder.setFragmentTexture(meshTexture, index: 0)
            }
            encoder.setFragmentSamplerState(meshSampler, index: 0)
            encoder.drawIndexedPrimitives(
                type: .triangle,
                indexCount: meshIndexCount,
                indexType: .uint32,
                indexBuffer: meshIndexBuffer,
                indexBufferOffset: 0
            )
            encoder.setTriangleFillMode(.fill)
        }

        if scene.showPointCloud, let pointBuffer, pointCount > 0 {
            encoder.setRenderPipelineState(pointPipeline)
            encoder.setVertexBuffer(pointBuffer, offset: 0, index: 0)
            encoder.setVertexBytes(&uniforms, length: MemoryLayout<PointUniforms>.stride, index: 1)
            encoder.setVertexBuffer(flagsBuffer ?? dummyFlagsBuffer, offset: 0, index: 2)
            encoder.setVertexBuffer(deviationBuffer ?? dummyFlagsBuffer, offset: 0, index: 3)
            encoder.drawPrimitives(type: .point, vertexStart: 0, vertexCount: pointCount)
        }

        if let overlayLineBuffer, overlayLineVertexCount > 0 {
            encoder.setRenderPipelineState(linePipeline)
            encoder.setVertexBuffer(overlayLineBuffer, offset: 0, index: 0)
            encoder.setVertexBytes(&uniforms, length: MemoryLayout<PointUniforms>.stride, index: 1)
            encoder.drawPrimitives(type: .line, vertexStart: 0, vertexCount: overlayLineVertexCount)
        }

        if let planeTriangleBuffer, planeTriangleVertexCount > 0 {
            encoder.setDepthStencilState(translucentDepthState)
            encoder.setRenderPipelineState(linePipeline)
            encoder.setVertexBuffer(planeTriangleBuffer, offset: 0, index: 0)
            encoder.setVertexBytes(&uniforms, length: MemoryLayout<PointUniforms>.stride, index: 1)
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: planeTriangleVertexCount)
        }

        encoder.endEncoding()
        commandBuffer.present(drawable)
        commandBuffer.commit()
    }
}
