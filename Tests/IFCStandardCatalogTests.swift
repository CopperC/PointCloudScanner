@testable import PointCloudScanner
import XCTest

final class IFCStandardCatalogTests: XCTestCase {
    func testDualSchemaSQLiteCatalogLoadsAndValidatesBIMProfiles() {
        let store = IFCStandardCatalogStore.shared
        XCTAssertTrue(store.isAvailable, "ifc_catalog.sqlite must be bundled inside PointCloudScanner")

        let ifc4Count = store.entityCount(schema: .ifc4)
        let ifc43Count = store.entityCount(schema: .ifc4x3)
        XCTAssertGreaterThanOrEqual(ifc4Count, 770)
        XCTAssertGreaterThanOrEqual(ifc43Count, 870)

        let walls = store.searchEntities(schema: .ifc4, query: "IfcWall")
        XCTAssertTrue(walls.contains { $0.name == "IfcWall" })

        let pdts = store.predefinedTypes(schema: .ifc4, entityName: "IfcWall")
        XCTAssertTrue(pdts.contains { $0.typeName == "STANDARD" })

        let wallPsets = store.propertySets(schema: .ifc4, entityName: "IfcWall")
        XCTAssertTrue(wallPsets.contains { $0.name == "Pset_WallCommon" })

        let wallProps = store.properties(schema: .ifc4, psetName: "Pset_WallCommon")
        XCTAssertTrue(wallProps.contains { $0.propName == "FireRating" })

        let sampleProfile = IFCBIMProfile.makeDefault(
            context: .init(
                groupID: UUID(),
                semanticClass: .wall,
                sequenceIndex: 1,
                planeSummary: nil
            )
        )
        let audit = store.validateProfile(sampleProfile)
        XCTAssertTrue(audit.isCatalogLoaded)
        XCTAssertTrue(audit.isStandardEntity)
        XCTAssertEqual(audit.canonicalEntityName, "IfcWall")
        XCTAssertTrue(audit.isSchemaCompliant)
    }
}
