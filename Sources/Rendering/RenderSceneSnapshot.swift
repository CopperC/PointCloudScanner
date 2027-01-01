import CoreGraphics
import Foundation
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

/// Immutable value-type scene snapshot bridging SwiftUI state (`ScanViewerView` / `LiveCaptureView`)
/// across `MetalPointCloudView` into `PointCloudRenderer` without wide property fan-out.
public struct RenderSceneSnapshot: Sendable {
    public var points: [PointVertex]
    public var livePatchBatch: LivePointPatchBatch?
    public var pointLabels: [UInt8]
    public var pointDeviations: [UInt8]
    public var scanRevision: UUID
    public var colorMode: PointColorMode
    public var pointSize: Float
    public var minConfidence: ConfidenceLevel
    public var showFloorGrid: Bool
    public var showPointCloud: Bool
    public var showBIMObjects: Bool
    public var cropPreviewBox: BoundingBox3D?
    public var measurements: [Measurement3D]
    public var pendingMeasurementStart: SIMD3<Float>?
    public var planarSelection: PlanarSelectionModel?
    public var planarSeedPicks: [SIMD3<Float>]
    public var planeVisibility: PlaneLayerVisibility
    public var previewExtrusionThicknessMeters: Float
    public var previewSemanticClass: SemanticClass
    public var previewLocationLine: RevitWallLocationLine
    public var previewHighlightIndices: [Int]
    public var structuralEdges: [StructuralEdge3D]
    public var structuralCorners: [StructuralCorner3D]
    public var wallOpenings: [WallOpening3D]
    public var mepRuns: [MEPRunPrimitive3D]
    public var penetrations: [Penetration3D]
    public var keyframes: [PosedKeyframe]
    public var controlPoints: [SurveyControlPoint]
    public var trueNorthAzimuthDegrees: Double
    public var sceneTopology: SceneTopologyGraph?
    public var showTopologyOverlay: Bool
    public var reconstructedMesh: ReconstructedMesh?
    public var meshTextureJPEG: Data?
    public var meshRevision: UUID
    public var meshDisplayMode: MeshDisplayMode
    public var classifiedGroups: [PointGroup]
    public var groupIndices: [UInt16]
    public var selectedBIMTarget: SelectableBIMTarget?
    public var multiSelectedBIMTargets: Set<SelectableBIMTarget>
    public var externalViewProjectionMatrix: simd_float4x4?
    public var transparentBackground: Bool
    public var isPickingPoint: Bool
    public var fitTrigger: Int

    public var selectedGroupID: UUID? {
        if case let .group(id) = selectedBIMTarget { return id }
        return nil
    }

