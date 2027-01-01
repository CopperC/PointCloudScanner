import MetalKit
import SwiftUI
import UIKit

public struct MetalPointCloudView: UIViewRepresentable {
    public let points: [PointVertex]
    public let livePatchBatch: LivePointPatchBatch?
    public let pointLabels: [UInt8]
    public let pointDeviations: [UInt8]
    public let scanRevision: UUID
    public let colorMode: PointColorMode
    public let pointSize: Float
    public let minConfidence: ConfidenceLevel
    public let showFloorGrid: Bool
    public let showPointCloud: Bool
    public let showBIMObjects: Bool
    public let cropPreviewBox: BoundingBox3D?
    public let measurements: [Measurement3D]
    public let pendingMeasurementStart: SIMD3<Float>?
    public let planarSelection: PlanarSelectionModel?
    public let planarSeedPicks: [SIMD3<Float>]
    public let planeVisibility: PlaneLayerVisibility
    public let previewExtrusionThicknessMeters: Float
    public let previewSemanticClass: SemanticClass
    public let previewLocationLine: RevitWallLocationLine
    public let previewHighlightIndices: [Int]
    public let structuralEdges: [StructuralEdge3D]
    public let structuralCorners: [StructuralCorner3D]
    public let wallOpenings: [WallOpening3D]
    public let mepRuns: [MEPRunPrimitive3D]
    public let penetrations: [Penetration3D]
    public let keyframes: [PosedKeyframe]
    public let controlPoints: [SurveyControlPoint]
    public let trueNorthAzimuthDegrees: Double
    public let sceneTopology: SceneTopologyGraph?
    public let showTopologyOverlay: Bool
    public let reconstructedMesh: ReconstructedMesh?
    public let meshTextureJPEG: Data?
    public let meshRevision: UUID
    public let meshDisplayMode: MeshDisplayMode
    public let classifiedGroups: [PointGroup]
    public let groupIndices: [UInt16]
    public let selectedBIMTarget: SelectableBIMTarget?
    public let multiSelectedBIMTargets: Set<SelectableBIMTarget>
    public let selectedGroupID: UUID?
    public let externalViewProjectionMatrix: simd_float4x4?
    public let transparentBackground: Bool
    public let isPickingPoint: Bool
    public let fitTrigger: Int
    public let onTapPoint: (SIMD3<Float>) -> Void
    public let onTapGroup: ((PointGroup?) -> Void)?
    public let onTapBIMTarget: ((SelectableBIMTarget?) -> Void)?
    public let onProjectionUpdate: ([UUID: CGPoint]) -> Void
    public let onCameraEyeChanged: ((SIMD3<Float>) -> Void)?

    public init(
        points: [PointVertex],
        livePatchBatch: LivePointPatchBatch? = nil,
        pointLabels: [UInt8] = [],
        pointDeviations: [UInt8] = [],
        scanRevision: UUID,
        colorMode: PointColorMode,
        pointSize: Float,
        minConfidence: ConfidenceLevel,
        showFloorGrid: Bool,
        showPointCloud: Bool = true,
        showBIMObjects: Bool = true,
        cropPreviewBox: BoundingBox3D?,
        measurements: [Measurement3D],
        pendingMeasurementStart: SIMD3<Float>?,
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
        selectedGroupID: UUID? = nil,
        externalViewProjectionMatrix: simd_float4x4? = nil,
        transparentBackground: Bool = false,
        isPickingPoint: Bool,
        fitTrigger: Int,
        onTapPoint: @escaping (SIMD3<Float>) -> Void,
        onTapGroup: ((PointGroup?) -> Void)? = nil,
        onTapBIMTarget: ((SelectableBIMTarget?) -> Void)? = nil,
        onProjectionUpdate: @escaping ([UUID: CGPoint]) -> Void,
        onCameraEyeChanged: ((SIMD3<Float>) -> Void)? = nil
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
        self.selectedBIMTarget = selectedBIMTarget ?? selectedGroupID.map { .group($0) }
        self.multiSelectedBIMTargets = multiSelectedBIMTargets
        self.selectedGroupID = selectedGroupID
        self.externalViewProjectionMatrix = externalViewProjectionMatrix
        self.transparentBackground = transparentBackground
        self.isPickingPoint = isPickingPoint
        self.fitTrigger = fitTrigger
        self.onTapPoint = onTapPoint
        self.onTapGroup = onTapGroup
        self.onTapBIMTarget = onTapBIMTarget
        self.onProjectionUpdate = onProjectionUpdate
        self.onCameraEyeChanged = onCameraEyeChanged
    }

