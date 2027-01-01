import Foundation
@testable import PointCloudScanner
import simd
import XCTest

final class QAQCPressureTests: XCTestCase {
    func testCommercialStressSuiteScaleNoiseAndAllObjectTypesPresent() {
        let truth = CommercialStressSuiteGenerator.groundTruth()
        let cloud = SyntheticRoomGenerator.generate(preset: .commercialStressSuite, includeOutliers: true, seed: 101)

        // Scale check: ~200k–260k pts covering 12m × 3.4m × 9m
        XCTAssertGreaterThanOrEqual(cloud.count, 200_000)
        XCTAssertLessThanOrEqual(cloud.count, 260_000)

        let bounds = BoundingBox3D.compute(from: cloud)
        XCTAssertGreaterThanOrEqual(bounds.size.x, truth.widthMeters - 0.1)
        XCTAssertGreaterThanOrEqual(bounds.size.y, truth.heightMeters - 0.1)
        XCTAssertGreaterThanOrEqual(bounds.size.z, truth.depthMeters - 0.1)

        // All three confidence tiers populated (core=2, wide RMS noise sheath=1, clutter/glass=0)
        var confCounts = [0, 0, 0]
        var wideNoiseCount = 0
        for pt in cloud {
            confCounts[min(2, Int(pt.confidence))] += 1
            if pt.confidence == 1, pt.z < -4.54, pt.z > -4.60 {
                wideNoiseCount += 1
            }
        }
        XCTAssertGreaterThan(confCounts[0], 8000)
        XCTAssertGreaterThan(confCounts[1], 50000)
        XCTAssertGreaterThan(confCounts[2], 100_000)
        XCTAssertGreaterThan(wideNoiseCount, 500, "Expected aggressive ±5–7 cm RMS noise sheath outside North wall")

        // Verify points exist inside every ground-truth IFC & MEP box/run
        for box in truth.boxes {
            let count = cloud.count {
                $0.x >= box.min.x - 0.05 && $0.x <= box.max.x + 0.05
                    && $0.y >= box.min.y - 0.05 && $0.y <= box.max.y + 0.05
                    && $0.z >= box.min.z - 0.05 && $0.z <= box.max.z + 0.05
            }
            XCTAssertGreaterThan(count, 20, "Missing points for \(box.name)")
        }
        for run in truth.mepRuns {
            let mid = (run.start + run.end) * 0.5
            let searchR = (run.ductSize.map { max($0.x, $0.y) * 0.65 } ?? run.radiusMeters) + 0.08
            let count = cloud.count { simd_distance($0.position, mid) <= searchR + 0.15 }
            XCTAssertGreaterThan(count, 10, "Missing points near \(run.name)")
        }
    }