    public init(
        points: [PointVertex] = [],
        livePatchBatch: LivePointPatchBatch? = nil,
        pointLabels: [UInt8] = [],
        pointDeviations: [UInt8] = [],
        scanRevision: UUID = UUID(),
        colorMode: PointColorMode = .rgb,
        pointSize: Float = 5.5,
        minConfidence: ConfidenceLevel = .low,
        showFloorGrid: Bool = true,
        showPointCloud: Bool = true,
        showBIMObjects: Bool = true,
        cropPreviewBox: BoundingBox3D? = nil,
        measurements: [Measurement3D] = [],
        pendingMeasurementStart: SIMD3<Float>? = nil,
        planarSelection: PlanarSelectionModel? = nil,
        planarSeedPicks: [SIMD3<Float>] = [],
        planeVisibility: PlaneLayerVisibility = PlaneLayerVisibility(),
        previewExtrusionThicknessMeters: Float = 0.2032,
        previewSemanticClass: SemanticClass = .wall,
        previewLocationLine: RevitWallLocationLine = .finishFaceInterior,
        previewHighlightIndices: [Int] = [],
        structuralEdges: [StructuralEdge3D] = [],
        structuralCorners: [StructuralCorner3D] = [],
        wallOpenings: [WallOpening3D] = [],
        mepRuns: [MEPRunPrimitive3D] = [],
        penetrations: [Penetration3D] = [],
        keyframes: [PosedKeyframe] = [],
        controlPoints: [SurveyControlPoint] = [],
        trueNorthAzimuthDegrees: Double = 0,
        sceneTopology: SceneTopologyGraph? = nil,
        showTopologyOverlay: Bool = false,
        reconstructedMesh: ReconstructedMesh? = nil,
        meshTextureJPEG: Data? = nil,
        meshRevision: UUID = UUID(),
        meshDisplayMode: MeshDisplayMode = .hidden,
        classifiedGroups: [PointGroup] = [],
        groupIndices: [UInt16] = [],
        selectedBIMTarget: SelectableBIMTarget? = nil,
        multiSelectedBIMTargets: Set<SelectableBIMTarget> = [],
        externalViewProjectionMatrix: simd_float4x4? = nil,
        transparentBackground: Bool = false,
        isPickingPoint: Bool = false,
        fitTrigger: Int = 0
    ) {
        self.points = points
        self.livePatchBatch = livePatchBatch
        self.pointLabels = pointLabels
        self.pointDeviations = pointDeviations
        self.scanRevision = scanRevision
        self.colorMode = colorMode
        self.pointSize = pointSize
        self.minConfidence = minConfidence
        self.showFloorGrid = showFloorGrid
        self.showPointCloud = showPointCloud
        self.showBIMObjects = showBIMObjects
        self.cropPreviewBox = cropPreviewBox
        self.measurements = measurements
        self.pendingMeasurementStart = pendingMeasurementStart
        self.planarSelection = planarSelection
        self.planarSeedPicks = planarSeedPicks
        self.planeVisibility = planeVisibility
        self.previewExtrusionThicknessMeters = previewExtrusionThicknessMeters
        self.previewSemanticClass = previewSemanticClass
        self.previewLocationLine = previewLocationLine
        self.previewHighlightIndices = previewHighlightIndices
        self.structuralEdges = structuralEdges
        self.structuralCorners = structuralCorners
        self.wallOpenings = wallOpenings
        self.mepRuns = mepRuns
        self.penetrations = penetrations
        self.keyframes = keyframes
        self.controlPoints = controlPoints
        self.trueNorthAzimuthDegrees = trueNorthAzimuthDegrees
        self.sceneTopology = sceneTopology
        self.showTopologyOverlay = showTopologyOverlay
        self.reconstructedMesh = reconstructedMesh
        self.meshTextureJPEG = meshTextureJPEG
        self.meshRevision = meshRevision
        self.meshDisplayMode = meshDisplayMode
        self.classifiedGroups = classifiedGroups
        self.groupIndices = groupIndices
        self.selectedBIMTarget = selectedBIMTarget
        self.multiSelectedBIMTargets = multiSelectedBIMTargets
        self.externalViewProjectionMatrix = externalViewProjectionMatrix
        self.transparentBackground = transparentBackground
        self.isPickingPoint = isPickingPoint
        self.fitTrigger = fitTrigger
    }

    public func isTargetSelected(_ target: SelectableBIMTarget) -> Bool {
        selectedBIMTarget == target || multiSelectedBIMTargets.contains(target)
    }
}

/// Callbacks emitted by `MetalPointCloudView` interactions and camera updates.
public struct MetalViewportCallbacks {
    public var onTapPoint: (SIMD3<Float>) -> Void
    public var onTapGroup: ((PointGroup?) -> Void)?
    public var onTapBIMTarget: ((SelectableBIMTarget?) -> Void)?
    public var onProjectionUpdate: ([UUID: CGPoint]) -> Void
    public var onCameraEyeChanged: ((SIMD3<Float>) -> Void)?

    public init(
        onTapPoint: @escaping (SIMD3<Float>) -> Void = { _ in },
        onTapGroup: ((PointGroup?) -> Void)? = nil,
        onTapBIMTarget: ((SelectableBIMTarget?) -> Void)? = nil,
        onProjectionUpdate: @escaping ([UUID: CGPoint]) -> Void = { _ in },
        onCameraEyeChanged: ((SIMD3<Float>) -> Void)? = nil
    ) {
        self.onTapPoint = onTapPoint
        self.onTapGroup = onTapGroup
        self.onTapBIMTarget = onTapBIMTarget
        self.onProjectionUpdate = onProjectionUpdate
        self.onCameraEyeChanged = onCameraEyeChanged
    }
}
