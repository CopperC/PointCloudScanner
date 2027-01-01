import MetalKit
import SwiftUI
import UIKit

public struct MetalPointCloudView: UIViewRepresentable {
    public let snapshot: RenderSceneSnapshot
    public let callbacks: MetalViewportCallbacks

    public init(
        snapshot: RenderSceneSnapshot,
        callbacks: MetalViewportCallbacks = MetalViewportCallbacks()
    ) {
        self.snapshot = snapshot
        self.callbacks = callbacks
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

        if let batch = snapshot.livePatchBatch {
            if coordinator.lastScanRevision != snapshot.scanRevision {
                coordinator.lastScanRevision = snapshot.scanRevision
                if batch.totalCount == 0 {
                    renderer.updatePoints([], fitCamera: false)
                }
            }
            if coordinator.lastPatchRevision != batch.revision {
                coordinator.lastPatchRevision = batch.revision
                renderer.applyIncrementalPatches(batch)
            }
        } else if coordinator.lastScanRevision != snapshot.scanRevision {
            coordinator.lastScanRevision = snapshot.scanRevision
            renderer.updatePoints(snapshot.points, fitCamera: true)
        }

        if coordinator.lastFitTrigger != snapshot.fitTrigger {
            coordinator.lastFitTrigger = snapshot.fitTrigger
            if !snapshot.points.isEmpty {
                renderer.camera.fit(bounds: renderer.bounds)
                renderer.notifyCameraChanged()
            }
        }

        uiView.isOpaque = !snapshot.transparentBackground
        uiView.backgroundColor = snapshot.transparentBackground
            ? .clear
            : UIColor(red: 0.07, green: 0.08, blue: 0.11, alpha: 1.0)

        if coordinator.lastMeshRevision != snapshot.meshRevision {
            coordinator.lastMeshRevision = snapshot.meshRevision
            renderer.updateMesh(snapshot.reconstructedMesh, textureJPEG: snapshot.meshTextureJPEG)
        }

        renderer.apply(snapshot: snapshot)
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
            if let eyeCallback = parent.callbacks.onCameraEyeChanged {
                Task { @MainActor in
                    eyeCallback(eye)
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
                let scene = BIMHitTestScene(
                    groups: snap.classifiedGroups,
                    groupIndices: snap.groupIndices,
                    openings: snap.wallOpenings,
                    mepRuns: snap.mepRuns,
                    penetrations: snap.penetrations
                )
                guard !scene.isEmpty else { return }
                let hit = snap.showPointCloud
                    ? RaycastPicker.pickNearestHit(
                        rayOrigin: origin,
                        rayDirection: direction,
                        in: snap.points,
                        minimumConfidence: snap.minConfidence.rawValue
                    )
                    : nil
                let target = RaycastPicker.hitTestBIMTarget(
                    hit: hit,
                    rayOrigin: origin,
                    rayDirection: direction,
                    scene: scene
                )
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
    }
}
