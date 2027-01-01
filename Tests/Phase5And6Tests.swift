@testable import PointCloudScanner
import XCTest

final class Phase5And6Tests: XCTestCase {
    func testUploadPackageCreatesManifestAndVerifiedSHA256() throws {
        let points = SyntheticRoomGenerator.generate(voxelSize: 0.15, includeOutliers: false, seed: 99)
        let metadata = ScanMetadata(
            name: "Pipeline Test Scan",
            voxelSizeMeters: 0.15,
            rawPointCount: points.count,
            bounds: BoundingBox3D.compute(from: points)
        )
        let measurements = [
            Measurement3D(start: SIMD3<Float>(0, 0, 0), end: SIMD3<Float>(2.5, 0, 0), label: "Wall Width"),
        ]

        let stagingRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("UploadStageTest-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: stagingRoot) }

        let package = try ScanUploadPackage.build(
            scanMetadata: metadata,
            points: points,
            measurements: measurements,
            formats: [.plyBinary, .las, .e57, .usdz],
            stagingRoot: stagingRoot
        )

        XCTAssertTrue(FileManager.default.fileExists(atPath: package.manifestURL.path))
        XCTAssertEqual(package.manifest.artifacts.count, 5) // PLY + LAS + E57 + USDZ + crs.wkt2
        XCTAssertEqual(package.manifest.measurements.count, 1)
        XCTAssertEqual(package.manifest.pointCount, points.count)

        for artifact in package.manifest.artifacts {
            XCTAssertEqual(artifact.sha256Hex.count, 64)
            let url = package.packageDirectory.appendingPathComponent(artifact.filename)
            XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
        }
    }

    @MainActor
    func testMockUploadQueueCompletesSuccessfully() async throws {
        let points = [
            PointVertex(x: 0, y: 0, z: 0, r: 255, g: 255, b: 255),
            PointVertex(x: 1, y: 1, z: 1, r: 100, g: 150, b: 200),
        ]
        let metadata = ScanMetadata(
            name: "Queue Test",
            voxelSizeMeters: 0.02,
            rawPointCount: points.count,
            bounds: BoundingBox3D.compute(from: points)
        )

        let manager = UploadQueueManager(mockTransport: MockUploadTransport(stepDelayNanoseconds: 0))
        let jobID = manager.enqueueUpload(
            metadata: metadata,
            points: points,
            measurements: [],
            formats: [.plyBinary, .csv]
        )

        // Wait briefly for async task completion
        for _ in 0 ..< 50 {
            if let job = manager.jobs.first(where: { $0.id == jobID }),
               case .completed = job.status {
                break
            }
            try await Task.sleep(nanoseconds: 20_000_000)
        }

        let job = manager.jobs.first { $0.id == jobID }
        XCTAssertNotNil(job)
        if case let .completed(receipt) = job?.status {
            XCTAssertEqual(receipt.verifiedArtifactCount, 3) // PLY + CSV + crs.wkt2
            XCTAssertGreaterThan(receipt.totalBytes, 0)
        } else {
            XCTFail("Expected completed upload status, got \(String(describing: job?.status))")
        }
    }
}
