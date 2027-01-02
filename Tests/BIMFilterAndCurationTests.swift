import Foundation
@testable import PointCloudScanner
import simd
import XCTest

final class BIMFilterAndCurationTests: XCTestCase {
    private func makeSampleInventory() -> [BulkEditableBIMItem] {
        let j1 = JobsiteMetadata(projectName: "Tower", buildingLevel: "L1", roomZone: "Mech 101")
        let j2 = JobsiteMetadata(projectName: "Tower", buildingLevel: "L2", roomZone: "Office 204")

        // Wall 1 (2 HR, CMU, BIM Data Ready, L1)
        let w1ID = UUID()
        var w1Prof = IFCBIMProfile.makeDefault(context: .init(groupID: w1ID, semanticClass: .wall, sequenceIndex: 1, planeSummary: nil, jobsite: j1))
        w1Prof.applyAssemblyPreset(.cmu8)
        w1Prof.wallCommon?.fireRating = "2 HR"
        w1Prof.apsReadiness.infillStatus = .fieldVerifiedReady
        let w1 = PointGroup(id: w1ID, name: "IfcWall - W-01", semanticClass: .wall, pointCount: 400, bimProfile: w1Prof)

        // Wall 2 (1 HR, Metal Stud, Ready to Sign Off, L2)
        let w2ID = UUID()
        var w2Prof = IFCBIMProfile.makeDefault(context: .init(groupID: w2ID, semanticClass: .wall, sequenceIndex: 2, planeSummary: nil, jobsite: j2))
        w2Prof.wallCommon?.fireRating = "1 HR"
        w2Prof.wallCommon?.status = .new
        w2Prof.revitWall?.structuralMaterial = "Metal Stud / Gypsum"
        let w2 = PointGroup(id: w2ID, name: "IfcWall - W-02", semanticClass: .wall, pointCount: 300, bimProfile: w2Prof)

        // Pipe (Chilled Water Supply, Missing Data, L1)
        let pipeRun = MEPRunPrimitive3D(
            name: "4\" CHW Pipe",
            semanticClass: .pipe,
            kind: .cylinder,
            start: SIMD3(0, 2.2, -1),
            end: SIMD3(2, 2.2, -1),
            axis: SIMD3(1, 0, 0),
            radiusMeters: 0.057,
            widthMeters: 0.114,
            heightMeters: 0.114,
            centerlineElevationAFFMeters: 2.2,
            bottomElevationAFFMeters: 2.143,
            pointCount: 150,
            tradeSizeLabel: "4\""
        )
        var pipeProf = IFCBIMProfile.makeForMEPRun(pipeRun, sequenceIndex: 1, jobsite: j1)
        pipeProf.mep?.systemClassification = "Chilled Water Supply"
        pipeProf.mep?.material = "Schedule 40 Steel"

        // Duct (Supply Air, Field Draft, L1)
        let ductRun = MEPRunPrimitive3D(
            name: "Supply Duct",
            semanticClass: .duct,
            kind: .rectangularDuct,
            start: SIMD3(0, 2.5, 0),
            end: SIMD3(2, 2.5, 0),
            axis: SIMD3(1, 0, 0),
            radiusMeters: 0.25,
            widthMeters: 0.5,
            heightMeters: 0.3,
            centerlineElevationAFFMeters: 2.5,
            bottomElevationAFFMeters: 2.35,
            pointCount: 200,
            tradeSizeLabel: "50×30 cm"
        )
        var ductProf = IFCBIMProfile.makeForMEPRun(ductRun, sequenceIndex: 1, jobsite: j1)
        ductProf.apsReadiness.infillStatus = .draft

        // Door (L2)
        let door = WallOpening3D(
            name: "Door D-01",
            parentWallName: w2.name,
            parentWallGroupID: w2ID,
            openingClass: .door,
            widthMeters: 0.9,
            heightMeters: 2.1,
            sillHeightAFFMeters: 0.0,
            headerHeightAFFMeters: 2.1,
            distanceFromLeftCornerMeters: 0.5,
            distanceFromRightCornerMeters: 1.5,
            corners: []
        )
        let doorProf = IFCBIMProfile.makeForOpening(door, sequenceIndex: 1, jobsite: j2)

        // Penetration (L1)
        let pen = Penetration3D(
            mepRunID: pipeRun.id,
            mepRunName: pipeRun.name,
            mepClass: .pipe,
            hostPlaneName: w1.name,
            hostPlaneGroupID: w1ID,
            position: SIMD3(0.5, 2.2, -1),
            hostNormal: SIMD3(0, 0, 1),
            openingDiameterOrWidthMeters: 0.13,
            openingHeightMeters: nil,
            elevationAFFMeters: 2.2,
            nearestCornerOffsetMeters: 0.5
        )
        let penProf = IFCBIMProfile.makeForPenetration(pen, sequenceIndex: 1, jobsite: j1)

        return [
            BulkEditableBIMItem(target: .group(w1.id), element: .group(w1), profile: w1Prof),
            BulkEditableBIMItem(target: .group(w2.id), element: .group(w2), profile: w2Prof),
            BulkEditableBIMItem(target: .mepRun(pipeRun.id), element: .mepRun(pipeRun), profile: pipeProf),
            BulkEditableBIMItem(target: .mepRun(ductRun.id), element: .mepRun(ductRun), profile: ductProf),
            BulkEditableBIMItem(target: .opening(door.id), element: .opening(door), profile: doorProf),
            BulkEditableBIMItem(target: .penetration(pen.id), element: .penetration(pen), profile: penProf),
        ]
    }