    func testPlaneNormalAutoOrientationAndAwayFromScannerExtrusionUnderNoise() throws {
        let cloud = SyntheticRoomGenerator.generate(preset: .commercialStressSuite, includeOutliers: true, seed: 101)

        // 1. Verify Revit 8" CMU wall extrusion convention: +Normal away from scanner -> [0, +0.2032]
        let cmuOffsets = RevitWallLocationLine.finishFaceInterior.extrusionOffsets(thicknessMeters: 0.2032)
        XCTAssertEqual(cmuOffsets.minOffset, 0.0, accuracy: 1e-5)
        XCTAssertEqual(cmuOffsets.maxOffset, 0.2032, accuracy: 1e-5)

        // 2. North wall (z = -4.5, true outward normal = (0, 0, -1)) tested with BOTH CW and CCW 3-pt picks
        let northCW: [SIMD3<Float>] = [SIMD3(-3.0, 0.8, -4.5), SIMD3(1.5, 0.8, -4.5), SIMD3(-0.5, 2.4, -4.5)]
        let northCCW: [SIMD3<Float>] = [northCW[0], northCW[2], northCW[1]]
        let fitCW = try SpatialRelationshipEngine.fitPlane(pickedPoints: northCW, mode: .threePoint, in: cloud)
        let fitCCW = try SpatialRelationshipEngine.fitPlane(pickedPoints: northCCW, mode: .threePoint, in: cloud)
        XCTAssertLessThan(fitCW.normal.z, -0.99)
        XCTAssertLessThan(fitCCW.normal.z, -0.99)

        // 3. 5-pt noisy East wall (x = +6.0, true outward normal = (+1, 0, 0))
        let eastPicks: [SIMD3<Float>] = [
            SIMD3(6.0, 0.6, -3.5),
            SIMD3(6.0, 2.3, 0.2),
            SIMD3(6.0, 0.9, 3.5),
            SIMD3(6.05, 1.5, -1.0),
            SIMD3(5.95, 1.8, 1.5),
        ]
        let eastFit = try SpatialRelationshipEngine.fitPlane(pickedPoints: eastPicks, mode: .fivePoint, in: cloud)
        XCTAssertGreaterThan(eastFit.normal.x, 0.99)
        XCTAssertEqual(eastFit.origin.x, 6.0, accuracy: 0.03)

        // 4. 7-pt Floor (y = 0, true outward normal = (0, -1, 0)) & ACT Ceiling (y = 2.95, normal = (0, +1, 0))
        let floorPicks: [SIMD3<Float>] = [
            SIMD3(-1.0, 0.0, 0.0),
            SIMD3(2.0, 0.0, 1.0),
            SIMD3(4.0, 0.0, -2.0),
            SIMD3(1.0, -0.04, 2.0),
            SIMD3(3.0, 0.04, 0.5),
            SIMD3(0.5, -0.06, -1.5),
            SIMD3(2.5, 0.06, -1.0),
        ]
        let floorFit = try SpatialRelationshipEngine.fitPlane(pickedPoints: floorPicks, mode: .sevenPoint, in: cloud)
        XCTAssertLessThan(floorFit.normal.y, -0.99)

        let ceilPicks: [SIMD3<Float>] = [
            SIMD3(0.5, 2.95, -1.0),
            SIMD3(3.5, 2.95, 1.0),
            SIMD3(2.0, 2.95, 3.0),
            SIMD3(1.2, 2.99, 0.0),
            SIMD3(4.2, 2.91, 2.0),
        ]
        let ceilFit = try SpatialRelationshipEngine.fitPlane(pickedPoints: ceilPicks, mode: .fivePoint, in: cloud)
        XCTAssertGreaterThan(ceilFit.normal.y, 0.99)

        // 5. Interior partition wall oriented away from viewer eye position
        let partPicks: [SIMD3<Float>] = [
            SIMD3(-1.8, 0.8, -4.0),
            SIMD3(-1.8, 2.2, -3.2),
            SIMD3(-1.8, 1.1, -1.3),
        ]
        var partFit = try SpatialRelationshipEngine.fitPlane(pickedPoints: partPicks, mode: .threePoint, in: cloud)
        // Force viewer on +X side of partition wall -> +normal must point into -X
        SpatialRelationshipEngine.orientPlanarSelection(&partFit, in: cloud, viewerPosition: SIMD3(2.0, 1.6, -2.5))
        XCTAssertLessThan(partFit.normal.x, -0.95)
        // Force viewer on -X side (inside mech closet) -> +normal must point into +X
        SpatialRelationshipEngine.orientPlanarSelection(&partFit, in: cloud, viewerPosition: SIMD3(-4.0, 1.6, -2.5))
        XCTAssertGreaterThan(partFit.normal.x, 0.95)
    }

    func testIntegrityAutoCleanupStripsNoiseWhilePreservingThinStructures() {
        let fullCloud = SyntheticRoomGenerator.generate(preset: .commercialStressSuite, includeOutliers: true, seed: 101)
        // Focus on the mechanical closet volume so the test runs briskly while covering walls, pipe, conduit bank, and clutter
        let mechSubset = fullCloud.filter { $0.x >= -6.4 && $0.x <= -1.4 && $0.z >= -4.8 && $0.z <= -0.6 }
        let report = IntegrityAutoCleaner.analyze(points: mechSubset, config: AutoCleanupConfig())

        let clutterInSubset = mechSubset.count { $0.confidence == 0 }
        let keptClutter = report.keptIndices.count { mechSubset[$0].confidence == 0 }
        XCTAssertGreaterThan(clutterInSubset, 200)
        // Overall conf-0 now includes dense 350-pt multipath blobs & continuous ±6.8–9.5 cm Gaussian wall tails
        XCTAssertLessThan(Double(keptClutter) / Double(clutterInSubset), 0.55, "Auto-Cleanup should strip >=45% of total conf-0 noise including dense multipath blobs")

        // Sparse isolated free-space clutter (away from walls, equipment & localized multipath blob cores) should strip >=85%
        let blobCenters: [SIMD3<Float>] = [
            SIMD3(-5.8, 0.9, -4.3),
            SIMD3(-1.8, 1.1, -2.1),
            SIMD3(-4.4, 1.5, -3.2),
        ]
        let freeSpaceClutter = mechSubset.enumerated().filter { _, pt in
            let nearBlob = blobCenters.contains { simd_distance(pt.position, $0) < 0.70 }
            return !nearBlob
                && pt.confidence == 0
                && pt.x > -5.85 && pt.x < -1.95
                && pt.z > -4.35 && pt.z < -1.05
                && pt.y > 0.25 && pt.y < 3.20
        }
        let keptSet = Set(report.keptIndices)
        let keptFreeSpace = freeSpaceClutter.count { keptSet.contains($0.offset) }
        if !freeSpaceClutter.isEmpty {
            XCTAssertLessThanOrEqual(
                Double(keptFreeSpace) / Double(freeSpaceClutter.count),
                0.15,
                "Expected >=85% of isolated free-space clutter stripped"
            )
        }

        let highConfInSubset = mechSubset.count { $0.confidence == 2 }
        let keptHighConf = report.keptIndices.count { mechSubset[$0].confidence == 2 }
        XCTAssertGreaterThan(Double(keptHighConf) / Double(highConfInSubset), 0.92, "High-confidence walls/pipes/conduits must be preserved")
    }

