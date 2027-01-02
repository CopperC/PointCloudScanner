import MetalKit
import SwiftUI
import UIKit

public struct MetalPointCloudView: UIViewRepresentable {
    public let snapshot: RenderSceneSnapshot
    public let callbacks: MetalViewportCallbacks
    public let sharedARCameraState: SharedARCameraState?
    public let preferredFPS: Int
    public let initialCameraPreset: CameraViewPreset?

    public init(
        snapshot: RenderSceneSnapshot,
        callbacks: MetalViewportCallbacks = MetalViewportCallbacks(),
        sharedARCameraState: SharedARCameraState? = nil,
        preferredFPS: Int = 60,
        initialCameraPreset: CameraViewPreset? = nil
    ) {
        self.snapshot = snapshot
        self.callbacks = callbacks
        self.sharedARCameraState = sharedARCameraState
        self.preferredFPS = preferredFPS
        self.initialCameraPreset = initialCameraPreset
    }

    public func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    public func makeUIView(context: Context) -> MTKView {
        let mtkView = MTKView()
        let coordinator = context.coordinator
        let isLiveMode = snapshot.livePatchBatch != nil || sharedARCameraState != nil
        mtkView.preferredFramesPerSecond = max(15, preferredFPS)
        mtkView.enableSetNeedsDisplay = !isLiveMode
        mtkView.isPaused = isLiveMode ? (preferredFPS <= 0) : true

        let renderer = PointCloudRenderer(mtkView: mtkView)
        renderer?.sharedARCameraState = sharedARCameraState
        coordinator.renderer = renderer
        coordinator.mtkView = mtkView

        renderer?.onCameraChanged = { [weak coordinator] camera, size in
            coordinator?.mtkView?.setNeedsDisplay()
            coordinator?.publishCameraAndMeasurementUpdates(camera: camera, viewportSize: size)
        }

        let cropGripPan = UIPanGestureRecognizer(target: coordinator, action: #selector(Coordinator.handleCropGripDrag(_:)))
        cropGripPan.minimumNumberOfTouches = 1
        cropGripPan.maximumNumberOfTouches = 1
        cropGripPan.delegate = coordinator
        coordinator.cropGripPan = cropGripPan
        mtkView.addGestureRecognizer(cropGripPan)

        let orbitPan = UIPanGestureRecognizer(target: coordinator, action: #selector(Coordinator.handleOrbit(_:)))
        orbitPan.minimumNumberOfTouches = 1
        orbitPan.maximumNumberOfTouches = 1
        orbitPan.delegate = coordinator
        orbitPan.require(toFail: cropGripPan)
        coordinator.orbitPan = orbitPan
        mtkView.addGestureRecognizer(orbitPan)

        let translatePan = UIPanGestureRecognizer(target: coordinator, action: #selector(Coordinator.handleTranslate(_:)))
        translatePan.minimumNumberOfTouches = 2
        translatePan.maximumNumberOfTouches = 2
        coordinator.translatePan = translatePan
        mtkView.addGestureRecognizer(translatePan)

        let pinch = UIPinchGestureRecognizer(target: coordinator, action: #selector(Coordinator.handlePinch(_:)))
        mtkView.addGestureRecognizer(pinch)

        let scrollZoom = UIPanGestureRecognizer(target: coordinator, action: #selector(Coordinator.handleScrollZoom(_:)))
        scrollZoom.allowedScrollTypesMask = .continuous
        scrollZoom.minimumNumberOfTouches = 0
        scrollZoom.maximumNumberOfTouches = 0
        mtkView.addGestureRecognizer(scrollZoom)

        let doubleTap = UITapGestureRecognizer(target: coordinator, action: #selector(Coordinator.handleDoubleTap(_:)))
        doubleTap.numberOfTapsRequired = 2
        mtkView.addGestureRecognizer(doubleTap)

        let singleTap = UITapGestureRecognizer(target: coordinator, action: #selector(Coordinator.handleSingleTap(_:)))
        singleTap.numberOfTapsRequired = 1
        singleTap.require(toFail: doubleTap)
        mtkView.addGestureRecognizer(singleTap)

        let hover = UIHoverGestureRecognizer(target: coordinator, action: #selector(Coordinator.handleHover(_:)))
        mtkView.addGestureRecognizer(hover)

        let pencilInteraction = UIPencilInteraction()
        pencilInteraction.delegate = coordinator
        mtkView.addInteraction(pencilInteraction)

        let contextMenu = UIContextMenuInteraction(delegate: coordinator)
        mtkView.addInteraction(contextMenu)

        coordinator.syncTouchTypes(pencilPrecisionMode: snapshot.pencilPrecisionMode)
        return mtkView
    }

    public func updateUIView(_ uiView: MTKView, context: Context) {
        let coordinator = context.coordinator
        coordinator.parent = self
        guard let renderer = coordinator.renderer else { return }

        coordinator.syncTouchTypes(pencilPrecisionMode: snapshot.pencilPrecisionMode)
        renderer.sharedARCameraState = sharedARCameraState
        let isLiveMode = snapshot.livePatchBatch != nil || sharedARCameraState != nil
        if isLiveMode {
            let targetFPS = max(15, preferredFPS)
            if uiView.preferredFramesPerSecond != targetFPS {
                uiView.preferredFramesPerSecond = targetFPS
            }
            if uiView.enableSetNeedsDisplay { uiView.enableSetNeedsDisplay = false }
            let shouldPause = preferredFPS <= 0
            if uiView.isPaused != shouldPause { uiView.isPaused = shouldPause }
        } else {
            if !uiView.enableSetNeedsDisplay { uiView.enableSetNeedsDisplay = true }
            if !uiView.isPaused { uiView.isPaused = true }
        }

        var needsRedraw = false

        if let batch = snapshot.livePatchBatch {
            if coordinator.lastScanRevision != snapshot.scanRevision {
                coordinator.lastScanRevision = snapshot.scanRevision
                if batch.totalCount == 0 {
                    renderer.updatePoints([], fitCamera: false)
                    needsRedraw = true
                }
            }
            if coordinator.lastPatchRevision != batch.revision {
                coordinator.lastPatchRevision = batch.revision
                renderer.applyIncrementalPatches(batch)
                needsRedraw = true
            }
        } else if coordinator.lastScanRevision != snapshot.scanRevision {
            coordinator.lastScanRevision = snapshot.scanRevision
            renderer.updatePoints(snapshot.points, fitCamera: true)
            if let preset = initialCameraPreset {
                let bounds = snapshot.points.isEmpty ? nil : renderer.bounds
                renderer.camera.setStandardView(preset, bounds: bounds, autoOrtho: preset.isOrthogonalFace)
                renderer.notifyCameraChanged()
            }
            needsRedraw = true
        }

        if coordinator.lastFitTrigger != snapshot.fitTrigger {
            coordinator.lastFitTrigger = snapshot.fitTrigger
            if !snapshot.points.isEmpty {
                if let preset = initialCameraPreset {
                    renderer.camera.setStandardView(preset, bounds: renderer.bounds, autoOrtho: preset.isOrthogonalFace)
                } else {
                    renderer.camera.fit(bounds: renderer.bounds)
                }
                renderer.notifyCameraChanged()
                needsRedraw = true
            }
        }

        if let cmd = snapshot.cameraCommand, coordinator.lastCameraCommandID != cmd.id {
            coordinator.lastCameraCommandID = cmd.id
            coordinator.applyCameraCommand(cmd, renderer: renderer)
            needsRedraw = true
        }

        let clear = snapshot.viewportClearColor
        uiView.isOpaque = !snapshot.transparentBackground
        uiView.backgroundColor = snapshot.transparentBackground
            ? .clear
            : UIColor(red: CGFloat(clear.x), green: CGFloat(clear.y), blue: CGFloat(clear.z), alpha: CGFloat(clear.w))

        if coordinator.lastMeshRevision != snapshot.meshRevision {
            coordinator.lastMeshRevision = snapshot.meshRevision
            renderer.updateMesh(snapshot.reconstructedMesh, textureJPEG: snapshot.meshTextureJPEG)
            needsRedraw = true
        }

        if renderer.apply(snapshot: snapshot) {
            needsRedraw = true
        }
        if needsRedraw, !isLiveMode {
            uiView.setNeedsDisplay()
        }
        coordinator.publishCameraAndMeasurementUpdates(camera: renderer.camera, viewportSize: uiView.bounds.size)
    }

    @MainActor
    public final class Coordinator: NSObject, UIGestureRecognizerDelegate, UIPencilInteractionDelegate, UIContextMenuInteractionDelegate {
        var parent: MetalPointCloudView
        var renderer: PointCloudRenderer?
        weak var mtkView: MTKView?
        weak var orbitPan: UIPanGestureRecognizer?
        weak var translatePan: UIPanGestureRecognizer?
        weak var cropGripPan: UIPanGestureRecognizer?

        var lastScanRevision: UUID?
        var lastPatchRevision: UUID?
        var lastMeshRevision: UUID?
        var lastFitTrigger: Int = 0
        var lastCameraCommandID: UUID?
        private var lastOrientation: CameraOrientationState?
        private var lastPanPoint: CGPoint = .zero
        private var lastTranslatePoint: CGPoint = .zero
        private var lastHoverTime: CFTimeInterval = 0
        private var lastHoveredCropHandle: CropBoxFaceHandle?

        private var draggingCropHandle: CropBoxFaceHandle?
        private var dragStartBox: BoundingBox3D?
        private var dragStartAxisT: Float = 0
        private var dragStartCoord: Float = 0
        private var lastDraggedBox: BoundingBox3D?

        init(parent: MetalPointCloudView) {
            self.parent = parent
        }

        func syncTouchTypes(pencilPrecisionMode: Bool) {
            let navTypes: [NSNumber] = if pencilPrecisionMode {
                [
                    NSNumber(value: UITouch.TouchType.direct.rawValue),
                    NSNumber(value: UITouch.TouchType.indirectPointer.rawValue),
                ]
            } else {
                [
                    NSNumber(value: UITouch.TouchType.direct.rawValue),
                    NSNumber(value: UITouch.TouchType.indirectPointer.rawValue),
                    NSNumber(value: UITouch.TouchType.pencil.rawValue),
                ]
            }
            if orbitPan?.allowedTouchTypes != navTypes {
                orbitPan?.allowedTouchTypes = navTypes
            }
            if translatePan?.allowedTouchTypes != navTypes {
                translatePan?.allowedTouchTypes = navTypes
            }
        }

        func applyCameraCommand(_ cmd: CameraCommand, renderer: PointCloudRenderer) {
            switch cmd.kind {
            case .fitHome:
                if !parent.snapshot.points.isEmpty {
                    renderer.camera.fit(bounds: renderer.bounds)
                } else {
                    renderer.camera.setStandardView(.homeIso)
                }
                renderer.camera.isOrthographic = false
            case let .preset(preset, autoOrtho):
                let bounds = parent.snapshot.points.isEmpty ? nil : renderer.bounds
                renderer.camera.setStandardView(preset, bounds: bounds, autoOrtho: autoOrtho)
            case let .orbitDelta(dx, dy):
                renderer.camera.orbit(deltaX: dx, deltaY: dy)
            case let .setOrthographic(isOrtho):
                renderer.camera.isOrthographic = isOrtho
            case let .focusBounds(bounds):
                renderer.camera.focus(on: bounds)
            }
            renderer.notifyCameraChanged()
        }

        func publishCameraAndMeasurementUpdates(camera: OrbitCameraController, viewportSize: CGSize) {
            let eye = camera.eyePosition
            if let eyeCallback = parent.callbacks.onCameraEyeChanged {
                Task { @MainActor in
                    eyeCallback(eye)
                }
            }
            let orientation = camera.orientationState
            if lastOrientation != orientation {
                lastOrientation = orientation
                if let orientCB = parent.callbacks.onCameraOrientationChanged {
                    Task { @MainActor in
                        orientCB(orientation)
                    }
                }
            }
            guard viewportSize.width > 1, viewportSize.height > 1 else { return }
            var map: [UUID: CGPoint] = [:]
            for m in parent.snapshot.measurements {
                if let projected = camera.project(worldPoint: m.midpoint, viewportSize: viewportSize) {
                    map[m.id] = projected
                }
            }
            let callback = parent.callbacks.onProjectionUpdate
            Task { @MainActor in
                callback(map)
            }
        }

        public func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            if gestureRecognizer === cropGripPan {
                guard let view = gestureRecognizer.view,
                      let renderer,
                      let box = parent.snapshot.cropPreviewBox else {
                    return false
                }
                let pt = gestureRecognizer.location(in: view)
                return CropBoxGripMath.hitTestHandle(
                    screenPoint: pt,
                    viewportSize: view.bounds.size,
                    camera: renderer.camera,
                    box: box
                ) != nil
            }
            return true
        }

        @objc func handleCropGripDrag(_ gesture: UIPanGestureRecognizer) {
            guard let view = gesture.view, let renderer else { return }
            let location = gesture.location(in: view)

            switch gesture.state {
            case .began:
                guard let box = parent.snapshot.cropPreviewBox,
                      let handle = CropBoxGripMath.hitTestHandle(
                          screenPoint: location,
                          viewportSize: view.bounds.size,
                          camera: renderer.camera,
                          box: box
                      ) else {
                    return
                }
                let ray = renderer.camera.ray(fromScreenPoint: location, viewportSize: view.bounds.size)
                let axisOrigin = handle.handleWorldPosition(in: box)
                let startT = CropBoxGripMath.projectRayOntoAxis(
                    rayOrigin: ray.origin,
                    rayDirection: ray.direction,
                    axisOrigin: axisOrigin,
                    axisDirection: handle.axisDirection
                ) ?? 0
                draggingCropHandle = handle
                dragStartBox = box
                dragStartAxisT = startT
                dragStartCoord = handle.axisCoordinate(in: box)
                lastDraggedBox = box
                parent.callbacks.onCropBoxDragged?(box, handle)

            case .changed:
                guard let handle = draggingCropHandle, let startBox = dragStartBox else { return }
                let ray = renderer.camera.ray(fromScreenPoint: location, viewportSize: view.bounds.size)
                let axisOrigin = handle.handleWorldPosition(in: startBox)
                guard let currentT = CropBoxGripMath.projectRayOntoAxis(
                    rayOrigin: ray.origin,
                    rayDirection: ray.direction,
                    axisOrigin: axisOrigin,
                    axisDirection: handle.axisDirection
                ) else {
                    return
                }
                let newCoord = dragStartCoord + (currentT - dragStartAxisT)
                let nextBox = CropBoxGripMath.updatedBox(
                    startBox,
                    moving: handle,
                    toAxisCoordinate: newCoord,
                    clampBounds: renderer.bounds
                )
                lastDraggedBox = nextBox
                parent.callbacks.onCropBoxDragged?(nextBox, handle)

            case .ended, .cancelled, .failed:
                if let finalBox = lastDraggedBox ?? parent.snapshot.cropPreviewBox {
                    parent.callbacks.onCropBoxDragged?(finalBox, nil)
                }
                draggingCropHandle = nil
                dragStartBox = nil
                lastDraggedBox = nil

            default:
                break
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
            if gesture.modifierFlags.contains(.alternate) {
                renderer.camera.pan(deltaX: dx, deltaY: dy, viewportHeight: Float(view.bounds.height))
            } else {
                renderer.camera.orbit(deltaX: dx, deltaY: dy)
            }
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
            let translation = gesture.translation(in: view)
            gesture.setTranslation(.zero, in: view)
            let dx = Float(translation.x)
            let dy = Float(translation.y)
            guard abs(dx) > 0.1 || abs(dy) > 0.1 else { return }
            if gesture.modifierFlags.contains(.shift) {
                renderer.camera.orbit(deltaX: dx, deltaY: dy)
            } else if gesture.modifierFlags.contains(.alternate) {
                renderer.camera.pan(deltaX: dx, deltaY: dy, viewportHeight: Float(view.bounds.height))
            } else {
                let scale = max(0.75, min(1.35, 1.0 - dy * 0.004))
                renderer.camera.zoom(scale: scale)
            }
            renderer.notifyCameraChanged()
        }

        @objc func handleHover(_ gesture: UIHoverGestureRecognizer) {
            guard let view = gesture.view, let renderer else { return }
            switch gesture.state {
            case .began, .changed:
                let now = CACurrentMediaTime()
                guard now - lastHoverTime >= 0.05 else { return }
                lastHoverTime = now
                let loc = gesture.location(in: view)

                if let cropBox = parent.snapshot.cropPreviewBox {
                    let hovered = CropBoxGripMath.hitTestHandle(
                        screenPoint: loc,
                        viewportSize: view.bounds.size,
                        camera: renderer.camera,
                        box: cropBox,
                        hitRadiusPt: 24
                    )
                    if lastHoveredCropHandle != hovered {
                        lastHoveredCropHandle = hovered
                        parent.callbacks.onHoveredCropHandleChanged?(hovered)
                    }
                    if hovered != nil {
                        parent.callbacks.onHover3DPoint?(nil)
                        return
                    }
                } else if lastHoveredCropHandle != nil {
                    lastHoveredCropHandle = nil
                    parent.callbacks.onHoveredCropHandleChanged?(nil)
                }

                guard parent.snapshot.showPointCloud, !parent.snapshot.points.isEmpty else {
                    parent.callbacks.onHover3DPoint?(nil)
                    return
                }
                let ray = renderer.camera.ray(fromScreenPoint: loc, viewportSize: view.bounds.size)
                if let pt = RaycastPicker.pickNearestPoint(
                    rayOrigin: ray.origin,
                    rayDirection: ray.direction,
                    in: parent.snapshot.points,
                    minimumConfidence: parent.snapshot.minConfidence.rawValue
                ) {
                    parent.callbacks.onHover3DPoint?(Hovered3DPoint(
                        screenPoint: loc,
                        worldPosition: pt,
                        elevationAFFMeters: pt.y - parent.snapshot.floorElevationY
                    ))
                } else {
                    parent.callbacks.onHover3DPoint?(nil)
                }

            case .ended, .cancelled, .failed:
                if lastHoveredCropHandle != nil {
                    lastHoveredCropHandle = nil
                    parent.callbacks.onHoveredCropHandleChanged?(nil)
                }
                parent.callbacks.onHover3DPoint?(nil)

            default:
                break
            }
        }

        @objc func handleDoubleTap(_ gesture: UITapGestureRecognizer) {
            guard let renderer, !parent.snapshot.points.isEmpty else { return }
            renderer.camera.fit(bounds: renderer.bounds)
            renderer.notifyCameraChanged()
        }

        @objc func handleSingleTap(_ gesture: UITapGestureRecognizer) {
            guard let view = gesture.view, let renderer else { return }
            let snap = parent.snapshot
            let tapPoint = gesture.location(in: view)
            let (origin, direction) = renderer.camera.ray(fromScreenPoint: tapPoint, viewportSize: view.bounds.size)
            if snap.isPickingPoint {
                if let hit = RaycastPicker.pickNearestPoint(
                    rayOrigin: origin,
                    rayDirection: direction,
                    in: snap.points,
                    minimumConfidence: snap.minConfidence.rawValue
                ) {
                    parent.callbacks.onTapPoint(hit)
                }
            } else if snap.showBIMObjects {
                let target = hitTestBIM(at: tapPoint, in: view, renderer: renderer)
                if let onTapBIMTarget = parent.callbacks.onTapBIMTarget {
                    onTapBIMTarget(target)
                } else if case let .group(gid) = target,
                          let grp = snap.classifiedGroups.first(where: { $0.id == gid }) {
                    parent.callbacks.onTapGroup?(grp)
                } else if target == nil {
                    parent.callbacks.onTapGroup?(nil)
                }
            }
        }

        public func pencilInteraction(_ interaction: UIPencilInteraction, didReceiveSqueeze squeeze: UIPencilInteraction.Squeeze) {
            guard squeeze.phase == .ended else { return }
            parent.callbacks.onPencilSqueeze?(squeeze.hoverPose?.location)
        }

        public func pencilInteraction(_ interaction: UIPencilInteraction, didReceiveTap tap: UIPencilInteraction.Tap) {
            parent.callbacks.onPencilDoubleTap?()
        }

        public func contextMenuInteraction(
            _ interaction: UIContextMenuInteraction,
            configurationForMenuAtLocation location: CGPoint
        ) -> UIContextMenuConfiguration? {
            guard draggingCropHandle == nil,
                  let view = interaction.view,
                  let renderer,
                  let onAction = parent.callbacks.onContextMenuAction else {
                return nil
            }
            let snap = parent.snapshot
            let hitTarget = snap.showBIMObjects ? hitTestBIM(at: location, in: view, renderer: renderer) : nil
            if let hitTarget {
                parent.callbacks.onTapBIMTarget?(hitTarget)
                return UIContextMenuConfiguration(identifier: nil, previewProvider: nil) { _ in
                    var actions: [UIMenuElement] = [
                        UIAction(title: "Edit IFC Data", image: UIImage(systemName: "pencil.and.list.clipboard")) { _ in
                            onAction(.editElement(hitTarget))
                        },
                        UIAction(title: "Focus / Zoom Element", image: UIImage(systemName: "scope")) { _ in
                            onAction(.focusElement(hitTarget))
                        },
                    ]
                    if case let .group(gid) = hitTarget,
                       let grp = snap.classifiedGroups.first(where: { $0.id == gid }) {
                        if grp.planeSummary != nil {
                            actions.append(UIAction(title: "Flip Surface Normal", image: UIImage(systemName: "arrow.left.arrow.right")) { _ in
                                onAction(.flipNormal(gid))
                            })
                        }
                        if grp.semanticClass == .wall, grp.planeSummary != nil {
                            actions.append(UIAction(title: "Detect Doors & Windows", image: UIImage(systemName: "door.left.hand.open")) { _ in
                                onAction(.detectOpenings(gid))
                            })
                        }
                    }
                    actions.append(UIAction(
                        title: "Remove IFC Object…",
                        image: UIImage(systemName: "trash"),
                        attributes: .destructive
                    ) { _ in
                        onAction(.deleteElement(hitTarget))
                    })
                    return UIMenu(title: "IFC Element", children: actions)
                }
            }

            return UIContextMenuConfiguration(identifier: nil, previewProvider: nil) { _ in
                UIMenu(title: "Viewport", children: [
                    UIAction(title: "Home Isometric View", image: UIImage(systemName: "house")) { _ in
                        onAction(.homeFit)
                    },
                    UIAction(
                        title: renderer.camera.isOrthographic ? "Switch to Perspective" : "Switch to Orthographic",
                        image: UIImage(systemName: "cube.transparent")
                    ) { _ in
                        onAction(.toggleOrthographic)
                    },
                    UIAction(title: "Toggle Quick 3D Ruler", image: UIImage(systemName: "ruler")) { _ in
                        onAction(.toggleQuickRuler)
                    },
                    UIAction(title: "Toggle 3D Crop Box", image: UIImage(systemName: "crop")) { _ in
                        onAction(.toggleCropBox)
                    },
                ])
            }
        }

        private func hitTestBIM(at point: CGPoint, in view: UIView, renderer: PointCloudRenderer) -> SelectableBIMTarget? {
            let snap = parent.snapshot
            let (origin, direction) = renderer.camera.ray(fromScreenPoint: point, viewportSize: view.bounds.size)
            let scene = BIMHitTestScene(
                groups: snap.classifiedGroups,
                groupIndices: snap.groupIndices,
                openings: snap.wallOpenings,
                mepRuns: snap.mepRuns,
                penetrations: snap.penetrations
            )
            guard !scene.isEmpty else { return nil }
            let hit = snap.showPointCloud
                ? RaycastPicker.pickNearestHit(
                    rayOrigin: origin,
                    rayDirection: direction,
                    in: snap.points,
                    minimumConfidence: snap.minConfidence.rawValue
                )
                : nil
            return RaycastPicker.hitTestBIMTarget(
                hit: hit,
                rayOrigin: origin,
                rayDirection: direction,
                scene: scene
            )
        }
    }
}