    func testFilterByObjectTypeReadinessAndTypicalAttributes() {
        let items = makeSampleInventory()
        let facets = BIMFilterEngine.extractFacets(from: items)
        XCTAssertEqual(facets.presentClasses.count, 5)
        XCTAssertEqual(facets.storeys.count, 2)
        XCTAssertTrue(facets.fireRatings.contains { $0.value == "2 HR" })
        XCTAssertTrue(facets.materialsAndSystems.contains { $0.value == "Chilled Water Supply" })

        // Multi-class filter: Pipe + Duct
        var c = BIMFilterCriteria()
        c.selectedClasses = [.pipe, .duct]
        XCTAssertEqual(BIMFilterEngine.filter(items, criteria: c).count, 2)

        // Readiness filters
        c.reset()
        c.readiness = .bimDataReady
        XCTAssertEqual(BIMFilterEngine.filter(items, criteria: c).count, 1)

        c.readiness = .fieldDraft
        XCTAssertEqual(BIMFilterEngine.filter(items, criteria: c).count, 1)

        c.readiness = .readyToSignOff
        let signOff = BIMFilterEngine.filter(items, criteria: c)
        // W-02, 4" CHW Pipe, and Supply Duct all have complete required fields and await manual BIM Data Ready sign-off
        XCTAssertEqual(signOff.count, 3)
        XCTAssertTrue(signOff.contains { $0.element.displayName == "IfcWall - W-02" })

        // Creation scope
        c.reset()
        c.categoryScope = .hostedOpenings
        XCTAssertEqual(BIMFilterEngine.filter(items, criteria: c).count, 1)
        c.categoryScope = .penetrations
        XCTAssertEqual(BIMFilterEngine.filter(items, criteria: c).count, 1)

        // Level / Lifecycle Status / Fire Rating / Material & System / Search
        c.reset()
        c.storey = "L2"
        XCTAssertEqual(BIMFilterEngine.filter(items, criteria: c).count, 2)

        c.lifecycleStatus = .new
        XCTAssertEqual(BIMFilterEngine.filter(items, criteria: c).count, 1)

        c.reset()
        c.fireRating = "2 HR"
        XCTAssertEqual(BIMFilterEngine.filter(items, criteria: c).count, 1)

        c.reset()
        c.materialOrSystem = "Chilled Water Supply"
        XCTAssertEqual(BIMFilterEngine.filter(items, criteria: c).count, 1)

        c.reset()
        c.searchText = "cmu"
        XCTAssertEqual(BIMFilterEngine.filter(items, criteria: c).count, 1)
    }

