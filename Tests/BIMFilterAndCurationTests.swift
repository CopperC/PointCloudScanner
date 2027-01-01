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
        XCTAssertEqual(vm.hygiene.activePoints.count, 20)

        var wallSummary = PlanarObjectSummary(origin: SIMD3(1, 1.5, -1), normal: SIMD3(0, 0, -1), widthMeters: 3, heightMeters: 2.8, depthThicknessMeters: 0.04)
        wallSummary.setLocalFrame(axisU: SIMD3(-1, 0, 0), axisV: SIMD3(0, 1, 0), uRange: -1.5 ... 1.5, vRange: -1.4 ... 1.4)
        let floorSummary = PlanarObjectSummary(origin: SIMD3(1, 0, 1), normal: SIMD3(0, -1, 0), widthMeters: 3, heightMeters: 3, depthThicknessMeters: 0.03)

        vm.bim.classifySelection(indices: Array(0 ..< 10), as: .wall, groupName: "Wall 1", planeSummary: wallSummary)
        vm.bim.classifySelection(indices: Array(10 ..< 20), as: .floor, groupName: "Floor 1", planeSummary: floorSummary)
        XCTAssertEqual(vm.bim.activeGroups.count, 2)

        let wallGroup = try XCTUnwrap(vm.bim.activeGroups.first { $0.semanticClass == .wall })
        let floorGroup = try XCTUnwrap(vm.bim.activeGroups.first { $0.semanticClass == .floor })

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
        vm.bim.saveMEPRun(pipe)
        XCTAssertFalse(vm.bim.activePenetrations.isEmpty)
        let pen = try XCTUnwrap(vm.bim.activePenetrations.first)

        // Delete Wall 1 + Penetration -> keep Floor 1 + Pipe + ALL 20 points!
        vm.bim.deleteBIMTargets([.group(wallGroup.id), .penetration(pen.id)])
        XCTAssertEqual(vm.hygiene.activePoints.count, 20, "All raw scan points must remain intact")
        XCTAssertEqual(vm.bim.activeGroups.count, 1)
        XCTAssertEqual(vm.bim.activeGroups.first?.id, floorGroup.id)
        XCTAssertTrue(vm.bim.activePenetrations.isEmpty)

        // Deleted Wall points reset to unclassified + group index 0; Floor points remapped to 1
        for i in 0 ..< 10 {
            XCTAssertEqual(vm.bim.activeLabels[i], SemanticClass.unclassified.rawValue)
            XCTAssertEqual(vm.bim.activeGroupIndices[i], 0)
        }
        for i in 10 ..< 20 {
            XCTAssertEqual(vm.bim.activeLabels[i], SemanticClass.floor.rawValue)
            XCTAssertEqual(vm.bim.activeGroupIndices[i], 1)
        }

        // Reload from disk -> penetration stays suppressed
        let vmReload = ScanLibraryViewModel(store: store)
        vmReload.loadLibrary()
        vmReload.selectScan(id: meta.id)
        XCTAssertEqual(vmReload.hygiene.activePoints.count, 20)
        XCTAssertTrue(vmReload.bim.suppressedPenetrationKeys.contains(pen.persistenceKey))
        XCTAssertTrue(vmReload.bim.activePenetrations.isEmpty)

        // Clear all IFC objects -> 0 IFC objects, ALL 20 points still intact!
        vmReload.bim.clearAllIFCObjectsKeepingPoints()
        XCTAssertEqual(vmReload.hygiene.activePoints.count, 20)
        XCTAssertTrue(vmReload.bim.activeGroups.isEmpty)
        XCTAssertTrue(vmReload.bim.activeOpenings.isEmpty)
        XCTAssertTrue(vmReload.bim.activeMEPRuns.isEmpty)
        XCTAssertTrue(vmReload.bim.activePenetrations.isEmpty)
    }
}