    public func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    public func makeUIView(context: Context) -> MTKView {
        let mtkView = MTKView()
        mtkView.preferredFramesPerSecond = 60
        mtkView.enableSetNeedsDisplay = false
        mtkView.isPaused = false

        let renderer = PointCloudRenderer(mtkView: mtkView)
        context.coordinator.renderer = renderer
        context.coordinator.mtkView = mtkView

        renderer?.onCameraChanged = { [weak coordinator = context.coordinator] camera, size in
            coordinator?.publishMeasurementProjections(camera: camera, viewportSize: size)
        }

        let orbitPan = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleOrbit(_:)))
        orbitPan.minimumNumberOfTouches = 1
        orbitPan.maximumNumberOfTouches = 1
        mtkView.addGestureRecognizer(orbitPan)

        let translatePan = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleTranslate(_:)))
        translatePan.minimumNumberOfTouches = 2
        translatePan.maximumNumberOfTouches = 2
        mtkView.addGestureRecognizer(translatePan)

        let pinch = UIPinchGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handlePinch(_:)))
        mtkView.addGestureRecognizer(pinch)

        // iPadOS Magic Keyboard trackpad & mouse scroll-wheel zoom
        let scrollZoom = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleScrollZoom(_:)))
        scrollZoom.allowedScrollTypesMask = .continuous
        scrollZoom.minimumNumberOfTouches = 0
        scrollZoom.maximumNumberOfTouches = 0
        mtkView.addGestureRecognizer(scrollZoom)

        let doubleTap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleDoubleTap(_:)))
        doubleTap.numberOfTapsRequired = 2
        mtkView.addGestureRecognizer(doubleTap)

        let singleTap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleSingleTap(_:)))
        singleTap.numberOfTapsRequired = 1
        singleTap.require(toFail: doubleTap)
        mtkView.addGestureRecognizer(singleTap)

        return mtkView
    }

    public func updateUIView(_ uiView: MTKView, context: Context) {
        let coordinator = context.coordinator
        coordinator.parent = self
        guard let renderer = coordinator.renderer else { return }

        if let batch = livePatchBatch {
            if coordinator.lastScanRevision != scanRevision {
                coordinator.lastScanRevision = scanRevision
                if batch.totalCount == 0 {
                    renderer.updatePoints([], fitCamera: false)
                }
            }
            if coordinator.lastPatchRevision != batch.revision {
                coordinator.lastPatchRevision = batch.revision
                renderer.applyIncrementalPatches(batch)
            }
        } else if coordinator.lastScanRevision != scanRevision {
            coordinator.lastScanRevision = scanRevision
            renderer.updatePoints(points, fitCamera: true)
        }

        if coordinator.lastFitTrigger != fitTrigger {
            coordinator.lastFitTrigger = fitTrigger
            if !points.isEmpty {
                renderer.camera.fit(bounds: renderer.bounds)
                renderer.notifyCameraChanged()
            }
        }

        uiView.isOpaque = !transparentBackground
        uiView.backgroundColor = transparentBackground ? .clear : UIColor(red: 0.07, green: 0.08, blue: 0.11, alpha: 1.0)
        renderer.externalViewProjectionMatrix = externalViewProjectionMatrix
        renderer.transparentBackground = transparentBackground
        renderer.colorMode = colorMode
        renderer.pointSize = pointSize
        renderer.minConfidence = minConfidence
        renderer.showFloorGrid = showFloorGrid
        renderer.showPointCloud = showPointCloud
        renderer.showBIMObjects = showBIMObjects
        renderer.cropPreviewBox = cropPreviewBox
        renderer.measurements = measurements
        renderer.pendingMeasurementStart = pendingMeasurementStart
        renderer.planarSelection = planarSelection
        renderer.planarSeedPicks = planarSeedPicks
        renderer.planeVisibility = planeVisibility
        renderer.previewExtrusionThicknessMeters = previewExtrusionThicknessMeters
        renderer.previewSemanticClass = previewSemanticClass
        renderer.previewLocationLine = previewLocationLine
        renderer.previewHighlightIndices = previewHighlightIndices
        renderer.structuralEdges = structuralEdges
        renderer.structuralCorners = structuralCorners
        renderer.wallOpenings = wallOpenings
        renderer.mepRuns = mepRuns
        renderer.penetrations = penetrations
        renderer.keyframes = keyframes
        renderer.controlPoints = controlPoints
        renderer.trueNorthAzimuthDegrees = trueNorthAzimuthDegrees
        renderer.sceneTopology = sceneTopology
        renderer.showTopologyOverlay = showTopologyOverlay
        renderer.meshDisplayMode = meshDisplayMode
        if coordinator.lastMeshRevision != meshRevision {
            coordinator.lastMeshRevision = meshRevision
            renderer.updateMesh(reconstructedMesh, textureJPEG: meshTextureJPEG)
        }
        renderer.classifiedGroups = classifiedGroups
        renderer.groupIndices = groupIndices
        renderer.selectedBIMTarget = selectedBIMTarget ?? selectedGroupID.map { .group($0) }
        renderer.multiSelectedBIMTargets = multiSelectedBIMTargets
        renderer.updatePointFlags(labels: pointLabels, planarSelection: planarSelection)
        renderer.updatePointDeviations(pointDeviations)
        renderer.rebuildOverlays()

        coordinator.publishMeasurementProjections(camera: renderer.camera, viewportSize: uiView.bounds.size)
    }

    @MainActor
    public final class Coordinator: NSObject {
        var parent: MetalPointCloudView
        var renderer: PointCloudRenderer?
        weak var mtkView: MTKView?
        var lastScanRevision: UUID?
        var lastPatchRevision: UUID?
        var lastMeshRevision: UUID?
        var lastFitTrigger: Int = 0
        private var lastPanPoint: CGPoint = .zero
        private var lastTranslatePoint: CGPoint = .zero

        init(parent: MetalPointCloudView) {
            self.parent = parent
        }

        func publishMeasurementProjections(camera: OrbitCameraController, viewportSize: CGSize) {
            let eye = camera.eyePosition
            let eyeCallback = parent.onCameraEyeChanged
            if let eyeCallback {
                Task { @MainActor in
                    eyeCallback(eye)
                }
            }
            guard viewportSize.width > 1, viewportSize.height > 1 else { return }
            var map: [UUID: CGPoint] = [:]
            for m in parent.measurements {
                if let projected = camera.project(worldPoint: m.midpoint, viewportSize: viewportSize) {
                    map[m.id] = projected
                }
            }
            let callback = parent.onProjectionUpdate
            Task { @MainActor in
                callback(map)
            }
        }

        @objc func handleOrbit(_ gesture: UIPanGestureRecognizer) {
            guard let view = gesture.view, let renderer else { return }
            let location = gesture.location(in: view)
            if gesture.state == .began {
                lastPanPoint = location
                return
            }
            let dx = Float(location.x - lastPanPoint.x)
            let dy = Float(location.y - lastPanPoint.y)
            lastPanPoint = location
            renderer.camera.orbit(deltaX: dx, deltaY: dy)
            renderer.notifyCameraChanged()
        }

        @objc func handleTranslate(_ gesture: UIPanGestureRecognizer) {
            guard let view = gesture.view, let renderer else { return }
            let location = gesture.location(in: view)
            if gesture.state == .began {
                lastTranslatePoint = location
                return
            }
            let dx = Float(location.x - lastTranslatePoint.x)
            let dy = Float(location.y - lastTranslatePoint.y)
            lastTranslatePoint = location
            renderer.camera.pan(deltaX: dx, deltaY: dy, viewportHeight: Float(view.bounds.height))
            renderer.notifyCameraChanged()
        }

        @objc func handlePinch(_ gesture: UIPinchGestureRecognizer) {
            guard let renderer else { return }
            renderer.camera.zoom(scale: Float(gesture.scale))
            gesture.scale = 1.0
            renderer.notifyCameraChanged()
        }

        @objc func handleScrollZoom(_ gesture: UIPanGestureRecognizer) {
            guard let view = gesture.view, let renderer else { return }
            let deltaY = Float(gesture.translation(in: view).y)
            gesture.setTranslation(.zero, in: view)
            guard abs(deltaY) > 0.1 else { return }
            let scale = max(0.75, min(1.35, 1.0 - deltaY * 0.004))
            renderer.camera.zoom(scale: scale)
            renderer.notifyCameraChanged()
        }

        @objc func handleDoubleTap(_ gesture: UITapGestureRecognizer) {
            guard let renderer, !parent.points.isEmpty else { return }
            renderer.camera.fit(bounds: renderer.bounds)
            renderer.notifyCameraChanged()
        }

        @objc func handleSingleTap(_ gesture: UITapGestureRecognizer) {
            guard let view = gesture.view, let renderer else { return }
            let tapPoint = gesture.location(in: view)
            let (origin, direction) = renderer.camera.ray(fromScreenPoint: tapPoint, viewportSize: view.bounds.size)
            if parent.isPickingPoint {
                if let hit = RaycastPicker.pickNearestPoint(
                    rayOrigin: origin,
                    rayDirection: direction,
                    in: parent.points,
                    minimumConfidence: parent.minConfidence.rawValue
                ) {
                    parent.onTapPoint(hit)
                }
            } else if parent.showBIMObjects {
                let scene = BIMHitTestScene(
                    groups: parent.classifiedGroups,
                    groupIndices: parent.groupIndices,
                    openings: parent.wallOpenings,
                    mepRuns: parent.mepRuns,
                    penetrations: parent.penetrations
                )
                guard !scene.isEmpty else { return }
                let hit = parent.showPointCloud
                    ? RaycastPicker.pickNearestHit(
                        rayOrigin: origin,
                        rayDirection: direction,
                        in: parent.points,
                        minimumConfidence: parent.minConfidence.rawValue
                    )
                    : nil
                let target = RaycastPicker.hitTestBIMTarget(
                    hit: hit,
                    rayOrigin: origin,
                    rayDirection: direction,
                    scene: scene
                )
                if let onTapBIMTarget = parent.onTapBIMTarget {
                    onTapBIMTarget(target)
                } else if case let .group(gid) = target,
                          let grp = parent.classifiedGroups.first(where: { $0.id == gid }) {
                    parent.onTapGroup?(grp)
                } else if target == nil {
                    parent.onTapGroup?(nil)
                }
            }
        }
    }
}
