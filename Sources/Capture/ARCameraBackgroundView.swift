import ARKit
import os
import SceneKit
import SwiftUI

public struct ARCameraBackgroundView: UIViewRepresentable {
    public let captureManager: LiDARCaptureManager
    public let showSceneMesh: Bool

    public init(captureManager: LiDARCaptureManager, showSceneMesh: Bool = false) {
        self.captureManager = captureManager
        self.showSceneMesh = showSceneMesh
    }

    public func makeCoordinator() -> Coordinator {
        Coordinator(showSceneMesh: showSceneMesh)
    }

    public func makeUIView(context: Context) -> ARSCNView {
        let view = ARSCNView()
        view.automaticallyUpdatesLighting = false
        view.delegate = context.coordinator
        captureManager.attachSession(view.session)
        return view
    }

    public func updateUIView(_ uiView: ARSCNView, context: Context) {
        if let active = captureManager.activeDisplaySession, uiView.session !== active {
            uiView.session = active
        }
        context.coordinator.setMeshVisible(showSceneMesh, in: uiView)
    }

    public final class Coordinator: NSObject, ARSCNViewDelegate, Sendable {
        private let showMeshLock: OSAllocatedUnfairLock<Bool>

        init(showSceneMesh: Bool) {
            showMeshLock = OSAllocatedUnfairLock(initialState: showSceneMesh)
        }

        @MainActor
        func setMeshVisible(_ visible: Bool, in view: ARSCNView) {
            let changed = showMeshLock.withLock { current -> Bool in
                if current == visible { return false }
                current = visible
                return true
            }
            guard changed else { return }
            for child in view.scene.rootNode.childNodes where child.name == "ARMeshCoverageNode" {
                child.isHidden = !visible
            }
        }

        public func renderer(_ renderer: SCNSceneRenderer, nodeFor anchor: ARAnchor) -> SCNNode? {
            guard let meshAnchor = anchor as? ARMeshAnchor else { return nil }
            let node = SCNNode(geometry: Self.makeWireframeGeometry(from: meshAnchor.geometry))
            node.name = "ARMeshCoverageNode"
            node.isHidden = !showMeshLock.withLock { $0 }
            return node
        }

        public func renderer(_ renderer: SCNSceneRenderer, didUpdate node: SCNNode, for anchor: ARAnchor) {
            guard anchor is ARMeshAnchor else { return }
            let isVisible = showMeshLock.withLock { $0 }
            guard isVisible else {
                node.isHidden = true
                return
            }
            guard let meshAnchor = anchor as? ARMeshAnchor else { return }
            node.geometry = Self.makeWireframeGeometry(from: meshAnchor.geometry)
            node.isHidden = false
        }

        private static func makeWireframeGeometry(from mesh: ARMeshGeometry) -> SCNGeometry {
            let vertexBuffer = mesh.vertices.buffer
            let vertexCount = mesh.vertices.count
            let vertexData = Data(bytes: vertexBuffer.contents(), count: vertexCount * mesh.vertices.stride)
            let vertexSource = SCNGeometrySource(
                data: vertexData,
                semantic: .vertex,
                vectorCount: vertexCount,
                usesFloatComponents: true,
                componentsPerVector: 3,
                bytesPerComponent: MemoryLayout<Float>.size,
                dataOffset: mesh.vertices.offset,
                dataStride: mesh.vertices.stride
            )

            let faceCount = mesh.faces.count
            let bytesPerIndex = mesh.faces.bytesPerIndex
            let indexData = Data(bytes: mesh.faces.buffer.contents(), count: faceCount * mesh.faces.indexCountPerPrimitive * bytesPerIndex)
            let element = SCNGeometryElement(
                data: indexData,
                primitiveType: .triangles,
                primitiveCount: faceCount,
                bytesPerIndex: bytesPerIndex
            )

            let scnGeometry = SCNGeometry(sources: [vertexSource], elements: [element])
            let material = SCNMaterial()
            material.fillMode = .lines
            material.diffuse.contents = UIColor.cyan.withAlphaComponent(0.35)
            material.emission.contents = UIColor.cyan.withAlphaComponent(0.18)
            material.isDoubleSided = true
            scnGeometry.materials = [material]
            return scnGeometry
        }
    }
}