    @MainActor
    func testBatchDeleteIFCObjectsResetsLabelsSuppressesPenetrationsAndKeepsAllPoints() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("FilterCurateTest-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let store = ScanBundleStore(rootDirectory: root)
        var points: [PointVertex] = []
        for i in 0 ..< 20 {
            let y: Float = i < 10 ? 1.5 : 0.0
            let z: Float = i < 10 ? -1.0 : Float(i - 10) * 0.2
            points.append(PointVertex(x: Float(i) * 0.2, y: y, z: z, r: 200, g: 200, b: 200, confidence: 2))
        }
        let meta = try store.saveNewScan(name: "Curation Scan", points: points, voxelSizeMeters: 0.03, deviceModel: "Test", isSimulated: true)

        let vm = ScanLibraryViewModel(store: store)
        vm.loadLibrary()
        vm.selectScan(id: meta.id)
        let doc = try XCTUnwrap(vm.activeDocument)
        XCTAssertEqual(doc.hygiene.activePoints.count, 20)

        var wallSummary = PlanarObjectSummary(origin: SIMD3(1, 1.5, -1), normal: SIMD3(0, 0, -1), widthMeters: 3, heightMeters: 2.8, depthThicknessMeters: 0.04)
        wallSummary.setLocalFrame(axisU: SIMD3(-1, 0, 0), axisV: SIMD3(0, 1, 0), uRange: -1.5 ... 1.5, vRange: -1.4 ... 1.4)
        let floorSummary = PlanarObjectSummary(origin: SIMD3(1, 0, 1), normal: SIMD3(0, -1, 0), widthMeters: 3, heightMeters: 3, depthThicknessMeters: 0.03)

        doc.bim.classifySelection(indices: Array(0 ..< 10), as: .wall, groupName: "Wall 1", planeSummary: wallSummary)
        doc.bim.classifySelection(indices: Array(10 ..< 20), as: .floor, groupName: "Floor 1", planeSummary: floorSummary)
        XCTAssertEqual(doc.bim.activeGroups.count, 2)

        let wallGroup = try XCTUnwrap(doc.bim.activeGroups.first { $0.semanticClass == .wall })
        let floorGroup = try XCTUnwrap(doc.bim.activeGroups.first { $0.semanticClass == .floor })

        // Add crossing pipe to produce a computed penetration through Wall 1
        let pipe = MEPRunPrimitive3D(
            name: "Crossing Pipe",
            semanticClass: .pipe,
            kind: .cylinder,
            start: SIMD3(1, 1.5, -2.0),
            end: SIMD3(1, 1.5, 0.5),
            axis: SIMD3(0, 0, 1),
            radiusMeters: 0.05,
            widthMeters: 0.1,
            heightMeters: 0.1,
            centerlineElevationAFFMeters: 1.5,
            bottomElevationAFFMeters: 1.45,
            pointCount: 10,
            tradeSizeLabel: "4\""
        )
        doc.bim.saveMEPRun(pipe)
        XCTAssertFalse(doc.bim.activePenetrations.isEmpty)
        let pen = try XCTUnwrap(doc.bim.activePenetrations.first)

        // Delete Wall 1 + Penetration -> keep Floor 1 + Pipe + ALL 20 points!
        doc.bim.deleteBIMTargets([.group(wallGroup.id), .penetration(pen.id)])
        XCTAssertEqual(doc.hygiene.activePoints.count, 20, "All raw scan points must remain intact")
        XCTAssertEqual(doc.bim.activeGroups.count, 1)
        XCTAssertEqual(doc.bim.activeGroups.first?.id, floorGroup.id)
        XCTAssertTrue(doc.bim.activePenetrations.isEmpty)

        // Deleted Wall points reset to unclassified + group index 0; Floor points remapped to 1
        for i in 0 ..< 10 {
            XCTAssertEqual(doc.bim.activeLabels[i], SemanticClass.unclassified.rawValue)
            XCTAssertEqual(doc.bim.activeGroupIndices[i], 0)
        }
        for i in 10 ..< 20 {
            XCTAssertEqual(doc.bim.activeLabels[i], SemanticClass.floor.rawValue)
            XCTAssertEqual(doc.bim.activeGroupIndices[i], 1)
        }

        // Verify post-BIM crop preserves surviving Floor 1 labels & group indices!
        doc.hygiene.applyProcessing(
            options: ProcessingOptions(
                minimumConfidence: .low,
                cropBox: BoundingBox3D(min: SIMD3(-1, -1, -0.5), max: SIMD3(10, 5, 10))
            )
        )
        XCTAssertEqual(doc.hygiene.activePoints.count, 10)
        XCTAssertEqual(doc.bim.activeGroups.count, 1)
        XCTAssertEqual(doc.bim.activeGroups.first?.pointCount, 10)
        XCTAssertTrue(doc.bim.activeLabels.allSatisfy { $0 == SemanticClass.floor.rawValue })
        XCTAssertTrue(doc.bim.activeGroupIndices.allSatisfy { $0 == 1 })

        // Reload standalone ScanDocumentSession from disk -> penetration stays suppressed & Floor intact
        let reloadCatalog = IFCTemplateCatalogSession(store: store)
        let reloadedMeta = try store.loadMetadata(for: meta.id)
        let docReload = try ScanDocumentSession(metadata: reloadedMeta, store: store, templateCatalog: reloadCatalog)
        XCTAssertEqual(docReload.hygiene.activePoints.count, 10)
        XCTAssertTrue(docReload.bim.suppressedPenetrationKeys.contains(pen.persistenceKey))
        XCTAssertTrue(docReload.bim.activePenetrations.isEmpty)

        // Clear all IFC objects -> 0 IFC objects, ALL surviving points still intact!
        docReload.bim.clearAllIFCObjectsKeepingPoints()
        XCTAssertEqual(docReload.hygiene.activePoints.count, 10)
        XCTAssertTrue(docReload.bim.activeGroups.isEmpty)
        XCTAssertTrue(docReload.bim.activeOpenings.isEmpty)
        XCTAssertTrue(docReload.bim.activeMEPRuns.isEmpty)
        XCTAssertTrue(docReload.bim.activePenetrations.isEmpty)
    }

