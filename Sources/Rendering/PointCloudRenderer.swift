import Metal
import MetalKit
import simd

public enum PointColorMode: UInt32, CaseIterable, Identifiable, Sendable {
    case rgb = 0
    case elevation = 1
    case confidence = 2
    case classification = 3
    case deviation = 4

    public var id: UInt32 { rawValue }

    public var title: String {
        switch self {
        case .rgb: "Color"
        case .elevation: "Height"
        case .confidence: "Confidence"
        case .classification: "Class"
        case .deviation: "Deviation"
        }
    }
}

public enum MeshDisplayMode: String, CaseIterable, Identifiable, Sendable {
    case hidden = "Off"
    case shaded = "Shaded"
    case textured = "Textured"
    case wireframe = "Wireframe"

    public var id: String { rawValue }
}

private struct LineVertex {
    var x: Float
    var y: Float
    var z: Float
    var r: UInt8
    var g: UInt8
    var b: UInt8
    var a: UInt8
}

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
    /// When set (Live AR Overlay mode), overrides the orbit camera for 1:1 physical camera alignment.
    public var externalViewProjectionMatrix: simd_float4x4?
    public var transparentBackground = false
    public var colorMode: PointColorMode = .rgb
    public var pointSize: Float = 5.5
    public var minConfidence: ConfidenceLevel = .low
    public var showFloorGrid = true
    public var showPointCloud = true
    public var showBIMObjects = true
    public var meshDisplayMode: MeshDisplayMode = .hidden
    public var cropPreviewBox: BoundingBox3D?
    public var measurements: [Measurement3D] = []
    public var pendingMeasurementStart: SIMD3<Float>?
    public var planarSelection: PlanarSelectionModel?
    public var planarSeedPicks: [SIMD3<Float>] = []
    public var planeVisibility = PlaneLayerVisibility()
    public var previewExtrusionThicknessMeters: Float = 0.2032
    public var previewSemanticClass: SemanticClass = .wall
    public var previewLocationLine: RevitWallLocationLine = .finishFaceInterior
    public var previewHighlightIndices: [Int] = []
    public var structuralEdges: [StructuralEdge3D] = []
    public var structuralCorners: [StructuralCorner3D] = []
    public var wallOpenings: [WallOpening3D] = []
    public var mepRuns: [MEPRunPrimitive3D] = []
    public var penetrations: [Penetration3D] = []
    public var keyframes: [PosedKeyframe] = []
    public var controlPoints: [SurveyControlPoint] = []
    public var trueNorthAzimuthDegrees: Double = 0
    public var sceneTopology: SceneTopologyGraph?
    public var showTopologyOverlay = false
    public var classifiedGroups: [PointGroup] = []
    public var groupIndices: [UInt16] = []
    public var selectedBIMTarget: SelectableBIMTarget?
    public var multiSelectedBIMTargets: Set<SelectableBIMTarget> = []
    public var selectedGroupID: UUID? {
        get {
            if case let .group(id) = selectedBIMTarget { return id }
            return nil
        }
        set {
            selectedBIMTarget = newValue.map { .group($0) }
        }
    }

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
        } else if !previewHighlightIndices.isEmpty {
            for idx in previewHighlightIndices where idx >= 0 && idx < pointCount {
                packed[idx] |= 0x40
            }
        } else if !multiSelectedBIMTargets.isEmpty {
            let selectedGroupOffsets: Set<UInt16> = Set(
                classifiedGroups.enumerated().compactMap { idx, group in
                    multiSelectedBIMTargets.contains(.group(group.id)) ? UInt16(idx + 1) : nil
                }
            )
            if !selectedGroupOffsets.isEmpty, groupIndices.count == pointCount {
                for i in 0 ..< pointCount where selectedGroupOffsets.contains(groupIndices[i]) {
                    packed[i] |= 0x40
                }
            }
        } else if let selID = selectedGroupID,
                  let gIdx = classifiedGroups.firstIndex(where: { $0.id == selID }) {
            let encoded = UInt16(gIdx + 1)
            var matched = 0
            if groupIndices.count == pointCount {
                for i in 0 ..< pointCount where groupIndices[i] == encoded {
                    packed[i] |= 0x40
                    matched += 1
                }
            }
            // Fallback geometric highlight for legacy bundles without `group_ids.bin`
            if matched == 0,
               cachedPoints.count == pointCount,
               let summary = classifiedGroups[gIdx].planeSummary {
                let n = simd_length(summary.normal) > 1e-5 ? simd_normalize(summary.normal) : SIMD3<Float>(0, 0, 1)
                let frame = summary.resolvedLocalFrame(fallbackBounds: classifiedGroups[gIdx].bounds)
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
        var lines: [LineVertex] = []
        var triangles: [LineVertex] = []

        if let box = cropPreviewBox {
            appendBoxWireframe(box, color: (56, 214, 255, 235), to: &lines)
        }

        for m in measurements {
            appendSegment(from: m.start, to: m.end, color: (255, 214, 10, 255), to: &lines)
            appendCrosshair(at: m.start, radius: 0.045, color: (255, 149, 0, 255), to: &lines)
            appendCrosshair(at: m.end, radius: 0.045, color: (255, 149, 0, 255), to: &lines)
        }

        if let pending = pendingMeasurementStart {
            appendCrosshair(at: pending, radius: 0.06, color: (48, 209, 88, 255), to: &lines)
        }

        if showBIMObjects {
            // Phase B: Structural Edges (emerald), 3D Corners (white-gold), and Hosted Wall Openings (Door orange / Window cyan)
            for edge in structuralEdges {
                appendSegment(from: edge.start, to: edge.end, color: (64, 232, 134, 245), to: &lines)
            }
            for corner in structuralCorners {
                appendCrosshair(at: corner.position, radius: 0.085, color: (255, 244, 168, 255), to: &lines)
            }
            for opening in wallOpenings where opening.corners.count == 4 {
                let isSelectedOpening = isTargetSelected(.opening(opening.id))
                let baseColor: (UInt8, UInt8, UInt8, UInt8)
                let baseFill: (UInt8, UInt8, UInt8, UInt8)
                switch opening.openingClass {
                case .door:
                    baseColor = (255, 160, 56, 255)
                    baseFill = (255, 160, 56, isSelectedOpening ? 96 : 48)
                case .window:
                    baseColor = (64, 224, 240, 255)
                    baseFill = (64, 224, 240, isSelectedOpening ? 96 : 48)
                default:
                    baseColor = (255, 82, 148, 255)
                    baseFill = (255, 82, 148, isSelectedOpening ? 96 : 48)
                }
                let outlineColor: (UInt8, UInt8, UInt8, UInt8) = isSelectedOpening ? (255, 255, 210, 255) : baseColor
                appendQuadFill(opening.corners, color: baseFill, to: &triangles)
                appendQuadOutline(opening.corners, color: outlineColor, dashed: false, to: &lines)
                appendSegment(from: opening.corners[0], to: opening.corners[2], color: (outlineColor.0, outlineColor.1, outlineColor.2, isSelectedOpening ? 220 : 145), to: &lines)
                appendSegment(from: opening.corners[1], to: opening.corners[3], color: (outlineColor.0, outlineColor.1, outlineColor.2, isSelectedOpening ? 220 : 145), to: &lines)
            }

            // Phase C: MEP Cylinders (Pipe crimson / Conduit gold) & Rectangular Ducts (ice-blue)
            for run in mepRuns {
                let isSelectedRun = isTargetSelected(.mepRun(run.id))
                let color: (UInt8, UInt8, UInt8, UInt8) = if isSelectedRun {
                    (110, 255, 255, 255)
                } else {
                    switch run.semanticClass {
                    case .pipe: (242, 86, 86, 255)
                    case .conduit: (252, 214, 52, 255)
                    case .duct: (146, 220, 244, 255)
                    default: (200, 210, 225, 240)
                    }
                }
                appendSegment(from: run.start, to: run.end, color: (color.0, color.1, color.2, isSelectedRun ? 255 : 180), to: &lines)
                if run.kind == .cylinder {
                    appendCylinderWireframe(run, color: color, to: &lines)
                } else {
                    appendDuctWireframe(run, color: color, to: &lines)
                }
            }

            // Phase C: Wall / Slab Penetrations (vivid red-pink target ring + crosshair)
            for pen in penetrations {
                let isSelectedPen = isTargetSelected(.penetration(pen.id))
                let pColor: (UInt8, UInt8, UInt8, UInt8) = isSelectedPen ? (110, 255, 255, 255) : (255, 68, 140, 255)
                let r = max(0.055, pen.openingDiameterOrWidthMeters * 0.65)
                appendCircle(center: pen.position, normal: pen.hostNormal, radius: r, color: pColor, to: &lines)
                if isSelectedPen {
                    appendCircle(center: pen.position, normal: pen.hostNormal, radius: r * 1.4, color: (255, 255, 255, 240), to: &lines)
                }
                appendCrosshair(at: pen.position, radius: isSelectedPen ? 0.12 : 0.08, color: pColor, to: &lines)
            }

            // Classified BIM Groups — spatially snapped 1:1 to persisted frame or projected `group.bounds`
            if planarSelection == nil {
                let isIFCPreviewOnly = !showPointCloud
                for group in classifiedGroups {
                    guard let summary = group.planeSummary else { continue }
                    let isSelected = isTargetSelected(.group(group.id))
                    let quad = summary.worldQuadCorners(atNormalOffset: 0, fallbackBounds: group.bounds)
                    let c = group.semanticClass.rgbColor

                    if isSelected {
                        appendQuadFill(quad, color: (56, 208, 255, isIFCPreviewOnly ? 92 : 58), to: &triangles)
                        appendQuadOutline(quad, color: (72, 220, 255, 255), dashed: false, to: &lines)

                        // Normal arrow centered on selected plane
                        let center = (quad[0] + quad[2]) * 0.5
                        let n = simd_length(summary.normal) > 1e-5 ? simd_normalize(summary.normal) : SIMD3<Float>(0, 0, 1)
                        let frame = summary.resolvedLocalFrame(fallbackBounds: group.bounds)
                        let arrowLen = max(0.32, min(0.80, max(summary.widthMeters, summary.heightMeters) * 0.25))
                        let tip = center + n * arrowLen
                        let headBase = center + n * (arrowLen * 0.78)
                        let headR = arrowLen * 0.14
                        let arrowColor: (UInt8, UInt8, UInt8, UInt8) = (90, 255, 170, 255)
                        appendSegment(from: center, to: tip, color: arrowColor, to: &lines)
                        appendSegment(from: tip, to: headBase + frame.axisU * headR, color: arrowColor, to: &lines)
                        appendSegment(from: tip, to: headBase - frame.axisU * headR, color: arrowColor, to: &lines)
                        appendSegment(from: tip, to: headBase + frame.axisV * headR, color: arrowColor, to: &lines)
                        appendSegment(from: tip, to: headBase - frame.axisV * headR, color: arrowColor, to: &lines)
                    } else if isIFCPreviewOnly {
                        appendQuadFill(quad, color: (c.x, c.y, c.z, 68), to: &triangles)
                        appendQuadOutline(quad, color: (c.x, c.y, c.z, 235), dashed: false, to: &lines)
                    } else {
                        appendQuadOutline(quad, color: (c.x, c.y, c.z, 150), dashed: false, to: &lines)
                    }

                    // Extruded IFC solid prism along +normal for all planar classified groups
                    if isSelected || isIFCPreviewOnly {
                        let minOff: Float
                        let maxOff: Float
                        if group.semanticClass == .wall {
                            let thickness = group.bimProfile?.revitWall?.nominalThicknessMeters ?? SemanticClass.wall.defaultExtrusionThicknessMeters
                            let locationLine = group.bimProfile?.revitWall?.locationLine ?? .finishFaceInterior
                            (minOff, maxOff) = locationLine.extrusionOffsets(thicknessMeters: thickness)
                        } else {
                            let fallbackT = summary.depthThicknessMeters > 0.01 ? summary.depthThicknessMeters : group.semanticClass.defaultExtrusionThicknessMeters
                            let thickness = group.bimProfile?.slabCovering?.nominalThicknessMeters ?? fallbackT
                            minOff = 0
                            maxOff = max(0.02, thickness)
                        }
                        let qMin = summary.worldQuadCorners(atNormalOffset: minOff, fallbackBounds: group.bounds)
                        let qMax = summary.worldQuadCorners(atNormalOffset: maxOff, fallbackBounds: group.bounds)
                        let prismColor: (UInt8, UInt8, UInt8, UInt8) = isSelected ? (255, 198, 64, 225) : (c.x, c.y, c.z, 155)
                        if abs(minOff) > 0.005 {
                            appendQuadOutline(qMin, color: prismColor, dashed: !isIFCPreviewOnly, to: &lines)
                        }
                        if abs(maxOff) > 0.005 {
                            appendQuadOutline(qMax, color: prismColor, dashed: !isIFCPreviewOnly, to: &lines)
                        }
                        for i in 0 ..< 4 {
                            appendSegment(from: qMin[i], to: qMax[i], color: prismColor, to: &lines)
                        }
                    }
                }
            }
        }

        // Dual-Sensor Posed Keyframe Camera Frustums (soft white/cyan)
        for kf in keyframes {
            appendCameraFrustum(kf, color: (180, 242, 255, 220), to: &lines)
        }

        // Survey Control Point Beacons (vivid magenta/white vertical pole + diamond marker)
        for cp in controlPoints where cp.isEnabled {
            let p = cp.localARKit
            let beaconTop = p + SIMD3<Float>(0, 0.28, 0)
            let beaconColor: (UInt8, UInt8, UInt8, UInt8) = (255, 76, 220, 255)
            appendCrosshair(at: p, radius: 0.08, color: beaconColor, to: &lines)
            appendSegment(from: p, to: beaconTop, color: (255, 255, 255, 240), to: &lines)
            appendCrosshair(at: beaconTop, radius: 0.055, color: (255, 232, 72, 255), to: &lines)
        }

        // Holistic Scene Topology Graph dihedral & free silhouette edge overlay
        if showTopologyOverlay, let topology = sceneTopology {
            for edge in topology.edges {
                let color: (UInt8, UInt8, UInt8, UInt8) = switch edge.kind {
                case .concaveInterior:
                    (64, 232, 148, 235)
                case .convexExterior:
                    (255, 168, 48, 245)
                case .freeSilhouette:
                    (186, 134, 255, 225)
                }
                appendSegment(from: edge.start, to: edge.end, color: color, to: &lines)
                appendCrosshair(at: edge.start, radius: 0.035, color: color, to: &lines)
                appendCrosshair(at: edge.end, radius: 0.035, color: color, to: &lines)
            }
        }

        // True North compass pointer anchored along the floor grid edge (reflects IfcMapConversion rotation)
        if showFloorGrid {
            let rad = Float(trueNorthAzimuthDegrees * .pi / 180.0)
            // Project North is ARKit -Z; rotating clockwise by alpha puts True North at (-sin(a), 0, -cos(a))
            let northDir = SIMD3<Float>(-sin(rad), 0, -cos(rad))
            let eastDir = SIMD3<Float>(cos(rad), 0, -sin(rad))
            let compassOrigin = SIMD3<Float>(0, 0.02, 0)
            let tip = compassOrigin + northDir * 1.15
            let headBase = compassOrigin + northDir * 0.88
            let northColor: (UInt8, UInt8, UInt8, UInt8) = (56, 238, 178, 255)
            appendSegment(from: compassOrigin, to: tip, color: northColor, to: &lines)
            appendSegment(from: tip, to: headBase + eastDir * 0.14, color: northColor, to: &lines)
            appendSegment(from: tip, to: headBase - eastDir * 0.14, color: northColor, to: &lines)
        }

        if let plane = planarSelection {
            // Color-coded crosshairs showing which picks formed CP (cyan), AP1/2 (amber), and AP3/4 (magenta)
            for pt in plane.innerPickedPoints {
                appendCrosshair(at: pt, radius: 0.06, color: (64, 240, 255, 255), to: &lines)
            }
            for pt in plane.primaryAuxPickedPoints {
                appendCrosshair(at: pt, radius: 0.065, color: (255, 196, 48, 255), to: &lines)
            }
            for pt in plane.secondaryAuxPickedPoints {
                appendCrosshair(at: pt, radius: 0.065, color: (244, 92, 198, 255), to: &lines)
            }
            appendPlanarSelectionVisuals(plane, visibility: planeVisibility, lines: &lines, triangles: &triangles)
        } else {
            for seed in planarSeedPicks {
                appendCrosshair(at: seed, radius: 0.055, color: (56, 240, 255, 255), to: &lines)
            }
        }

        overlayLineVertexCount = lines.count
        if lines.isEmpty {
            overlayLineBuffer = nil
        } else {
            let byteCount = lines.count * MemoryLayout<LineVertex>.stride
            overlayLineBuffer = lines.withUnsafeBytes { raw in
                device.makeBuffer(bytes: raw.baseAddress!, length: byteCount, options: .storageModeShared)
            }
        }

        planeTriangleVertexCount = triangles.count
        if triangles.isEmpty {
            planeTriangleBuffer = nil
        } else {
            let byteCount = triangles.count * MemoryLayout<LineVertex>.stride
            planeTriangleBuffer = triangles.withUnsafeBytes { raw in
                device.makeBuffer(bytes: raw.baseAddress!, length: byteCount, options: .storageModeShared)
            }
        }
    }

    public func notifyCameraChanged() {
        onCameraChanged?(camera, viewportSize)
    }

    private func isTargetSelected(_ target: SelectableBIMTarget) -> Bool {
        selectedBIMTarget == target || multiSelectedBIMTargets.contains(target)
    }

    private func appendPlanarSelectionVisuals(
        _ plane: PlanarSelectionModel,
        visibility: PlaneLayerVisibility,
        lines: inout [LineVertex],
        triangles: inout [LineVertex]
    ) {
        // 1. Secondary Auxiliary Planes (AP3 / AP4 — Magenta, 7-point mode)
        if visibility.showSecondaryAP, let ap3 = plane.ap3Offset, let ap4 = plane.ap4Offset {
            let q3 = plane.quadCorners(atOffset: ap3)
            let q4 = plane.quadCorners(atOffset: ap4)
            appendQuadFill(q3, color: (244, 72, 188, 28), to: &triangles)
            appendQuadFill(q4, color: (244, 72, 188, 28), to: &triangles)
            appendQuadOutline(q3, color: (244, 92, 198, 210), dashed: true, to: &lines)
            appendQuadOutline(q4, color: (244, 92, 198, 210), dashed: true, to: &lines)
            for i in 0 ..< 4 {
                appendSegment(from: q3[i], to: q4[i], color: (244, 92, 198, 120), to: &lines)
            }
        }

        // 2. Primary Auxiliary Planes (AP1 / AP2 — Amber)
        if visibility.showPrimaryAP, plane.coreThicknessMeters > 1e-4 {
            let q1 = plane.quadCorners(atOffset: plane.ap1Offset)
            let q2 = plane.quadCorners(atOffset: plane.ap2Offset)
            appendQuadFill(q1, color: (255, 184, 28, 38), to: &triangles)
            appendQuadFill(q2, color: (255, 184, 28, 38), to: &triangles)
            appendQuadOutline(q1, color: (255, 196, 48, 235), dashed: false, to: &lines)
            appendQuadOutline(q2, color: (255, 196, 48, 235), dashed: false, to: &lines)
            for i in 0 ..< 4 {
                appendSegment(from: q1[i], to: q2[i], color: (255, 196, 48, 175), to: &lines)
            }
        }

        // 3. Central Plane (CP — Cyan)
        if visibility.showCP {
            let qCP = plane.quadCorners(atOffset: 0)
            appendQuadFill(qCP, color: (40, 224, 255, 52), to: &triangles)
            appendQuadOutline(qCP, color: (64, 236, 255, 255), dashed: false, to: &lines)
            // Subtle center axes on CP showing Left-Right (U) and Bottom-Top (V)
            let midL = (qCP[0] + qCP[3]) * 0.5
            let midR = (qCP[1] + qCP[2]) * 0.5
            let midB = (qCP[0] + qCP[1]) * 0.5
            let midT = (qCP[3] + qCP[2]) * 0.5
            appendSegment(from: midL, to: midR, color: (64, 236, 255, 120), to: &lines)
            appendSegment(from: midB, to: midT, color: (64, 236, 255, 120), to: &lines)
        }

        // 4. Plane Normal Arrow starting at center of CP
        if visibility.showNormal {
            let midU = (plane.minU + plane.maxU) * 0.5
            let midV = (plane.minV + plane.maxV) * 0.5
            let center = plane.origin + plane.axisU * midU + plane.axisV * midV
            let arrowLen = max(0.35, min(0.85, max(plane.widthMeters, plane.heightMeters) * 0.28))
            let tip = center + plane.normal * arrowLen
            let headBase = center + plane.normal * (arrowLen * 0.78)
            let headRadius = arrowLen * 0.14
            let arrowColor: (UInt8, UInt8, UInt8, UInt8) = (90, 255, 170, 255)
            appendSegment(from: center, to: tip, color: arrowColor, to: &lines)
            appendSegment(from: tip, to: headBase + plane.axisU * headRadius, color: arrowColor, to: &lines)
            appendSegment(from: tip, to: headBase - plane.axisU * headRadius, color: arrowColor, to: &lines)
            appendSegment(from: tip, to: headBase + plane.axisV * headRadius, color: arrowColor, to: &lines)
            appendSegment(from: tip, to: headBase - plane.axisV * headRadius, color: arrowColor, to: &lines)
        }

        // 5. Live IFC Solid Extrusion Preview Prism along +Normal
        if visibility.showExtrusionPreview, previewExtrusionThicknessMeters > 0.005 {
            let (minOff, maxOff): (Float, Float) = previewSemanticClass == .wall
                ? previewLocationLine.extrusionOffsets(thicknessMeters: previewExtrusionThicknessMeters)
                : (0, previewExtrusionThicknessMeters)
            let qStart = plane.quadCorners(atOffset: minOff)
            let qEnd = plane.quadCorners(atOffset: maxOff)
            let edgeColor: (UInt8, UInt8, UInt8, UInt8) = (72, 245, 168, 225)
            let fillColor: (UInt8, UInt8, UInt8, UInt8) = (56, 225, 152, 34)
            appendQuadFill(qEnd, color: fillColor, to: &triangles)
            appendQuadOutline(qEnd, color: edgeColor, dashed: false, to: &lines)
            if abs(minOff) > 0.005 {
                appendQuadOutline(qStart, color: edgeColor, dashed: true, to: &lines)
            }
            for i in 0 ..< 4 {
                let next = (i + 1) % 4
                let sideQuad = [qStart[i], qStart[next], qEnd[next], qEnd[i]]
                appendQuadFill(sideQuad, color: fillColor, to: &triangles)
                appendSegment(from: qStart[i], to: qEnd[i], color: edgeColor, to: &lines)
            }
        }
    }

    private func appendQuadFill(
        _ q: [SIMD3<Float>],
        color: (UInt8, UInt8, UInt8, UInt8),
        to triangles: inout [LineVertex]
    ) {
        guard q.count == 4 else { return }
        func vert(_ p: SIMD3<Float>) -> LineVertex {
            LineVertex(x: p.x, y: p.y, z: p.z, r: color.0, g: color.1, b: color.2, a: color.3)
        }
        // Two triangles (front & back rendered since culling is disabled by default)
        triangles.append(vert(q[0]))
        triangles.append(vert(q[1]))
        triangles.append(vert(q[2]))
        triangles.append(vert(q[0]))
        triangles.append(vert(q[2]))
        triangles.append(vert(q[3]))
    }

    private func appendQuadOutline(
        _ q: [SIMD3<Float>],
        color: (UInt8, UInt8, UInt8, UInt8),
        dashed: Bool,
        to lines: inout [LineVertex]
    ) {
        guard q.count == 4 else { return }
        let edges = [(q[0], q[1]), (q[1], q[2]), (q[2], q[3]), (q[3], q[0])]
        for (a, b) in edges {
            if !dashed {
                appendSegment(from: a, to: b, color: color, to: &lines)
            } else {
                let segments = 12
                for i in 0 ..< segments where i % 2 == 0 {
                    let t0 = Float(i) / Float(segments)
                    let t1 = Float(i + 1) / Float(segments)
                    let p0 = a + (b - a) * t0
                    let p1 = a + (b - a) * t1
                    appendSegment(from: p0, to: p1, color: color, to: &lines)
                }
            }
        }
    }

    private func buildFloorGrid() {
        var lines: [LineVertex] = []
        let halfExtent = 5
        let y: Float = -0.01
        for i in -halfExtent ... halfExtent {
            let f = Float(i)
            let isAxis = i == 0
            let c: (UInt8, UInt8, UInt8, UInt8) = isAxis ? (110, 125, 150, 130) : (75, 85, 102, 70)
            appendSegment(from: SIMD3<Float>(f, y, Float(-halfExtent)), to: SIMD3<Float>(f, y, Float(halfExtent)), color: c, to: &lines)
            appendSegment(from: SIMD3<Float>(Float(-halfExtent), y, f), to: SIMD3<Float>(Float(halfExtent), y, f), color: c, to: &lines)
        }
        appendSegment(from: SIMD3<Float>(0, 0, 0), to: SIMD3<Float>(0.5, 0, 0), color: (255, 70, 70, 220), to: &lines)
        appendSegment(from: SIMD3<Float>(0, 0, 0), to: SIMD3<Float>(0, 0.5, 0), color: (70, 235, 95, 220), to: &lines)
        appendSegment(from: SIMD3<Float>(0, 0, 0), to: SIMD3<Float>(0, 0, 0.5), color: (70, 155, 255, 220), to: &lines)

        gridVertexCount = lines.count
        let byteCount = lines.count * MemoryLayout<LineVertex>.stride
        gridBuffer = lines.withUnsafeBytes { raw in
            device.makeBuffer(bytes: raw.baseAddress!, length: byteCount, options: .storageModeShared)
        }
    }

    private func appendSegment(
        from a: SIMD3<Float>,
        to b: SIMD3<Float>,
        color: (UInt8, UInt8, UInt8, UInt8),
        to lines: inout [LineVertex]
    ) {
        lines.append(LineVertex(x: a.x, y: a.y, z: a.z, r: color.0, g: color.1, b: color.2, a: color.3))
        lines.append(LineVertex(x: b.x, y: b.y, z: b.z, r: color.0, g: color.1, b: color.2, a: color.3))
    }

    private func appendCrosshair(
        at p: SIMD3<Float>,
        radius r: Float,
        color: (UInt8, UInt8, UInt8, UInt8),
        to lines: inout [LineVertex]
    ) {
        appendSegment(from: p - SIMD3<Float>(r, 0, 0), to: p + SIMD3<Float>(r, 0, 0), color: color, to: &lines)
        appendSegment(from: p - SIMD3<Float>(0, r, 0), to: p + SIMD3<Float>(0, r, 0), color: color, to: &lines)
        appendSegment(from: p - SIMD3<Float>(0, 0, r), to: p + SIMD3<Float>(0, 0, r), color: color, to: &lines)
    }

    private func appendCircle(
        center: SIMD3<Float>,
        normal: SIMD3<Float>,
        radius: Float,
        color: (UInt8, UInt8, UInt8, UInt8),
        to lines: inout [LineVertex]
    ) {
        let segments = 16
        let n = simd_normalize(normal)
        let ref = abs(n.y) < 0.85 ? SIMD3<Float>(0, 1, 0) : SIMD3<Float>(1, 0, 0)
        let u = simd_normalize(simd_cross(n, ref))
        let v = simd_normalize(simd_cross(n, u))
        for i in 0 ..< segments {
            let a0 = (Float(i) / Float(segments)) * (.pi * 2)
            let a1 = (Float(i + 1) / Float(segments)) * (.pi * 2)
            let p0 = center + (u * cos(a0) + v * sin(a0)) * radius
            let p1 = center + (u * cos(a1) + v * sin(a1)) * radius
            appendSegment(from: p0, to: p1, color: color, to: &lines)
        }
    }

    private func appendCylinderWireframe(
        _ run: MEPRunPrimitive3D,
        color: (UInt8, UInt8, UInt8, UInt8),
        to lines: inout [LineVertex]
    ) {
        let axis = run.axis
        let r = max(0.015, run.radiusMeters)
        let ref = abs(axis.y) < 0.85 ? SIMD3<Float>(0, 1, 0) : SIMD3<Float>(1, 0, 0)
        let u = simd_normalize(simd_cross(axis, ref))
        let v = simd_normalize(simd_cross(axis, u))
        appendCircle(center: run.start, normal: axis, radius: r, color: color, to: &lines)
        appendCircle(center: run.end, normal: axis, radius: r, color: color, to: &lines)
        for k in 0 ..< 4 {
            let ang = Float(k) * (.pi * 0.5)
            let offset = (u * cos(ang) + v * sin(ang)) * r
            appendSegment(from: run.start + offset, to: run.end + offset, color: color, to: &lines)
        }
    }

    private func appendDuctWireframe(
        _ run: MEPRunPrimitive3D,
        color: (UInt8, UInt8, UInt8, UInt8),
        to lines: inout [LineVertex]
    ) {
        let axis = run.axis
        let worldUp = SIMD3<Float>(0, 1, 0)
        let u = abs(simd_dot(axis, worldUp)) < 0.85 ? simd_normalize(simd_cross(axis, worldUp)) : SIMD3<Float>(1, 0, 0)
        let v = abs(simd_dot(axis, worldUp)) < 0.85 ? simd_normalize(simd_cross(u, axis)) : SIMD3<Float>(0, 0, 1)
        let hw = run.widthMeters * 0.5
        let hh = run.heightMeters * 0.5
        let cornersOffset: [SIMD3<Float>] = [
            -u * hw - v * hh,
            u * hw - v * hh,
            u * hw + v * hh,
            -u * hw + v * hh,
        ]
        let s = cornersOffset.map { run.start + $0 }
        let e = cornersOffset.map { run.end + $0 }
        appendQuadOutline(s, color: color, dashed: false, to: &lines)
        appendQuadOutline(e, color: color, dashed: false, to: &lines)
        for i in 0 ..< 4 {
            appendSegment(from: s[i], to: e[i], color: color, to: &lines)
        }
    }

    private func appendCameraFrustum(
        _ kf: PosedKeyframe,
        color: (UInt8, UInt8, UInt8, UInt8),
        to lines: inout [LineVertex]
    ) {
        let pos = kf.cameraPosition
        let fwd = kf.cameraForward
        let up = kf.cameraUp
        let right = simd_normalize(simd_cross(fwd, up))
        let correctedUp = simd_normalize(simd_cross(right, fwd))
        let depth: Float = 0.22
        let hw: Float = 0.14
        let hh: Float = 0.10
        let center = pos + fwd * depth
        let c0 = center - right * hw - correctedUp * hh
        let c1 = center + right * hw - correctedUp * hh
        let c2 = center + right * hw + correctedUp * hh
        let c3 = center - right * hw + correctedUp * hh
        appendQuadOutline([c0, c1, c2, c3], color: color, dashed: false, to: &lines)
        for c in [c0, c1, c2, c3] {
            appendSegment(from: pos, to: c, color: color, to: &lines)
        }
    }

    private func appendBoxWireframe(
        _ box: BoundingBox3D,
        color: (UInt8, UInt8, UInt8, UInt8),
        to lines: inout [LineVertex]
    ) {
        let c000 = SIMD3<Float>(box.minX, box.minY, box.minZ)
        let c100 = SIMD3<Float>(box.maxX, box.minY, box.minZ)
        let c010 = SIMD3<Float>(box.minX, box.maxY, box.minZ)
        let c110 = SIMD3<Float>(box.maxX, box.maxY, box.minZ)
        let c001 = SIMD3<Float>(box.minX, box.minY, box.maxZ)
        let c101 = SIMD3<Float>(box.maxX, box.minY, box.maxZ)
        let c011 = SIMD3<Float>(box.minX, box.maxY, box.maxZ)
        let c111 = SIMD3<Float>(box.maxX, box.maxY, box.maxZ)

        let edges: [(SIMD3<Float>, SIMD3<Float>)] = [
            (c000, c100), (c100, c110), (c110, c010), (c010, c000),
            (c001, c101), (c101, c111), (c111, c011), (c011, c001),
            (c000, c001), (c100, c101), (c110, c111), (c010, c011),
        ]
        for (a, b) in edges {
            appendSegment(from: a, to: b, color: color, to: &lines)
        }
    }

    public func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {
        viewportSize = view.bounds.size
        notifyCameraChanged()
    }

    public func draw(in view: MTKView) {
        viewportSize = view.bounds.size
        view.clearColor = transparentBackground
            ? MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
            : MTLClearColor(red: 0.07, green: 0.08, blue: 0.11, alpha: 1.0)
        guard let drawable = view.currentDrawable,
              let passDesc = view.currentRenderPassDescriptor,
              let commandBuffer = commandQueue.makeCommandBuffer(),
              let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: passDesc) else {
            return
        }

        let aspect = Float(max(view.drawableSize.width, 1) / max(view.drawableSize.height, 1))
        let cropMinVec = cropPreviewBox.map { SIMD4<Float>($0.minX, $0.minY, $0.minZ, 1) } ?? .zero
        let cropMaxVec = cropPreviewBox.map { SIMD4<Float>($0.maxX, $0.maxY, $0.maxZ, 1) } ?? .zero
        let vpMatrix = externalViewProjectionMatrix ?? camera.viewProjectionMatrix(aspect: aspect)

        var uniforms = PointUniforms(
            viewProjectionMatrix: vpMatrix,
            pointSize: pointSize,
            minElevation: bounds.minY,
            maxElevation: max(bounds.maxY, bounds.minY + 0.1),
            colorMode: colorMode.rawValue,
            minConfidence: UInt32(minConfidence.rawValue),
            cropEnabled: cropPreviewBox == nil ? 0 : 1,
            hasFlagsBuffer: flagsBuffer == nil ? 0 : 1,
            hasDeviationBuffer: deviationBuffer == nil ? 0 : 1,
            cropMin: cropMinVec,
            cropMax: cropMaxVec
        )

        encoder.setDepthStencilState(depthState)

        if showFloorGrid, let gridBuffer, gridVertexCount > 0 {
            encoder.setRenderPipelineState(linePipeline)
            encoder.setVertexBuffer(gridBuffer, offset: 0, index: 0)
            encoder.setVertexBytes(&uniforms, length: MemoryLayout<PointUniforms>.stride, index: 1)
            encoder.drawPrimitives(type: .line, vertexStart: 0, vertexCount: gridVertexCount)
        }

        if meshDisplayMode != .hidden,
           let meshVertexBuffer,
           let meshIndexBuffer,
           meshIndexCount >= 3 {
            let useTex = (meshDisplayMode == .textured && meshHasUV && meshTexture != nil)
            var meshUniforms = MeshUniforms(
                viewProjectionMatrix: vpMatrix,
                minElevation: bounds.minY,
                maxElevation: max(bounds.maxY, bounds.minY + 0.1),
                useTexture: useTex ? 1 : 0,
                isWireframe: meshDisplayMode == .wireframe ? 1 : 0
            )
            encoder.setRenderPipelineState(meshPipeline)
            encoder.setTriangleFillMode(meshDisplayMode == .wireframe ? .lines : .fill)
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

        if showPointCloud, let pointBuffer, pointCount > 0 {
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

        // Translucent selection planes rendered last with depth-test on & depth-write off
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
