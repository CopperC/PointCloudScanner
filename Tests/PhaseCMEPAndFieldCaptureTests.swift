@testable import PointCloudScanner
import simd
import XCTest

final class PhaseCMEPAndFieldCaptureTests: XCTestCase {
    func testThumbnailRendererProducesValidPNGAndJPEG() {
        let points = SyntheticRoomGenerator.generate(preset: .studioRoom, voxelSize: 0.08, includeOutliers: false, seed: 11)
        let png = ScanThumbnailRenderer.renderPNG(points: points, width: 160, height: 110)
        XCTAssertNotNil(png)
        XCTAssertGreaterThan(png?.count ?? 0, 500)
        XCTAssertEqual(png?[0], 0x89)
        XCTAssertEqual(png?[1], 0x50) // 'P'

        let jpeg = ScanThumbnailRenderer.renderJPEG(points: points, width: 320, height: 220)
        XCTAssertNotNil(jpeg)
        XCTAssertGreaterThan(jpeg?.count ?? 0, 500)
        XCTAssertEqual(jpeg?[0], 0xFF)
        XCTAssertEqual(jpeg?[1], 0xD8)
    }

    func testBackwardCompatibleJobsiteMetadataAndUnitFormatting() throws {
        // Legacy JSON without `jobsite` key must decode cleanly with default JobsiteMetadata
        let legacyJSON = """
        {
          "bounds": {"maxX": 1, "maxY": 2, "maxZ": 3, "minX": 0, "minY": 0, "minZ": 0},
          "coordinateSystem": "ARKit-Y-Up-RightHanded-Meters",
          "createdAt": "2026-12-29T18:00:00Z",
          "deviceModel": "iPad",
          "editedPointCount": 100,
          "id": "11111111-1111-1111-1111-111111111111",
          "isSimulated": true,
          "name": "Legacy Scan",
          "rawPointCount": 100,
          "updatedAt": "2026-12-29T18:00:00Z",
          "voxelSizeMeters": 0.02
        }
        """
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decoded = try decoder.decode(ScanMetadata.self, from: Data(legacyJSON.utf8))
        XCTAssertEqual(decoded.jobsite.trade, .general)
        XCTAssertEqual(decoded.jobsite.projectName, "")

        XCTAssertEqual(AECUnitFormatter.area(10.0, system: .imperial), "107.6 ft²")
        XCTAssertEqual(AECUnitFormatter.smallDimension(0.1143, system: .imperial), "4.50\"")
        XCTAssertEqual(AECUnitFormatter.standardTradeDiameter(meters: 0.114), "4\"")
        XCTAssertEqual(AECUnitFormatter.standardTradeDiameter(meters: 0.044), "1-1/2\"")
    }

