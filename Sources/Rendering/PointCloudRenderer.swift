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
    private let cameraBackgroundPipeline: MTLRenderPipelineState
    private let meshSampler: MTLSamplerState
    private let depthState: MTLDepthStencilState
    private let translucentDepthState: MTLDepthStencilState
    private let cameraDepthState: MTLDepthStencilState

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
    private var lastFlagsDigest: Int?
    private var lastOverlayDigest: Int?
    private var lastDeviationDigest: Int?
    private var lastGridIsDark: Bool = true

    public var camera = OrbitCameraController()
    public private(set) var scene = RenderSceneSnapshot()
    public var sharedARCameraState: SharedARCameraState?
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
              let meshFrag = library.makeFunction(name: "meshFragmentShader"),
              let camVert = library.makeFunction(name: "cameraBackgroundVertexShader"),
              let camFrag = library.makeFunction(name: "cameraBackgroundFragmentShader") else {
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

        let camDesc = MTLRenderPipelineDescriptor()
        camDesc.vertexFunction = camVert
        camDesc.fragmentFunction = camFrag
        camDesc.colorAttachments[0].pixelFormat = mtkView.colorPixelFormat
        camDesc.depthAttachmentPixelFormat = mtkView.depthStencilPixelFormat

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

        let camDepthDesc = MTLDepthStencilDescriptor()
        camDepthDesc.depthCompareFunction = .always
        camDepthDesc.isDepthWriteEnabled = false

        var zeroByte: UInt8 = 0
        guard let pointPipeline = try? device.makeRenderPipelineState(descriptor: pointDesc),
              let linePipeline = try? device.makeRenderPipelineState(descriptor: lineDesc),
              let meshPipeline = try? device.makeRenderPipelineState(descriptor: meshDesc),
              let cameraBackgroundPipeline = try? device.makeRenderPipelineState(descriptor: camDesc),
              let meshSampler = device.makeSamplerState(descriptor: samplerDesc),
              let depthState = device.makeDepthStencilState(descriptor: depthDesc),
              let translucentDepthState = device.makeDepthStencilState(descriptor: translucentDepthDesc),
              let cameraDepthState = device.makeDepthStencilState(descriptor: camDepthDesc),
              let dummyFlags = device.makeBuffer(bytes: &zeroByte, length: 1, options: .storageModeShared) else {
            return nil
        }

        self.pointPipeline = pointPipeline
        self.linePipeline = linePipeline
        self.meshPipeline = meshPipeline
        self.cameraBackgroundPipeline = cameraBackgroundPipeline
        self.meshSampler = meshSampler
        self.depthState = depthState
        self.translucentDepthState = translucentDepthState
        self.cameraDepthState = cameraDepthState
        dummyFlagsBuffer = dummyFlags

        super.init()
        buildFloorGrid(isDarkViewport: true)
        mtkView.delegate = self
    }

    @discardableResult
    public func apply(snapshot: RenderSceneSnapshot) -> Bool {
        let prev = scene
        scene = snapshot

        let renderPropsChanged =
            prev.colorMode != snapshot.colorMode ||
            prev.pointSize != snapshot.pointSize ||
            prev.minConfidence != snapshot.minConfidence ||
            prev.showFloorGrid != snapshot.showFloorGrid ||
            prev.showPointCloud != snapshot.showPointCloud ||
            prev.showBIMObjects != snapshot.showBIMObjects ||
            prev.cropPreviewBox != snapshot.cropPreviewBox ||
            prev.meshDisplayMode != snapshot.meshDisplayMode ||
            prev.transparentBackground != snapshot.transparentBackground ||
            prev.viewportClearColor != snapshot.viewportClearColor ||
            prev.isDarkViewport != snapshot.isDarkViewport ||
            prev.externalViewProjectionMatrix != snapshot.externalViewProjectionMatrix ||
            prev.scanRevision != snapshot.scanRevision ||
            prev.meshRevision != snapshot.meshRevision

        var dirty = renderPropsChanged

        if lastGridIsDark != snapshot.isDarkViewport {
            lastGridIsDark = snapshot.isDarkViewport
            buildFloorGrid(isDarkViewport: snapshot.isDarkViewport)
            dirty = true
        }

        let flagsDigest = computeFlagsDigest(snapshot)
        if flagsDigest != lastFlagsDigest {
            lastFlagsDigest = flagsDigest
            updatePointFlags(labels: snapshot.pointLabels, planarSelection: snapshot.planarSelection)
            dirty = true
        }

        let devDigest = computeDeviationDigest(snapshot.pointDeviations)
        if devDigest != lastDeviationDigest {
            lastDeviationDigest = devDigest
            updatePointDeviations(snapshot.pointDeviations)
            dirty = true
        }

        let overlayDigest = computeOverlayDigest(snapshot)
        if overlayDigest != lastOverlayDigest {
            lastOverlayDigest = overlayDigest
            rebuildOverlays()
            dirty = true
        }
        return dirty
    }

    private func computeFlagsDigest(_ snapshot: RenderSceneSnapshot) -> Int {
        var h = Hasher()
        h.combine(pointCount)
        h.combine(snapshot.scanRevision)
        h.combine(snapshot.pointLabels.count)
        if let first = snapshot.pointLabels.first { h.combine(first) }
        if let last = snapshot.pointLabels.last { h.combine(last) }
        h.combine(snapshot.pointLabels.count > 2 ? snapshot.pointLabels[snapshot.pointLabels.count / 2] : 0)
        h.combine(snapshot.groupIndices.count)
        h.combine(snapshot.selectedBIMTarget)
        h.combine(snapshot.multiSelectedBIMTargets)
        h.combine(snapshot.previewHighlightIndices.count)
        if let first = snapshot.previewHighlightIndices.first { h.combine(first) }
        h.combine(snapshot.planarSelection?.polarity.rawValue)
        h.combine(snapshot.planarSelection?.zoneMode.rawValue)
        h.combine(snapshot.planarSelection?.coreIndices.count)
        h.combine(snapshot.planarSelection?.fringeIndices.count)
        h.combine(snapshot.planarSelection?.outerFootprintIndices.count)
        h.combine(snapshot.planarSelection?.invertedIndices.count)
        h.combine(snapshot.classifiedGroups.count)
        return h.finalize()
    }

    private func computeDeviationDigest(_ bytes: [UInt8]) -> Int {
        var h = Hasher()
        h.combine(bytes.count)
        h.combine(pointCount)
        if let first = bytes.first { h.combine(first) }
        if bytes.count > 2 { h.combine(bytes[bytes.count / 2]) }
        if let last = bytes.last { h.combine(last) }
        return h.finalize()
    }

    private func computeOverlayDigest(_ snapshot: RenderSceneSnapshot) -> Int {
        var h = Hasher()
        h.combine(snapshot.scanRevision)
        h.combine(snapshot.showBIMObjects)
        h.combine(snapshot.showTopologyOverlay)
        h.combine(snapshot.cropPreviewBox)
        h.combine(snapshot.activeCropHandle)
        h.combine(snapshot.hoveredCropHandle)
        h.combine(snapshot.measurements)
        h.combine(snapshot.pendingMeasurementStart)
        h.combine(snapshot.planarSelection?.coreIndices.count)
        h.combine(snapshot.planarSelection?.normal.x)
        h.combine(snapshot.planarSelection?.normal.y)
        h.combine(snapshot.planarSelection?.normal.z)
        h.combine(snapshot.planarSelection?.origin.x)
        h.combine(snapshot.planarSelection?.polarity.rawValue)
        h.combine(snapshot.planarSeedPicks)
        h.combine(snapshot.planeVisibility.showCP)
        h.combine(snapshot.planeVisibility.showPrimaryAP)
        h.combine(snapshot.planeVisibility.showSecondaryAP)
        h.combine(snapshot.planeVisibility.showNormal)
        h.combine(snapshot.planeVisibility.showExtrusionPreview)
        h.combine(snapshot.previewExtrusionThicknessMeters)
        h.combine(snapshot.previewSemanticClass)
        h.combine(snapshot.previewLocationLine)
        h.combine(snapshot.structuralEdges.count)
        h.combine(snapshot.structuralCorners.count)
        h.combine(snapshot.wallOpenings.count)
        h.combine(snapshot.mepRuns.count)
        h.combine(snapshot.penetrations.count)
        h.combine(snapshot.keyframes.count)
        h.combine(snapshot.controlPoints.count)
        h.combine(snapshot.trueNorthAzimuthDegrees)
        h.combine(snapshot.sceneTopology?.analyzedPointCount)
        h.combine(snapshot.classifiedGroups)
        h.combine(snapshot.selectedBIMTarget)
        h.combine(snapshot.multiSelectedBIMTargets)
        return h.finalize()
    }

    public func updatePoints(_ points: [PointVertex], fitCamera: Bool) {
        cachedPoints = points
        pointCount = points.count
        pointBufferCapacity = points.count
        lastFlagsDigest = nil
        lastDeviationDigest = nil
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
            markMultiSelectedTargets(into: &packed)
        } else if let target = scene.selectedBIMTarget {
            markSelectedTarget(target, into: &packed)
        }

        flagsBuffer = packed.withUnsafeBytes { raw in
            device.makeBuffer(bytes: raw.baseAddress!, length: packed.count, options: .storageModeShared)
        }
    }

    private func markMultiSelectedTargets(into packed: inout [UInt8]) {
        for target in scene.multiSelectedBIMTargets {
            markSelectedTarget(target, into: &packed)
        }
    }

    private func markSelectedTarget(_ target: SelectableBIMTarget, into packed: inout [UInt8]) {
        switch target {
        case let .group(selID):
            guard let gIdx = scene.classifiedGroups.firstIndex(where: { $0.id == selID }) else { return }
            let encoded = UInt16(gIdx + 1)
            var matched = 0
            if scene.groupIndices.count == pointCount {
                for i in 0 ..< pointCount where scene.groupIndices[i] == encoded {
                    packed[i] |= 0x40
                    matched += 1
                }
            }
            guard matched == 0, cachedPoints.count == pointCount else { return }
            let grp = scene.classifiedGroups[gIdx]
            if let summary = grp.planeSummary {
                let n = simd_length(summary.normal) > 1e-5 ? simd_normalize(summary.normal) : SIMD3<Float>(0, 0, 1)
                let frame = summary.resolvedLocalFrame(fallbackBounds: grp.bounds)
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
            } else if let b = grp.bounds {
                let pad: Float = 0.06
                for i in 0 ..< pointCount {
                    let p = cachedPoints[i].position
                    if p.x >= b.minX - pad, p.x <= b.maxX + pad,
                       p.y >= b.minY - pad, p.y <= b.maxY + pad,
                       p.z >= b.minZ - pad, p.z <= b.maxZ + pad {
                        packed[i] |= 0x40
                    }
                }
            }

        case let .opening(opID):
            guard cachedPoints.count == pointCount,
                  let opening = scene.wallOpenings.first(where: { $0.id == opID }),
                  opening.corners.count == 4 else { return }
            let bl = opening.corners[0]
            let uVec = opening.corners[1] - bl
            let vVec = opening.corners[3] - bl
            let uLen = simd_length(uVec)
            let vLen = simd_length(vVec)
            guard uLen > 0.05, vLen > 0.05 else { return }
            let uDir = uVec / uLen
            let vDir = vVec / vLen
            let nRaw = simd_cross(uDir, vDir)
            guard simd_length(nRaw) > 1e-4 else { return }
            let n = simd_normalize(nRaw)
            let pad: Float = 0.06
            for i in 0 ..< pointCount {
                let rel = cachedPoints[i].position - bl
                guard abs(simd_dot(rel, n)) <= 0.14 else { continue }
                let u = simd_dot(rel, uDir)
                let v = simd_dot(rel, vDir)
                if u >= -pad, u <= uLen + pad, v >= -pad, v <= vLen + pad {
                    packed[i] |= 0x40
                }
            }

        case let .mepRun(runID):
            guard cachedPoints.count == pointCount,
                  let run = scene.mepRuns.first(where: { $0.id == runID }) else { return }
            let seg = run.end - run.start
            let lenSq = simd_length_squared(seg)
            let tol = max(0.08, run.radiusMeters + 0.05)
            let tolSq = tol * tol
            for i in 0 ..< pointCount {
                let p = cachedPoints[i].position
                let t: Float = lenSq > 1e-6 ? max(0, min(1, simd_dot(p - run.start, seg) / lenSq)) : 0
                let closest = run.start + seg * t
                if simd_length_squared(p - closest) <= tolSq {
                    packed[i] |= 0x40
                }
            }

        case let .penetration(penID):
            guard cachedPoints.count == pointCount,
                  let pen = scene.penetrations.first(where: { $0.id == penID }) else { return }
            let tol = max(0.10, pen.openingDiameterOrWidthMeters * 0.7)
            let tolSq = tol * tol
            for i in 0 ..< pointCount where simd_length_squared(cachedPoints[i].position - pen.position) <= tolSq {
                packed[i] |= 0x40
            }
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

    private func buildFloorGrid(isDarkViewport: Bool) {
        let lines = SceneOverlayGeometryBuilder.buildFloorGrid(isDarkViewport: isDarkViewport)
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
        let clear = scene.viewportClearColor
        view.clearColor = scene.transparentBackground
            ? MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
            : MTLClearColor(red: Double(clear.x), green: Double(clear.y), blue: Double(clear.z), alpha: Double(clear.w))
        guard let drawable = view.currentDrawable,
              let passDesc = view.currentRenderPassDescriptor,
              let commandBuffer = commandQueue.makeCommandBuffer(),
              let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: passDesc) else {
            return
        }

        let arSnap = sharedARCameraState?.snapshot()
        let aspect = Float(max(view.drawableSize.width, 1) / max(view.drawableSize.height, 1))
        let cropMinVec = scene.cropPreviewBox.map { SIMD4<Float>($0.minX, $0.minY, $0.minZ, 1) } ?? .zero
        let cropMaxVec = scene.cropPreviewBox.map { SIMD4<Float>($0.maxX, $0.maxY, $0.maxZ, 1) } ?? .zero
        let vpMatrix = arSnap?.viewProjectionMatrix ?? scene.externalViewProjectionMatrix ?? camera.viewProjectionMatrix(aspect: aspect)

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

        if !scene.transparentBackground, let camTex = arSnap?.cameraTexture {
            var uvTransform = arSnap?.displayTransform ?? matrix_identity_float3x3
            encoder.setDepthStencilState(cameraDepthState)
            encoder.setRenderPipelineState(cameraBackgroundPipeline)
            encoder.setVertexBytes(&uvTransform, length: MemoryLayout<simd_float3x3>.stride, index: 0)
            encoder.setFragmentTexture(camTex, index: 0)
            encoder.setFragmentSamplerState(meshSampler, index: 0)
            encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
        }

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