    @MainActor
    func testPostCropBoundsPolicyAndDocumentUndoRedoStack() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("UndoPolicyTest-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let store = ScanBundleStore(rootDirectory: root)
        var points: [PointVertex] = []
        // 10 wall points spanning X in [0.0, 3.6] (width 3.6 m), Y in [0.0, 2.4]
        for i in 0 ..< 10 {
            let x = Float(i) * 0.4
            let y: Float = (i % 2 == 0) ? 0.2 : 2.2
            points.append(PointVertex(x: x, y: y, z: -1.0, r: 210, g: 210, b: 210, confidence: 2))
        }
        let meta = try store.saveNewScan(
            name: "Policy & Undo Scan",
            points: points,
            voxelSizeMeters: 0.02,
            deviceModel: "Test",
            isSimulated: true
        )
        let catalog = IFCTemplateCatalogSession(store: store)
        let doc = try ScanDocumentSession(metadata: meta, store: store, templateCatalog: catalog)
        XCTAssertFalse(doc.undoController.canUndo)

        var wallPlane = PlanarObjectSummary(
            origin: SIMD3<Float>(1.8, 1.2, -1.0),
            normal: SIMD3<Float>(0, 0, 1),
            widthMeters: 3.6,
            heightMeters: 2.4,
            depthThicknessMeters: 0.2032
        )
        wallPlane.setLocalFrame(
            axisU: SIMD3<Float>(1, 0, 0),
            axisV: SIMD3<Float>(0, 1, 0),
            uRange: -1.8 ... 1.8,
            vRange: -1.2 ... 1.2
        )

        // Step 1: Classify all 10 points as a 3.6 m Wall
        doc.bim.classifySelection(
            indices: Array(0 ..< 10),
            as: .wall,
            groupName: "Wall W-01",
            planeSummary: wallPlane
        )
        XCTAssertTrue(doc.undoController.canUndo)
        XCTAssertEqual(doc.bim.activeGroups.count, 1)
        XCTAssertEqual(doc.bim.activeGroups[0].planeSummary?.widthMeters ?? 0, 3.6, accuracy: 0.01)

        // Step 2: Crop X <= 1.7 with DEFAULT `.lockAuthoredIntent` -> 5 points survive, authored 3.6 m wall width stays locked!
        let halfCrop = BoundingBox3D(min: SIMD3(-1, -1, -2), max: SIMD3(1.7, 4, 2))
        doc.hygiene.applyProcessing(
            options: ProcessingOptions(minimumConfidence: .low, cropBox: halfCrop),
            boundsPolicy: .lockAuthoredIntent
        )
        XCTAssertEqual(doc.hygiene.activePoints.count, 5)
        XCTAssertEqual(doc.bim.activeGroups[0].pointCount, 5)
        XCTAssertEqual(doc.bim.activeGroups[0].planeSummary?.widthMeters ?? 0, 3.6, accuracy: 0.01)

        // Undo crop -> back to 10 points!
        doc.undo()
        XCTAssertEqual(doc.hygiene.activePoints.count, 10)
        XCTAssertEqual(doc.bim.activeGroups[0].pointCount, 10)
        XCTAssertTrue(doc.undoController.canRedo)

        // Step 3: Crop X <= 1.7 with `.shrinkToSurvivingInliers` -> surviving X in [0.0, 1.6] => tightened width = 1.6 m!
        doc.hygiene.applyProcessing(
            options: ProcessingOptions(minimumConfidence: .low, cropBox: halfCrop),
            boundsPolicy: .shrinkToSurvivingInliers
        )
        XCTAssertEqual(doc.hygiene.activePoints.count, 5)
        XCTAssertEqual(doc.bim.activeGroups[0].planeSummary?.widthMeters ?? 0, 1.6, accuracy: 0.01)
        XCTAssertEqual(doc.bim.activeGroups[0].bimProfile?.wallQuantities?.lengthMeters ?? 0, 1.6, accuracy: 0.01)

        // Undo shrink crop -> restores 10 points & 3.6 m width; Undo classify -> restores 0 groups; Redo classify -> restores Wall W-01!
        doc.undo()
        XCTAssertEqual(doc.hygiene.activePoints.count, 10)
        XCTAssertEqual(doc.bim.activeGroups[0].planeSummary?.widthMeters ?? 0, 3.6, accuracy: 0.01)

        doc.undo()
        XCTAssertTrue(doc.bim.activeGroups.isEmpty)
        XCTAssertTrue(doc.bim.activeLabels.allSatisfy { $0 == SemanticClass.unclassified.rawValue })

        doc.redo()
        XCTAssertEqual(doc.bim.activeGroups.count, 1)
        XCTAssertEqual(doc.bim.activeGroups[0].name, "Wall W-01")

        // Verify 3-snapshot point-buffer cap across 5 consecutive point-crop operations
        for cutoff in [Float(3.3), Float(2.9), Float(2.5), Float(2.1), Float(1.7)] {
            doc.hygiene.applyProcessing(
                options: ProcessingOptions(
                    minimumConfidence: .low,
                    cropBox: BoundingBox3D(min: SIMD3(-1, -1, -2), max: SIMD3(cutoff, 4, 2))
                )
            )
        }
        XCTAssertLessThanOrEqual(doc.undoController.pointBufferSnapshotCount, 3)
    }

