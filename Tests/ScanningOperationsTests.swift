import Foundation
@testable import PointCloudScanner
import simd
import XCTest

final class ScanningOperationsTests: XCTestCase {
    func testCaptureProfilesTuneVoxelStrideAndRange() {
        let mep = CaptureProfile.detailMEP.makeConfiguration(pointBudgetLimit: 1_200_000)
        XCTAssertEqual(mep.voxelSizeMeters, 0.01)
        XCTAssertEqual(mep.pixelStride, 1)
        XCTAssertEqual(mep.maxDepthMeters, 3.0)
        XCTAssertEqual(mep.pointBudgetLimit, 1_200_000)

        let room = CaptureProfile.standardRoom.makeConfiguration(pointBudgetLimit: 600_000)
        XCTAssertEqual(room.voxelSizeMeters, 0.02)
        XCTAssertEqual(room.pixelStride, 2)
        XCTAssertEqual(room.maxDepthMeters, 4.5)

        let large = CaptureProfile.largeSpace.makeConfiguration(pointBudgetLimit: 600_000)
        XCTAssertEqual(large.voxelSizeMeters, 0.04)
        XCTAssertEqual(large.maxDepthMeters, 5.0)
    }

    func testVelocityAndPoseDeltaGates() {
        let config = CaptureConfiguration()
        var t0 = matrix_identity_float4x4
        t0.columns.3 = SIMD4<Float>(0, 0, 0, 1)

        // Normal walking pace (~0.4 m/s) -> ingest
        var tWalk = t0
        tWalk.columns.3 = SIMD4<Float>(0.10, 0, 0, 1)
        let normalDecision = CaptureFrameFilters.evaluatePoseMotion(
            sample: PoseMotionSample(previousTransform: t0, lastIngestedTransform: t0, currentTransform: tWalk, dtFrame: 0.25, timeSinceLastIngest: 0.25),
            config: config
        )
        XCTAssertEqual(normalDecision, .ingest)

        // Fast linear whip (3.0 m/s) -> skipVelocityTooFast
        var tFast = t0
        tFast.columns.3 = SIMD4<Float>(0.15, 0, 0, 1)
        let fastDecision = CaptureFrameFilters.evaluatePoseMotion(
            sample: PoseMotionSample(previousTransform: t0, lastIngestedTransform: t0, currentTransform: tFast, dtFrame: 0.05, timeSinceLastIngest: 0.05),
            config: config
        )
        if case .skipVelocityTooFast = fastDecision {
            // expected
        } else {
            XCTFail("Expected skipVelocityTooFast, got \(fastDecision)")
        }

        // Fast yaw whip (~180 deg/s) -> skipVelocityTooFast
        let rad = Float(9.0 * .pi / 180.0)
        var tRot = matrix_identity_float4x4
        tRot.columns.0 = SIMD4<Float>(cos(rad), 0, sin(rad), 0)
        tRot.columns.2 = SIMD4<Float>(-sin(rad), 0, cos(rad), 0)
        let rotDecision = CaptureFrameFilters.evaluatePoseMotion(
            sample: PoseMotionSample(previousTransform: t0, lastIngestedTransform: t0, currentTransform: tRot, dtFrame: 0.05, timeSinceLastIngest: 0.05),
            config: config
        )
        if case .skipVelocityTooFast = rotDecision {
            // expected
        } else {
            XCTFail("Expected angular skipVelocityTooFast, got \(rotDecision)")
        }

        // Stationary < heartbeat -> skipPoseUnchanged
        let stillDecision = CaptureFrameFilters.evaluatePoseMotion(
            sample: PoseMotionSample(previousTransform: t0, lastIngestedTransform: t0, currentTransform: t0, dtFrame: 0.033, timeSinceLastIngest: 0.2),
            config: config
        )
        XCTAssertEqual(stillDecision, .skipPoseUnchanged)

        // Stationary >= heartbeat -> ingest (fill-in)
        let heartbeatDecision = CaptureFrameFilters.evaluatePoseMotion(
            sample: PoseMotionSample(previousTransform: t0, lastIngestedTransform: t0, currentTransform: t0, dtFrame: 0.033, timeSinceLastIngest: 0.85),
            config: config
        )
        XCTAssertEqual(heartbeatDecision, .ingest)
    }