    func testGroundTruthOpeningAndMEPExtractionUnderWideRMSNoise() throws {
        let cloud = SyntheticRoomGenerator.generate(preset: .commercialStressSuite, includeOutliers: true, seed: 101)

        // Fit North Exterior Wall (z = -4.5) and verify both windows (1.80m and 2.00m wide) are detected
        let northPicks: [SIMD3<Float>] = [
            SIMD3(-4.5, 0.8, -4.5),
            SIMD3(-2.0, 2.5, -4.5),
            SIMD3(2.0, 0.5, -4.5),
            SIMD3(5.0, 2.0, -4.52),
            SIMD3(0.4, 0.5, -4.48),
        ]
        var northWall = try SpatialRelationshipEngine.fitPlane(pickedPoints: northPicks, mode: .fivePoint, in: cloud)
        northWall.ap1Offset = -0.06
        northWall.ap2Offset = 0.06
        SpatialRelationshipEngine.evaluateMembership(for: &northWall, in: cloud)

        let openings = WallOpeningDetector.detectOpenings(on: northWall, in: cloud, wallName: "North Exterior Wall", floorElevationY: 0.0)
        XCTAssertGreaterThanOrEqual(openings.count, 2)
        let widths = openings.map(\.widthMeters).sorted()
        XCTAssertTrue(widths.contains { abs($0 - 1.80) < 0.25 }, "Expected ~1.80m window on North wall, got \(widths)")
        XCTAssertTrue(widths.contains { abs($0 - 2.00) < 0.25 }, "Expected ~2.00m window on North wall, got \(widths)")

        // Fit 4" Chilled Water Pipe (radius = 0.057m, y = 2.35, z = -3.1)
        let pipeSeeds: [SIMD3<Float>] = [
            SIMD3(-3.0, 2.35 + 0.057, -3.1),
            SIMD3(-1.0, 2.35 - 0.057, -3.1),
            SIMD3(1.0, 2.35, -3.1 + 0.057),
            SIMD3(2.5, 2.35, -3.1 - 0.057),
        ]
        let pipeFit = try MEPPrimitiveEngine.fitCylinder(pickedPoints: pipeSeeds, in: cloud, semanticClass: .pipe, floorElevationY: 0.0)
        XCTAssertEqual(pipeFit.radiusMeters, 0.057, accuracy: 0.015)

        // Fit Rectangular Supply Duct (0.55m W x 0.35m H, y = 2.55, z = -2.0)
        let ductSeeds: [SIMD3<Float>] = [
            SIMD3(-2.5, 2.55 - 0.175, -2.0),
            SIMD3(0.0, 2.55 + 0.175, -2.0),
            SIMD3(2.0, 2.55, -2.0 + 0.275),
            SIMD3(3.0, 2.55, -2.0 - 0.275),
        ]
        let ductFit = try MEPPrimitiveEngine.fitRectangularDuct(pickedPoints: ductSeeds, in: cloud, floorElevationY: 0.0)
        let dDims = [ductFit.widthMeters, ductFit.heightMeters].sorted()
        XCTAssertEqual(dDims[0], 0.35, accuracy: 0.08)
        XCTAssertEqual(dDims[1], 0.55, accuracy: 0.08)
    }