    @MainActor
    func testTwoStageRoomPlanToLiDARMEPAndOperationalStatus() async throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("TwoStageTest-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let store = ScanBundleStore(rootDirectory: root)
        let vm = ScanLibraryViewModel(store: store, uploadQueue: UploadQueueManager())
        let wallTransform: [Float] = [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 1.35, -2.0, 1]
        let priors: [RoomPlanPriorObject] = [
            RoomPlanPriorObject(category: "wall", center: SIMD3(0, 1.35, -2.0), dimensions: SIMD3(4.0, 2.7, 0.15), transformColumns: wallTransform),
            RoomPlanPriorObject(category: "door", isOpen: true, center: SIMD3(-0.8, 1.05, -2.0), dimensions: SIMD3(0.9, 2.1, 0.15), transformColumns: wallTransform),
        ]
        let envelopeQuality = CaptureQualitySummary(
            lightingQuality: .optimal,
            captureProfileName: "RoomPlan Pass",
            capturedRoomPlanObjectCount: priors.count,
            hasLiDARDetailPass: false
        )
        let payload1 = CapturedScanPayload(
            name: "Mech Room Envelope",
            points: [PointVertex(x: 0, y: 1, z: -2, r: 200, g: 200, b: 200)],
            voxelSize: 0.05,
            isSimulated: false,
            jobsite: JobsiteMetadata(projectName: "Tower", buildingLevel: "B1", roomZone: "Mech 101"),
            keyframes: [],
            captureQuality: envelopeQuality,
            roomPlanPriors: priors,
            worldMapData: Data([0xDE, 0xAD, 0xBE, 0xEF])
        )
        await vm.saveCapturedScanAsync(payload: payload1)
        let doc = try XCTUnwrap(vm.activeDocument)
        XCTAssertEqual(doc.bim.activeGroups.count, 1)
        XCTAssertEqual(doc.bim.activeOpenings.count, 1)
        XCTAssertTrue(doc.hygiene.hasSavedWorldMap)

        let stage1Status = ScanOperationalStatus.evaluate(document: doc, uploadQueue: vm.uploadQueue)
        XCTAssertEqual(stage1Status.stage, .envelopeOnly)
        XCTAssertTrue(stage1Status.canLaunchStage2MEP)
        XCTAssertTrue(stage1Status.nextAction.launchesStage2MEP)
        XCTAssertEqual(stage1Status.nextAction.title, "Add LiDAR MEP")

        // Stage 2: Append relocalized LiDAR MEP pass
        let mepPoints = [
            PointVertex(x: 0.5, y: 2.1, z: -1.8, r: 220, g: 80, b: 80, confidence: 2),
            PointVertex(x: 0.7, y: 2.1, z: -1.8, r: 220, g: 80, b: 80, confidence: 2),
        ]
        let preCount = doc.hygiene.activePoints.count
        let payload2 = CapturedScanPayload(
            name: "MEP Append",
            points: mepPoints,
            voxelSize: 0.01,
            isSimulated: false,
            jobsite: JobsiteMetadata(),
            keyframes: [],
            captureQuality: CaptureQualitySummary(captureProfileName: "Detail / MEP (1 cm)")
        )
        await doc.appendRelocalizedLiDARPass(payload: payload2)
        XCTAssertEqual(doc.hygiene.activePoints.count, preCount + 2)
        XCTAssertEqual(doc.bim.activeGroups.count, 1)
        XCTAssertEqual(doc.bim.activeOpenings.count, 1)
        XCTAssertEqual(Array(doc.bim.activeLabels.prefix(2)), [SemanticClass.unclassified.rawValue, SemanticClass.unclassified.rawValue])
        XCTAssertEqual(doc.bim.activeLabels.filter { $0 == SemanticClass.wall.rawValue }.count, preCount)

        let stage2Status = ScanOperationalStatus.evaluate(document: doc, uploadQueue: vm.uploadQueue)
        XCTAssertEqual(stage2Status.stage, .envelopePlusMEP)
        XCTAssertFalse(stage2Status.canLaunchStage2MEP)
        XCTAssertFalse(stage2Status.nextAction.launchesStage2MEP)

        // Undo restores Stage 1 envelope cleanly
        doc.undo()
        XCTAssertEqual(doc.hygiene.activePoints.count, preCount)
        XCTAssertEqual(doc.bim.activeGroups.count, 1)
    }