    func testFlyingPixelLowLightAndThermalFilters() {
        let config = CaptureConfiguration()
        // Flat wall (tiny jitter) passes
        XCTAssertFalse(CaptureFrameFilters.isFlyingPixel(centerDepth: 2.0, neighbors: [1.99, 2.01, 2.0, 2.02], config: config))
        // Pipe-to-wall silhouette jump (1.2 m pipe next to 2.5 m wall) rejected
        XCTAssertTrue(CaptureFrameFilters.isFlyingPixel(centerDepth: 1.8, neighbors: [1.2, 2.5, 1.8, 1.81], config: config))

        // Low-light check
        XCTAssertTrue(CaptureFrameFilters.isLowLight(ambientIntensityLumens: 120.0, config: config))
        XCTAssertFalse(CaptureFrameFilters.isLowLight(ambientIntensityLumens: 650.0, config: config))

        // Thermal pacing
        XCTAssertEqual(CaptureFrameFilters.thermalAdjustedStride(baseStride: 1, thermalState: .nominal), 1)
        XCTAssertEqual(CaptureFrameFilters.thermalAdjustedStride(baseStride: 1, thermalState: .serious), 3)
        XCTAssertEqual(CaptureFrameFilters.thermalAdjustedStride(baseStride: 2, thermalState: .critical), 4)
    }

    func testVoxelGridDepthWeightingBudgetCapAndIncrementalPatches() {
        var grid = SpatialVoxelGrid(voxelSize: 0.10)

        // Far low-confidence reading at x=0.09 (depth 4.0m)
        grid.insert(PointVertex(x: 0.09, y: 0.0, z: 0.0, r: 255, g: 0, b: 0, confidence: 0), sensorDepthMeters: 4.0)
        // Close high-confidence reading at x=0.01 (depth 0.8m) in the same voxel
        grid.insert(PointVertex(x: 0.01, y: 0.0, z: 0.0, r: 0, g: 255, b: 0, confidence: 2), sensorDepthMeters: 0.8)

        let pts = grid.extractPoints()
        XCTAssertEqual(pts.count, 1)
        // Close high-confidence reading (weight ~4.69) must dominate far low-confidence reading (weight ~0.0625)
        XCTAssertLessThan(pts[0].x, 0.015)
        XCTAssertGreaterThan(pts[0].g, 240)
        XCTAssertEqual(pts[0].confidence, 2)

        // Verify incremental patch batch matches extractPoints()
        let batch = grid.consumePendingPatchBatch()
        XCTAssertEqual(batch?.totalCount, 1)
        XCTAssertEqual(batch?.patches.count, 1)
        XCTAssertEqual(batch?.patches.first?.vertex, pts[0])
        XCTAssertNil(grid.consumePendingPatchBatch())

        // Verify hard slot cap
        var capped = SpatialVoxelGrid(voxelSize: 0.05)
        XCTAssertNotNil(capped.insert(PointVertex(x: 0.0, y: 0, z: 0, r: 255, g: 255, b: 255), sensorDepthMeters: 1.0, maxSlots: 2))
        XCTAssertNotNil(capped.insert(PointVertex(x: 0.2, y: 0, z: 0, r: 255, g: 255, b: 255), sensorDepthMeters: 1.0, maxSlots: 2))
        XCTAssertNil(capped.insert(PointVertex(x: 0.4, y: 0, z: 0, r: 255, g: 255, b: 255), sensorDepthMeters: 1.0, maxSlots: 2))
        XCTAssertEqual(capped.count, 2)
    }

