@testable import PointCloudScanner
import simd
import XCTest

final class Phase2And3Tests: XCTestCase {
    func testOrbitCameraProjectionAndRayRoundTrip() {
        let camera = OrbitCameraController(
            target: SIMD3<Float>(0, 1, 0),
            yaw: 0.5,
            pitch: 0.3,
            distance: 5.0
        )
        let viewport = CGSize(width: 1000, height: 800)
        let worldPoint = SIMD3<Float>(0.5, 1.2, -0.4)

        guard let projected = camera.project(worldPoint: worldPoint, viewportSize: viewport) else {
            XCTFail("Expected point in front of camera to project")
            return
        }

        let (origin, dir) = camera.ray(fromScreenPoint: projected, viewportSize: viewport)
        let toPoint = worldPoint - origin
        let depth = simd_dot(toPoint, dir)
        let closest = origin + dir * depth
        XCTAssertLessThan(simd_distance(closest, worldPoint), 0.005)
    }

    func testRaycastPickerSnapsToClosestPointOnRay() {
        let points = [
            PointVertex(x: 0.0, y: 0.0, z: -2.0, r: 255, g: 0, b: 0),
            PointVertex(x: 0.01, y: 0.01, z: -4.0, r: 0, g: 255, b: 0),
            PointVertex(x: 2.0, y: 2.0, z: -2.0, r: 0, g: 0, b: 255),
        ]

        let picked = RaycastPicker.pickNearestPoint(
            rayOrigin: SIMD3<Float>(0, 0, 0),
            rayDirection: SIMD3<Float>(0, 0, -1),
            in: points
        )
        XCTAssertNotNil(picked)
        XCTAssertEqual(picked?.z ?? 0, -2.0, accuracy: 0.001)
    }

    func testCropConfidenceAndOutlierFilters() {
        var points: [PointVertex] = []
        // Dense cluster of 20 high-confidence points inside [0...1]
        for i in 0 ..< 20 {
            let offset = Float(i) * 0.01
            points.append(PointVertex(x: 0.2 + offset, y: 0.2, z: 0.2, r: 200, g: 200, b: 200, confidence: 2))
        }
        // Low-confidence point inside cluster
        points.append(PointVertex(x: 0.25, y: 0.2, z: 0.2, r: 200, g: 50, b: 50, confidence: 0))
        // Isolated stray outlier far away (high confidence, should be removed by outlier filter)
        points.append(PointVertex(x: 3.5, y: 3.5, z: 3.5, r: 255, g: 0, b: 0, confidence: 2))

        let highOnly = PointCloudProcessor.filterByConfidence(points, minimum: .high)
        XCTAssertEqual(highOnly.count, 21)

        let denoised = PointCloudProcessor.removeOutliers(highOnly, voxelSize: 0.1, minNeighbors: 4)
        XCTAssertEqual(denoised.count, 20)

        let cropped = PointCloudProcessor.crop(
            points,
            to: BoundingBox3D(min: SIMD3<Float>(0, 0, 0), max: SIMD3<Float>(1, 1, 1))
        )
        XCTAssertEqual(cropped.count, 21)
    }
}