    @MainActor
    func testDeleteHostWallCascadeDeletesHostedOpeningsWithUndoAndRehostUpdatesAreas() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("HostCascadeTest-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let store = ScanBundleStore(rootDirectory: root)
        let points = (0 ..< 20).map { i in
            PointVertex(x: Float(i) * 0.2, y: 1.35, z: i < 10 ? -1.5 : 1.5, r: 200, g: 200, b: 200, confidence: 2)
        }
        let meta = try store.saveNewScan(name: "Host Test", points: points, voxelSizeMeters: 0.03, deviceModel: "Test", isSimulated: true)
        let vm = ScanLibraryViewModel(store: store)
        vm.loadLibrary()
        vm.selectScan(id: meta.id)
        let doc = try XCTUnwrap(vm.activeDocument)

        var w1Summary = PlanarObjectSummary(origin: SIMD3(1, 1.35, -1.5), normal: SIMD3(0, 0, 1), widthMeters: 4, heightMeters: 2.7, depthThicknessMeters: 0.12)
        w1Summary.setLocalFrame(axisU: SIMD3(1, 0, 0), axisV: SIMD3(0, 1, 0), uRange: -2 ... 2, vRange: -1.35 ... 1.35)
        var w2Summary = PlanarObjectSummary(origin: SIMD3(1, 1.35, 1.5), normal: SIMD3(0, 0, -1), widthMeters: 4, heightMeters: 2.7, depthThicknessMeters: 0.12)
        w2Summary.setLocalFrame(axisU: SIMD3(-1, 0, 0), axisV: SIMD3(0, 1, 0), uRange: -2 ... 2, vRange: -1.35 ... 1.35)

        doc.bim.classifySelection(indices: Array(0 ..< 10), as: .wall, groupName: "W-01", planeSummary: w1Summary)
        doc.bim.classifySelection(indices: Array(10 ..< 20), as: .wall, groupName: "W-02", planeSummary: w2Summary)
        let w1 = try XCTUnwrap(doc.bim.activeGroups.first { $0.name == "W-01" })
        let w2 = try XCTUnwrap(doc.bim.activeGroups.first { $0.name == "W-02" })

        let d1 = WallOpening3D(
            name: "Door 1",
            parentWallName: w1.name,
            parentWallGroupID: w1.id,
            openingClass: .door,
            widthMeters: 0.9,
            heightMeters: 2.1,
            sillHeightAFFMeters: 0.0,
            headerHeightAFFMeters: 2.1,
            distanceFromLeftCornerMeters: 1.0,
            distanceFromRightCornerMeters: 2.1,
            corners: [SIMD3(0.55, 0, -1.5), SIMD3(1.45, 0, -1.5), SIMD3(1.45, 2.1, -1.5), SIMD3(0.55, 2.1, -1.5)]
        )
        let d2 = WallOpening3D(
            name: "Door 2",
            parentWallName: w2.name,
            parentWallGroupID: w2.id,
            openingClass: .door,
            widthMeters: 0.9,
            heightMeters: 2.1,
            sillHeightAFFMeters: 0.0,
            headerHeightAFFMeters: 2.1,
            distanceFromLeftCornerMeters: 1.0,
            distanceFromRightCornerMeters: 2.1,
            corners: [SIMD3(0.55, 0, 1.5), SIMD3(1.45, 0, 1.5), SIMD3(1.45, 2.1, 1.5), SIMD3(0.55, 2.1, 1.5)]
        )
        doc.bim.activeOpenings = [d1, d2]

        // Re-host Door 1 from W-01 onto W-02 -> Door 1 now belongs to W-02 and sits on z = +1.5
        doc.bim.rehostOpening(id: d1.id, toWallGroupID: w2.id)
        let moved = try XCTUnwrap(doc.bim.activeOpenings.first { $0.id == d1.id })
        XCTAssertEqual(moved.parentWallGroupID, w2.id)
        XCTAssertEqual(moved.parentWallName, "W-02")
        XCTAssertEqual(moved.corners[0].z, 1.5, accuracy: 0.005)
        let w1After = try XCTUnwrap(doc.bim.activeGroups.first { $0.id == w1.id })
        let w2After = try XCTUnwrap(doc.bim.activeGroups.first { $0.id == w2.id })
        XCTAssertEqual(w1After.bimProfile?.wallQuantities?.netSideAreaSqM ?? 0, 10.8, accuracy: 0.05)
        XCTAssertEqual(w2After.bimProfile?.wallQuantities?.netSideAreaSqM ?? 0, 10.8 - 2 * (0.9 * 2.1), accuracy: 0.05)

        // Delete W-02 -> cascade-deletes BOTH hosted doors (Door 1 + Door 2), keeping W-01 & all 20 points
        doc.bim.deleteBIMTargets([.group(w2.id)])
        XCTAssertEqual(doc.bim.activeGroups.count, 1)
        XCTAssertEqual(doc.bim.activeGroups.first?.id, w1.id)
        XCTAssertTrue(doc.bim.activeOpenings.isEmpty)
        XCTAssertEqual(doc.hygiene.activePoints.count, 20)

        // Undo restores W-02 AND both hosted doors together
        doc.undo()
        XCTAssertEqual(doc.bim.activeGroups.count, 2)
        XCTAssertEqual(doc.bim.activeOpenings.count, 2)
    }
}