    func testMEPCylinderDuctBanksAndPenetrationsOnMechanicalRoom() throws {
        let room = SyntheticRoomGenerator.generate(preset: .mechanicalRoom, voxelSize: 0.04, includeOutliers: true, seed: 42)

        // 1. Fit the 3 parallel conduits along Z at y = 2.05m, x = -0.36, -0.24, -0.12 (12 cm OC)
        var conduitRuns: [MEPRunPrimitive3D] = []
        for (i, cx) in [Float(-0.36), Float(-0.24), Float(-0.12)].enumerated() {
            let seeds: [SIMD3<Float>] = [
                SIMD3(cx, 2.05 + 0.022, -1.2),
                SIMD3(cx + 0.022, 2.05, -0.4),
                SIMD3(cx, 2.05 - 0.022, 0.3),
                SIMD3(cx - 0.022, 2.05, 0.9),
            ]
            let run = try MEPPrimitiveEngine.fitCylinder(
                pickedPoints: seeds,
                in: room,
                semanticClass: .conduit,
                name: "C\(i + 1)",
                floorElevationY: 0.0
            )
            XCTAssertEqual(run.radiusMeters, 0.022, accuracy: 0.015)
            XCTAssertEqual(run.centerlineElevationAFFMeters ?? 0, 2.05, accuracy: 0.05)
            conduitRuns.append(run)
        }

        // 2. Fit the 4-inch Pipe along X at y = 2.25m, z = -0.75m
        let pipeSeeds: [SIMD3<Float>] = [
            SIMD3(-1.6, 2.25 + 0.057, -0.75),
            SIMD3(-0.8, 2.25, -0.75 + 0.057),
            SIMD3(0.0, 2.25 - 0.057, -0.75),
            SIMD3(0.9, 2.25, -0.75 - 0.057),
        ]
        let pipe = try MEPPrimitiveEngine.fitCylinder(
            pickedPoints: pipeSeeds,
            in: room,
            semanticClass: .pipe,
            name: "Main 4\" Pipe",
            floorElevationY: 0.0
        )
        XCTAssertEqual(pipe.diameterMeters, 0.114, accuracy: 0.03)
        XCTAssertEqual(pipe.tradeSizeLabel, "4\"")

        // 3. Fit the Rectangular HVAC Duct (0.45m W x 0.30m H) along X at y = 2.20m, z = 0.45m
        let ductSeeds: [SIMD3<Float>] = [
            SIMD3(-0.9, 2.35, 0.45),
            SIMD3(0.0, 2.05, 0.45),
            SIMD3(0.8, 2.20, 0.675),
            SIMD3(1.5, 2.20, 0.225),
        ]
        let duct = try MEPPrimitiveEngine.fitRectangularDuct(
            pickedPoints: ductSeeds,
            in: room,
            name: "Supply Duct",
            floorElevationY: 0.0
        )
        XCTAssertEqual(duct.widthMeters, 0.45, accuracy: 0.08)
        XCTAssertEqual(duct.heightMeters, 0.30, accuracy: 0.08)
        XCTAssertEqual(duct.bottomElevationAFFMeters ?? 0, 2.05, accuracy: 0.08)

        // 4. Parallel Bank Detection (3 conduits ~12 cm OC)
        let allRuns = conduitRuns + [pipe, duct]
        let banks = MEPPrimitiveEngine.detectParallelBanks(from: allRuns)
        XCTAssertEqual(banks.count, 1)
        XCTAssertEqual(banks[0].memberIDs.count, 3)
        XCTAssertEqual(banks[0].averageOCSpacingMeters, 0.12, accuracy: 0.03)

        // 5. Penetration Detection through North, West, and East Walls
        let halfW: Float = 2.2
        let halfD: Float = 1.8
        let hosts = [
            PointGroup(
                name: "North Wall",
                semanticClass: .wall,
                pointCount: 1,
                bounds: BoundingBox3D(min: SIMD3(-halfW, 0, -halfD - 0.05), max: SIMD3(halfW, 2.65, -halfD + 0.05)),
                planeSummary: PlanarObjectSummary(origin: SIMD3(0, 1.32, -halfD), normal: SIMD3(0, 0, 1), widthMeters: 4.4, heightMeters: 2.65, depthThicknessMeters: 0.03)
            ),
            PointGroup(
                name: "West Wall",
                semanticClass: .wall,
                pointCount: 1,
                bounds: BoundingBox3D(min: SIMD3(-halfW - 0.05, 0, -halfD), max: SIMD3(-halfW + 0.05, 2.65, halfD)),
                planeSummary: PlanarObjectSummary(origin: SIMD3(-halfW, 1.32, 0), normal: SIMD3(1, 0, 0), widthMeters: 3.6, heightMeters: 2.65, depthThicknessMeters: 0.03)
            ),
            PointGroup(
                name: "East Wall",
                semanticClass: .wall,
                pointCount: 1,
                bounds: BoundingBox3D(min: SIMD3(halfW - 0.05, 0, -halfD), max: SIMD3(halfW + 0.05, 2.65, halfD)),
                planeSummary: PlanarObjectSummary(origin: SIMD3(halfW, 1.32, 0), normal: SIMD3(-1, 0, 0), widthMeters: 3.6, heightMeters: 2.65, depthThicknessMeters: 0.03)
            ),
        ]

        let penetrations = MEPPrimitiveEngine.detectPenetrations(runs: allRuns, hostGroups: hosts, floorElevationY: 0.0)
        XCTAssertEqual(penetrations.count, 5) // 3 conduits + 1 pipe + 1 duct
        let pipePen = penetrations.first { $0.mepRunName == "Main 4\" Pipe" }
        XCTAssertNotNil(pipePen)
        XCTAssertEqual(pipePen?.hostPlaneName, "West Wall")
        XCTAssertEqual(pipePen?.elevationAFFMeters ?? 0, 2.25, accuracy: 0.06)
        XCTAssertNotNil(pipePen?.nearestCornerOffsetMeters)
    }