    func testEndToEndISO10303IFC4STEPAndLAS14WKT2Fidelity() throws {
        var crs = SpatialReferenceSystem()
        crs.applyPreset(.nad83CAZone3ftUS)
        crs.mapConversion.eastings = 6_012_345.0
        crs.mapConversion.northings = 2_134_567.0
        crs.loGeoRefLevel = .loGeoRef50

        let jobsite = JobsiteMetadata(
            projectName: "Commercial QA Suite",
            buildingLevel: "Level 1",
            roomZone: "Mech & Remodel",
            trade: .mechanical,
            formaContext: FormaProjectContext(formaProjectName: "Forma QA Hub", revitCloudModelName: "QA_Central.rvt")
        )
        let pts = [
            PointVertex(x: -6, y: 0, z: -4.5, r: 200, g: 200, b: 200, confidence: 2),
            PointVertex(x: 6, y: 3.4, z: 4.5, r: 200, g: 200, b: 200, confidence: 2),
        ]
        let meta = ScanMetadata(
            name: "QA Floorplate",
            voxelSizeMeters: 0.03,
            rawPointCount: pts.count,
            bounds: BoundingBox3D.compute(from: pts),
            spatialReference: crs,
            jobsite: jobsite
        )

        // 8" CMU North Wall (scanned at z = -4.5, +normal = (0, 0, -1) in ARKit -> (0, +1, 0) in Z-Up!)
        let wallID = UUID()
        var wallSummary = PlanarObjectSummary(
            origin: SIMD3(0, 1.7, -4.5),
            normal: SIMD3(0, 0, -1),
            widthMeters: 12.0,
            heightMeters: 3.4,
            depthThicknessMeters: 0.04
        )
        wallSummary.setLocalFrame(axisU: SIMD3(-1, 0, 0), axisV: SIMD3(0, 1, 0), uRange: -6 ... 6, vRange: -1.7 ... 1.7)
        var wallProfile = IFCBIMProfile.makeDefault(
            context: IFCBIMProfile.BuildContext(
                groupID: wallID,
                semanticClass: .wall,
                sequenceIndex: 1,
                planeSummary: wallSummary,
                jobsite: jobsite,
                floorElevationY: 0.0,
                deductedOpeningAreaSqM: 2.34
            )
        )
        wallProfile.applyAssemblyPreset(.cmu8)
        wallProfile.refreshWallQuantities(from: wallSummary, deductedOpeningAreaSqM: 2.34)
        let wallGroup = PointGroup(id: wallID, name: "IfcWall [SOLIDWALL] - W-01", semanticClass: .wall, pointCount: 5000, planeSummary: wallSummary, bimProfile: wallProfile)

        // 6" Concrete Floor Slab (normal = (0, -1, 0) ARKit -> (0, 0, -1) Z-Up -> extrudes downward [-0.1524, 0])
        var floorSummary = PlanarObjectSummary(origin: SIMD3(0, 0, 0), normal: SIMD3(0, -1, 0), widthMeters: 12.0, heightMeters: 9.0, depthThicknessMeters: 0.03)
        floorSummary.setLocalFrame(axisU: SIMD3(1, 0, 0), axisV: SIMD3(0, 0, 1), uRange: -6 ... 6, vRange: -4.5 ... 4.5)
        let floorGroup = PointGroup(name: "IfcSlab [FLOOR] - FL-01", semanticClass: .floor, pointCount: 8000, planeSummary: floorSummary)

        // ACT Ceiling (normal = (0, +1, 0) ARKit -> (0, 0, +1) Z-Up -> extrudes upward [2.95, 3.00])
        var ceilSummary = PlanarObjectSummary(origin: SIMD3(0, 2.95, 0), normal: SIMD3(0, 1, 0), widthMeters: 7.8, heightMeters: 9.0, depthThicknessMeters: 0.05)
        ceilSummary.setLocalFrame(axisU: SIMD3(1, 0, 0), axisV: SIMD3(0, 0, -1), uRange: -3.9 ... 3.9, vRange: -4.5 ... 4.5)
        let ceilGroup = PointGroup(name: "IfcCovering [CEILING] - CL-01", semanticClass: .ceiling, pointCount: 6000, planeSummary: ceilSummary)

        let pipe = MEPRunPrimitive3D(
            name: "4\" CHW Pipe",
            semanticClass: .pipe,
            kind: .cylinder,
            start: SIMD3(-4.2, 2.35, -3.1),
            end: SIMD3(3.8, 2.35, -3.1),
            axis: SIMD3(1, 0, 0),
            radiusMeters: 0.057,
            widthMeters: 0.114,
            heightMeters: 0.114,
            centerlineElevationAFFMeters: 2.35,
            bottomElevationAFFMeters: 2.293,
            pointCount: 600,
            tradeSizeLabel: "4\""
        )

        let ctx = BIMExportContext(metadata: meta, groups: [wallGroup, floorGroup, ceilGroup], mepRuns: [pipe])
        let tree = BIMAssemblyTreeBuilder.build(from: ctx)

        // Verify exact +Normal extrusion origins in shared BIMAssemblyTree:
        // ARKit (0, y, -4.5) -> Z-Up (0, +4.5, y); +normal (0, 0, -1) ARKit -> (0, +1, 0) Z-Up; +0.2032/2 = +0.1016 -> Y = +4.6016
        let wallNode = try XCTUnwrap(tree.elements.first { $0.id == wallID })
        XCTAssertEqual(wallNode.worldPlacement.origin.y, 4.6016, accuracy: 0.002)

        let floorNode = try XCTUnwrap(tree.elements.first { $0.semanticClass == .floor })
        XCTAssertEqual(floorNode.worldPlacement.origin.z, -0.1524, accuracy: 0.002)

        let ceilNode = try XCTUnwrap(tree.elements.first { $0.semanticClass == .ceiling })
        XCTAssertEqual(ceilNode.worldPlacement.origin.z, 2.95, accuracy: 0.002)

        // Verify IFC4, STEP AP242, and LAS 1.4 WKT2 VLR 2112 outputs
        let ifcText = try XCTUnwrap(String(bytes: IFC4Exporter.encode(context: ctx), encoding: .utf8))
        XCTAssertTrue(ifcText.contains("FILE_SCHEMA(('IFC4'));"))
        XCTAssertTrue(ifcText.contains("IFCPROJECTEDCRS('EPSG:2227'"))
        XCTAssertTrue(ifcText.contains("Pset_FormaProjectContext"))
        XCTAssertTrue(ifcText.contains("Pset_APSAutomationReadiness"))
        XCTAssertTrue(ifcText.contains("4.6016"))

        let stepText = try XCTUnwrap(String(bytes: STEPAP242Exporter.encode(context: ctx), encoding: .utf8))
        XCTAssertTrue(stepText.contains("AP242_MANAGED_MODEL_BASED_3D_ENGINEERING"))
        XCTAssertTrue(stepText.contains("MANIFOLD_SOLID_BREP"))
        XCTAssertTrue(stepText.contains("CYLINDRICAL_SURFACE"))
        XCTAssertNotNil(stepText.range(of: #"4601\.[56]"#, options: .regularExpression), "Expected +101.6mm wall shift (4601.5–4601.6mm) in STEP AP242")

        let lasData = LASExporter.encode(points: pts, spatialReference: crs)
        let globalEncoding = lasData.subdata(in: 6 ..< 8).withUnsafeBytes { $0.load(as: UInt16.self).littleEndian }
        XCTAssertEqual(globalEncoding & 0x0010, 0x0010)
        let vlrRecordID = lasData.subdata(in: 393 ..< 395).withUnsafeBytes { $0.load(as: UInt16.self).littleEndian }
        XCTAssertEqual(vlrRecordID, 2112)
    }

    func testOperationalCaptureFaultInjectionStateGuards() {
        var config = CaptureConfiguration()
        config.enableVelocityGate = true
        config.maxLinearSpeedMetersPerSec = 1.2
        config.enableFlyingPixelFilter = true
        config.lowLightThresholdLumens = 220

        let t0 = matrix_identity_float4x4
        var tFast = matrix_identity_float4x4
        tFast.columns.3.x = 0.5 // 0.5m in 0.1s = 5.0 m/s -> smear!
        let decision = CaptureFrameFilters.evaluatePoseMotion(
            sample: PoseMotionSample(
                previousTransform: t0,
                lastIngestedTransform: t0,
                currentTransform: tFast,
                dtFrame: 0.1,
                timeSinceLastIngest: 0.1
            ),
            config: config
        )
        if case .skipVelocityTooFast = decision {
            // Expected
        } else {
            XCTFail("Expected velocity gate skip, got \(decision)")
        }

        XCTAssertTrue(CaptureFrameFilters.isFlyingPixel(centerDepth: 1.5, neighbors: [1.5, 2.8, 1.52, 1.49], config: config))
        XCTAssertFalse(CaptureFrameFilters.isFlyingPixel(centerDepth: 1.5, neighbors: [1.5, 1.52, 1.48, 1.51], config: config))
        XCTAssertTrue(CaptureFrameFilters.isLowLight(ambientIntensityLumens: 110, config: config))

        let quality = CaptureQualitySummary(lightingQuality: .lowLightUntextured, captureProfileName: CaptureProfile.standardRoom.rawValue)
        XCTAssertFalse(quality.isTexturedMeshEligible)
    }
}
