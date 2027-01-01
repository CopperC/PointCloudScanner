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

    @MainActor
    func testAPFSKeyframeSnapshotSurvivesImmediateScanDeletion() async throws {
        let tempRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("APFSKeyframeIsolation-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempRoot) }

        let store = ScanBundleStore(rootDirectory: tempRoot)
        let points = [
            PointVertex(x: 0, y: 0, z: 0, r: 240, g: 240, b: 240),
            PointVertex(x: 1, y: 1, z: 1, r: 120, g: 160, b: 200),
        ]
        let kf = PosedKeyframe(
            filename: "keyframe_0001.jpg",
            imageWidth: 64,
            imageHeight: 64,
            cameraPosition: .zero,
            cameraForward: SIMD3<Float>(0, 0, -1),
            cameraUp: SIMD3<Float>(0, 1, 0),
            transformColumns: [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1],
            intrinsicsColumns: [50, 0, 0, 0, 50, 0, 32, 32, 1],
            isHighResHardwarePhoto: false
        )
        let fakeJPEG = Data([0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10, 0x4A, 0x46, 0x49, 0x46, 0xFF, 0xD9])
        let meta = try store.saveNewScan(
            name: "Snapshot Isolation Scan",
            points: points,
            voxelSizeMeters: 0.02,
            deviceModel: "Test",
            isSimulated: true
        )
        let kfDir = store.keyframesDirectoryURL(for: meta.id)
        try FileManager.default.createDirectory(at: kfDir, withIntermediateDirectories: true)
        try fakeJPEG.write(to: store.keyframeImageURL(for: meta.id, filename: kf.filename), options: .atomic)

        let manager = UploadQueueManager(mockTransport: MockUploadTransport(stepDelayNanoseconds: 10_000_000))
        let jobID = manager.enqueueUpload(
            input: ScanUploadPackage.PackageInput(
                scanMetadata: meta,
                points: points,
                keyframes: [kf],
                keyframeDirectoryURL: store.keyframesDirectoryURL(for: meta.id),
                formats: [.plyBinary]
            )
        )

        // Immediately delete the live .pcscan bundle right after enqueueing!
        try store.deleteScan(id: meta.id)
        XCTAssertFalse(FileManager.default.fileExists(atPath: store.keyframesDirectoryURL(for: meta.id).path))

        for _ in 0 ..< 60 {
            if let job = manager.jobs.first(where: { $0.id == jobID }),
               case .completed = job.status {
                break
            }
            try await Task.sleep(nanoseconds: 20_000_000)
        }

        let completedJob = try XCTUnwrap(manager.jobs.first { $0.id == jobID })
        if case let .completed(receipt) = completedJob.status {
            // PLY + keyframe_0001.jpg + crs.wkt2 = 3 verified SHA-256 artifacts
            XCTAssertEqual(receipt.verifiedArtifactCount, 3)
            XCTAssertTrue(completedJob.manifest?.artifacts.contains { $0.filename == "keyframe_0001.jpg" } == true)
        } else {
            XCTFail("Expected completed upload with staged keyframe JPEG, got \(completedJob.status)")
        }
    }
}