    func testKeyframePersistenceManifestV14AndMultipartFileStream() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("FieldCaptureV14-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let store = ScanBundleStore(rootDirectory: tempDir)
        let points = SyntheticRoomGenerator.generate(preset: .studioRoom, voxelSize: 0.15, includeOutliers: false, seed: 5)
        let jobsite = JobsiteMetadata(projectName: "Tower B", buildingLevel: "Level 4", roomZone: "Riser 4A", trade: .electrical, fieldNotes: "Pre-pour rough-in")

        let meta = try store.saveNewScan(
            name: "Riser 4A",
            points: points,
            voxelSizeMeters: 0.15,
            deviceModel: "iPhone Pro",
            isSimulated: true,
            jobsite: jobsite
        )
        XCTAssertTrue(FileManager.default.fileExists(atPath: store.thumbnailURL(for: meta.id).path))

        let jpeg = try XCTUnwrap(ScanThumbnailRenderer.renderJPEG(points: points, width: 160, height: 120))
        let kf = PosedKeyframe(
            filename: "keyframe_test.jpg",
            caption: "Conduit Riser Tag",
            imageWidth: 160,
            imageHeight: 120,
            cameraPosition: SIMD3(0, 1.5, 2.0),
            cameraForward: SIMD3(0, 0, -1),
            cameraUp: SIMD3(0, 1, 0),
            transformColumns: Array(repeating: 0, count: 16),
            intrinsicsColumns: Array(repeating: 0, count: 9),
            isHighResHardwarePhoto: false
        )
        try store.saveKeyframes([kf], images: [kf.filename: jpeg], for: meta.id)
        let loadedKF = try store.loadKeyframes(for: meta.id)
        XCTAssertEqual(loadedKF.count, 1)

        let pkg = try ScanUploadPackage.build(
            input: ScanUploadPackage.PackageInput(
                scanMetadata: meta,
                points: points,
                keyframes: loadedKF,
                keyframeDirectoryURL: store.keyframesDirectoryURL(for: meta.id),
                formats: [.plyBinary],
                stagingRoot: tempDir
            )
        )
        XCTAssertEqual(pkg.manifest.schemaVersion, "1.6")
        XCTAssertEqual(pkg.manifest.jobsite.projectName, "Tower B")
        XCTAssertEqual(pkg.manifest.keyframes.count, 1)
        XCTAssertEqual(pkg.manifest.artifacts.count, 3) // PLY + keyframe JPEG + crs.wkt2

        let multipartURL = tempDir.appendingPathComponent("test.multipart")
        let byteSize = try MultipartFileBuilder.writeMultipartFile(package: pkg, boundary: "TestBoundary", to: multipartURL)
        XCTAssertGreaterThan(byteSize, Int64(jpeg.count))

        let streamedData = try Data(contentsOf: multipartURL)
        let textPreview = String(bytes: streamedData.prefix(400), encoding: .utf8) ?? ""
        XCTAssertTrue(textPreview.contains("--TestBoundary"))
        XCTAssertTrue(textPreview.contains("manifest.json"))
    }
}