    func testCaptureQualitySummaryLegacyDecodeAndManifest() throws {
        let quality = CaptureQualitySummary(
            lightingQuality: .lowLightUntextured,
            minAmbientIntensityLumens: 85.0,
            averageAmbientIntensityLumens: 140.0,
            lowLightFrameRatio: 0.82,
            captureProfileName: CaptureProfile.detailMEP.rawValue,
            usedGravityAndHeading: true,
            flyingPixelsRejectedCount: 1240,
            velocityFramesSkippedCount: 14,
            poseDeltaFramesSkippedCount: 62,
            reachedPointBudgetLimit: false,
            peakThermalState: "Fair"
        )
        XCTAssertFalse(quality.isTexturedMeshEligible)

        let pts = [PointVertex(x: 0, y: 1, z: 0, r: 100, g: 100, b: 100, confidence: 2)]
        let meta = ScanMetadata(
            name: "Dark Plenum",
            voxelSizeMeters: 0.01,
            rawPointCount: 1,
            bounds: BoundingBox3D.compute(from: pts),
            captureQuality: quality
        )

        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("ScanOps-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }
        let pkg = try ScanUploadPackage.build(
            input: ScanUploadPackage.PackageInput(scanMetadata: meta, points: pts, formats: [.plyBinary], stagingRoot: tempDir)
        )
        XCTAssertEqual(pkg.manifest.captureQuality?.lightingQuality, .lowLightUntextured)
        XCTAssertEqual(pkg.manifest.captureQuality?.isTexturedMeshEligible, false)
        XCTAssertEqual(pkg.manifest.captureQuality?.flyingPixelsRejectedCount, 1240)
    }

    func testPhaseBPhysicsGatesAndRangeCoaching() {
        let roomCfg = CaptureProfile.standardRoom.makeConfiguration()

        // 1. Sensor rim mask rejects outer 6% border, accepts center
        XCTAssertFalse(CaptureFrameFilters.isInsideSensorRim(col: 2, row: 96, size: (256, 192), borderFraction: roomCfg.sensorRimBorderFraction))
        XCTAssertTrue(CaptureFrameFilters.isInsideSensorRim(col: 128, row: 96, size: (256, 192), borderFraction: roomCfg.sensorRimBorderFraction))

        // 2. Raw-vs-smooth temporal lag / glass multipath guard
        XCTAssertTrue(CaptureFrameFilters.isRawSmoothDisagreement(
            RawSmoothComparison(rawDepth: 1.80, smoothedDepth: 1.50, rawConfidence: 2),
            config: roomCfg
        ))
        XCTAssertTrue(CaptureFrameFilters.isRawSmoothDisagreement(
            RawSmoothComparison(rawDepth: 1.50, smoothedDepth: 1.50, rawConfidence: 0),
            config: roomCfg
        ))
        XCTAssertFalse(CaptureFrameFilters.isRawSmoothDisagreement(
            RawSmoothComparison(rawDepth: 1.51, smoothedDepth: 1.50, rawConfidence: 2),
            config: roomCfg
        ))

        // 3. Grazing-angle cos(incidence): head-on wall ≈ 1.0, oblique ramp < minCosIncidence
        let headOn = DepthNormalSample(
            centerCam: SIMD3(0, 0, 2.0),
            leftCam: SIMD3(-0.02, 0, 2.0),
            rightCam: SIMD3(0.02, 0, 2.0),
            upCam: SIMD3(0, -0.02, 2.0),
            downCam: SIMD3(0, 0.02, 2.0)
        )
        let headEst = CaptureFrameFilters.computeLocalCosIncidence(headOn)
        XCTAssertGreaterThan(headEst?.cosIncidence ?? 0, 0.99)

        let grazing = DepthNormalSample(
            centerCam: SIMD3(0, 0, 2.0),
            leftCam: SIMD3(-0.02, 0, 1.85),
            rightCam: SIMD3(0.02, 0, 2.15),
            upCam: SIMD3(0, -0.02, 2.0),
            downCam: SIMD3(0, 0.02, 2.0)
        )
        let grazEst = CaptureFrameFilters.computeLocalCosIncidence(grazing)
        XCTAssertLessThan(grazEst?.cosIncidence ?? 1, roomCfg.minCosIncidence)

        // 4. Range coaching zones
        XCTAssertEqual(CaptureFrameFilters.evaluateRangeZone(medianDepthMeters: 0.5), .tooClose)
        XCTAssertEqual(CaptureFrameFilters.evaluateRangeZone(medianDepthMeters: 1.8), .optimal)
        XCTAssertEqual(CaptureFrameFilters.evaluateRangeZone(medianDepthMeters: 3.9), .far)
        XCTAssertEqual(CaptureFrameFilters.evaluateRangeZone(medianDepthMeters: nil), .unknown)
    }

    func testThermalMitigationPolicyAndZeroAllocFlyingPixel() {
        let nominal = ThermalMitigationPolicy.evaluate(thermalState: .nominal, isLowPowerMode: false)
        XCTAssertEqual(nominal.preferredLiveFPS, 60)
        XCTAssertTrue(nominal.allowMeshClassification)
        XCTAssertEqual(nominal.torchMaxLevel, 1.0)
        XCTAssertNil(nominal.bannerMessage)

        let lowPower = ThermalMitigationPolicy.evaluate(thermalState: .nominal, isLowPowerMode: true)
        XCTAssertEqual(lowPower.preferredLiveFPS, 30)
        XCTAssertFalse(lowPower.allowMeshClassification)
        XCTAssertNotNil(lowPower.bannerMessage)

        let fair = ThermalMitigationPolicy.evaluate(thermalState: .fair, isLowPowerMode: false)
        XCTAssertEqual(fair.preferredLiveFPS, 30)
        XCTAssertEqual(fair.minimumDepthStride, 2)
        XCTAssertEqual(fair.torchMaxLevel, 0.65)
        XCTAssertFalse(fair.allowLiveWireframeOverlay)

        let serious = ThermalMitigationPolicy.evaluate(thermalState: .serious, isLowPowerMode: false)
        XCTAssertEqual(serious.preferredLiveFPS, 20)
        XCTAssertEqual(serious.minimumDepthStride, 3)
        XCTAssertFalse(serious.allowSceneMesh)
        XCTAssertFalse(serious.allowAutoShutter)
        XCTAssertEqual(serious.torchMaxLevel, 0.35)

        let critical = ThermalMitigationPolicy.evaluate(thermalState: .critical, isLowPowerMode: false)
        XCTAssertEqual(critical.preferredLiveFPS, 0)
        XCTAssertTrue(critical.shouldEmergencyPauseAndSnapshot)
        XCTAssertEqual(critical.torchMaxLevel, 0.0)

        let cfg = CaptureConfiguration()
        XCTAssertFalse(CaptureFrameFilters.isFlyingPixel(
            centerDepth: 2.0,
            neighbors4: SIMD4(1.99, 2.01, 2.0, 2.02),
            config: cfg
        ))
        XCTAssertTrue(CaptureFrameFilters.isFlyingPixel(
            centerDepth: 1.8,
            neighbors4: SIMD4(1.2, 2.5, 1.8, 1.81),
            config: cfg
        ))
    }

    func testMetricHEICKeyframeEncodingAndObjectCaptureConfigSummary() throws {
        // Synthesize tiny 16x16 RGB CGImage + 16x16 Float32 depth CVPixelBuffer
        let size = 16
        var pixels = [UInt8](repeating: 180, count: size * size * 4)
        for i in stride(from: 3, to: pixels.count, by: 4) { pixels[i] = 255 }
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let cgImage = try XCTUnwrap(pixels.withUnsafeMutableBytes { raw -> CGImage? in
            CGContext(
                data: raw.baseAddress,
                width: size,
                height: size,
                bitsPerComponent: 8,
                bytesPerRow: size * 4,
                space: colorSpace,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )?.makeImage()
        })

        var depthBuffer: CVPixelBuffer?
        let status = CVPixelBufferCreate(
            nil,
            size,
            size,
            kCVPixelFormatType_DepthFloat32,
            nil,
            &depthBuffer
        )
        XCTAssertEqual(status, kCVReturnSuccess)
        if let db = depthBuffer {
            CVPixelBufferLockBaseAddress(db, [])
            if let base = CVPixelBufferGetBaseAddress(db) {
                let ptr = base.assumingMemoryBound(to: Float32.self)
                let rowFloats = CVPixelBufferGetBytesPerRow(db) / MemoryLayout<Float32>.stride
                for r in 0 ..< size {
                    for c in 0 ..< size {
                        ptr[r * rowFloats + c] = 2.0
                    }
                }
            }
            CVPixelBufferUnlockBaseAddress(db, [])
        }

        let encoded = try XCTUnwrap(MetricKeyframeEncoder.encodeHEIC(
            cgImage: cgImage,
            depthBuffer: depthBuffer,
            gravity: SIMD3(0, -1, 0),
            orientation: 6
        ))
        XCTAssertGreaterThan(encoded.data.count, 0)
        if encoded.fileExtension == "heic" {
            XCTAssertTrue(encoded.hasEmbeddedDepth)
            let src = try XCTUnwrap(CGImageSourceCreateWithData(encoded.data as CFData, nil))
            let aux = CGImageSourceCopyAuxiliaryDataInfoAtIndex(src, 0, kCGImageAuxiliaryDataTypeDepth) as? [CFString: Any]
            XCTAssertNotNil(aux?[kCGImageAuxiliaryDataInfoData])
        }

        // Verify ObjectCaptureSession config rules
        let root = URL(fileURLWithPath: "/tmp/oc_test")
        let onDevice = ObjectCaptureSessionConfigSummary.make(targetMode: .onDevice, rootDirectory: root)
        XCTAssertFalse(onDevice.isOverCaptureEnabled)
        XCTAssertTrue(onDevice.respectsOnDeviceImageLimit)
        let offload = ObjectCaptureSessionConfigSummary.make(targetMode: .offloadMacCloud, rootDirectory: root)
        XCTAssertTrue(offload.isOverCaptureEnabled)
        XCTAssertFalse(offload.respectsOnDeviceImageLimit)
    }

    @MainActor
    func testNonPlanarRoomPlanGroupRendersWireframeAndSynthesizesPolygonFloor() {
        let cabGroup = PointGroup(
            name: "IfcFurniture [USERDEFINED] - CW-01",
            semanticClass: .object,
            primitiveKind: .plane,
            pointCount: 24,
            bounds: BoundingBox3D(min: SIMD3(1, 0, 1), max: SIMD3(2, 0.9, 1.6)),
            planeSummary: nil
        )
        var snapshot = RenderSceneSnapshot()
        snapshot.classifiedGroups = [cabGroup]
        snapshot.selectedBIMTarget = .group(cabGroup.id)
        let overlays = SceneOverlayGeometryBuilder.buildOverlays(from: snapshot)
        XCTAssertGreaterThanOrEqual(overlays.lines.count, 24)
        XCTAssertFalse(overlays.triangles.isEmpty)

        let lPoly: [SIMD3<Float>] = [
            SIMD3(-2.0, -2.0, 0),
            SIMD3(2.0, -2.0, 0),
            SIMD3(2.0, 0.0, 0),
            SIMD3(0.0, 0.0, 0),
            SIMD3(0.0, 2.0, 0),
            SIMD3(-2.0, 2.0, 0),
        ]
        let fPrior = RoomPlanPriorObject(
            category: "floor",
            center: .zero,
            dimensions: .zero,
            polygonCorners: lPoly
        )
        let pts = RoomPlanHybridBridge.synthesizeSurfacePoints(from: [fPrior], spacingMeters: 0.25)
        XCTAssertFalse(pts.isEmpty)
        // Upper-right notch (x > 0.2, y > 0.2) must be excluded by polygonCorners mask
        XCTAssertFalse(pts.contains { $0.x > 0.2 && $0.y > 0.2 })
    }

    func testCaptureFinalizationStateLifecycleAndHandoffSummary() {
        var steps = CaptureFinalizationState.initialSteps(for: .roomPlanPass, roomElementCount: 15)
        XCTAssertEqual(steps.count, 3)
        XCTAssertEqual(steps[0].status, .active)
        XCTAssertEqual(steps[1].status, .pending)
        XCTAssertTrue(steps[1].title.contains("15"))

        steps = CaptureFinalizationState.updatingStep(steps, id: "worldmap", status: .completed, detail: "Locked (1.2 MB)")
        XCTAssertEqual(steps[0].status, .completed)
        XCTAssertEqual(steps[0].detail, "Locked (1.2 MB)")

        let processing = CaptureFinalizationPhase.processing(mode: .roomPlanPass, startedAt: Date(), steps: steps, canSkipBeautify: false)
        XCTAssertTrue(processing.isPresented)
        XCTAssertFalse(CaptureFinalizationPhase.idle.isPresented)

        let summary = CaptureFinalizationSummary(
            mode: .roomPlanPass,
            wallCount: 6,
            openingCount: 3,
            fixtureCount: 6,
            pointCount: 14500,
            worldMapBytes: 1_250_000,
            elapsedSeconds: 2.8
        )
        XCTAssertTrue(summary.hasWorldMap)
        let handoff = CaptureFinalizationPhase.readyForHandoff(summary: summary, steps: steps)
        XCTAssertTrue(handoff.isPresented)

        let noMapSummary = CaptureFinalizationSummary(mode: .roomPlanPass, worldMapBytes: 0)
        XCTAssertFalse(noMapSummary.hasWorldMap)
    }

    @MainActor
    func testLiDARCaptureManagerStopCaptureSimulatedProducesHandoffState() {
        let manager = LiDARCaptureManager()
        XCTAssertEqual(manager.finalizationPhase, .idle)

        let done = expectation(description: "stopCapture completes")
        manager.stopCapture { points in
            XCTAssertTrue(points.isEmpty)
            done.fulfill()
        }
        wait(for: [done], timeout: 2.0)

        if case let .failed(mode, _) = manager.finalizationPhase {
            XCTAssertEqual(mode, .lidarCloud)
        } else {
            XCTFail("Expected .failed phase when stopping simulated capture with 0 points, got \(manager.finalizationPhase)")
        }

        manager.dismissFinalization()
        XCTAssertEqual(manager.finalizationPhase, .idle)

        manager.reset()
        XCTAssertEqual(manager.finalizationPhase, .idle)
    }
}
