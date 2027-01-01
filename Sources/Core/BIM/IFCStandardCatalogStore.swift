import Foundation
import SQLite3

public struct IFCStandardEntityRecord: Identifiable, Equatable, Hashable, Sendable {
    public var id: String { "\(schema):\(name)" }
    public let schema: String
    public let name: String
    public let description: String
    public let specURL: String
    public let isAssignable: Bool
}

public struct IFCStandardPredefinedType: Identifiable, Equatable, Hashable, Sendable {
    public var id: String { typeName }
    public let typeName: String
    public let description: String
}

public struct IFCStandardPropertyRecord: Identifiable, Equatable, Hashable, Sendable {
    public var id: String { "\(psetName).\(propName)" }
    public let psetName: String
    public let propName: String
    public let description: String
}

public struct IFCStandardPropertySetSummary: Identifiable, Equatable, Hashable, Sendable {
    public var id: String { name }
    public let name: String
    public let description: String
    public let isQto: Bool
}

/// Read-only, zero-dependency SQLite3 store wrapping the official buildingSMART
/// `IFC4` (ADD2 TC1: 776 entities / 2,732 properties) and `IFC4X3_ADD2` (876 entities / 3,988 properties) database.
public final class IFCStandardCatalogStore: @unchecked Sendable {
    public static let shared = IFCStandardCatalogStore()

    private let lock = NSLock()
    private var db: OpaquePointer?

    public init(databaseURL: URL? = Bundle.main.url(forResource: "ifc_catalog", withExtension: "sqlite")) {
        guard let url = databaseURL else { return }
        var handle: OpaquePointer?
        if sqlite3_open_v2(url.path, &handle, SQLITE_OPEN_READONLY, nil) == SQLITE_OK {
            db = handle
        } else if let handle {
            sqlite3_close(handle)
        }
    }

    deinit {
        if let db {
            sqlite3_close(db)
        }
    }

    public var isAvailable: Bool {
        lock.withLock { db != nil }
    }

    public func searchEntities(
        schema: IFCSchemaTarget,
        query: String,
        assignableOnly: Bool = true,
        limit: Int = 80
    ) -> [IFCStandardEntityRecord] {
        let schemaKey = schema == .ifc4x3 ? "IFC4X3_ADD2" : "IFC4"
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let likePattern = "%\(trimmed)%"
        let sql: String = if trimmed.isEmpty {
            assignableOnly
                ? "SELECT schema, name, description, spec_url, is_assignable FROM entities WHERE schema = ? AND is_assignable = 1 ORDER BY name LIMIT ?"
                : "SELECT schema, name, description, spec_url, is_assignable FROM entities WHERE schema = ? ORDER BY name LIMIT ?"
        } else {
            assignableOnly
                ? "SELECT schema, name, description, spec_url, is_assignable FROM entities WHERE schema = ? AND is_assignable = 1 AND (name LIKE ? OR description LIKE ?) ORDER BY name LIMIT ?"
                : "SELECT schema, name, description, spec_url, is_assignable FROM entities WHERE schema = ? AND (name LIKE ? OR description LIKE ?) ORDER BY name LIMIT ?"
        }

        return lock.withLock { () -> [IFCStandardEntityRecord] in
            guard let db else { return [] }
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, let stmt else { return [] }
            defer { sqlite3_finalize(stmt) }

            bindText(stmt, index: 1, value: schemaKey)
            if trimmed.isEmpty {
                sqlite3_bind_int(stmt, 2, Int32(limit))
            } else {
                bindText(stmt, index: 2, value: likePattern)
                bindText(stmt, index: 3, value: likePattern)
                sqlite3_bind_int(stmt, 4, Int32(limit))
            }

            var out: [IFCStandardEntityRecord] = []
            while sqlite3_step(stmt) == SQLITE_ROW {
                out.append(IFCStandardEntityRecord(
                    schema: columnText(stmt, 0),
                    name: columnText(stmt, 1),
                    description: columnText(stmt, 2),
                    specURL: columnText(stmt, 3),
                    isAssignable: sqlite3_column_int(stmt, 4) != 0
                ))
            }
            return out
        }
    }

    public func predefinedTypes(schema: IFCSchemaTarget, entityName: String) -> [IFCStandardPredefinedType] {
        let schemaKey = schema == .ifc4x3 ? "IFC4X3_ADD2" : "IFC4"
        let sql = "SELECT type_name, description FROM predefined_types WHERE schema = ? AND entity_name = ? ORDER BY type_name"
        return lock.withLock { () -> [IFCStandardPredefinedType] in
            guard let db else { return [] }
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, let stmt else { return [] }
            defer { sqlite3_finalize(stmt) }
            bindText(stmt, index: 1, value: schemaKey)
            bindText(stmt, index: 2, value: entityName)
            var out: [IFCStandardPredefinedType] = []
            while sqlite3_step(stmt) == SQLITE_ROW {
                out.append(IFCStandardPredefinedType(
                    typeName: columnText(stmt, 0),
                    description: columnText(stmt, 1)
                ))
            }
            return out
        }
    }

    public func propertySets(schema: IFCSchemaTarget, entityName: String) -> [IFCStandardPropertySetSummary] {
        let schemaKey = schema == .ifc4x3 ? "IFC4X3_ADD2" : "IFC4"
        let sql = """
        SELECT p.name, p.description, p.is_qto
        FROM entity_psets ep
        JOIN property_sets p ON p.schema = ep.schema AND p.name = ep.pset_name
        WHERE ep.schema = ? AND ep.entity_name = ?
        ORDER BY p.is_qto, p.name
        """
        return lock.withLock { () -> [IFCStandardPropertySetSummary] in
            guard let db else { return [] }
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, let stmt else { return [] }
            defer { sqlite3_finalize(stmt) }
            bindText(stmt, index: 1, value: schemaKey)
            bindText(stmt, index: 2, value: entityName)
            var out: [IFCStandardPropertySetSummary] = []
            while sqlite3_step(stmt) == SQLITE_ROW {
                out.append(IFCStandardPropertySetSummary(
                    name: columnText(stmt, 0),
                    description: columnText(stmt, 1),
                    isQto: sqlite3_column_int(stmt, 2) != 0
                ))
            }
            return out
        }
    }

    public func properties(schema: IFCSchemaTarget, psetName: String) -> [IFCStandardPropertyRecord] {
        let schemaKey = schema == .ifc4x3 ? "IFC4X3_ADD2" : "IFC4"
        let sql = "SELECT pset_name, prop_name, description FROM properties WHERE schema = ? AND pset_name = ? ORDER BY prop_name"
        return lock.withLock { () -> [IFCStandardPropertyRecord] in
            guard let db else { return [] }
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, let stmt else { return [] }
            defer { sqlite3_finalize(stmt) }
            bindText(stmt, index: 1, value: schemaKey)
            bindText(stmt, index: 2, value: psetName)
            var out: [IFCStandardPropertyRecord] = []
            while sqlite3_step(stmt) == SQLITE_ROW {
                out.append(IFCStandardPropertyRecord(
                    psetName: columnText(stmt, 0),
                    propName: columnText(stmt, 1),
                    description: columnText(stmt, 2)
                ))
            }
            return out
        }
    }

    public func entityCount(schema: IFCSchemaTarget) -> Int {
        let schemaKey = schema == .ifc4x3 ? "IFC4X3_ADD2" : "IFC4"
        return lock.withLock { () -> Int in
            guard let db else { return 0 }
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, "SELECT COUNT(*) FROM entities WHERE schema = ?", -1, &stmt, nil) == SQLITE_OK,
                  let stmt else { return 0 }
            defer { sqlite3_finalize(stmt) }
            bindText(stmt, index: 1, value: schemaKey)
            return sqlite3_step(stmt) == SQLITE_ROW ? Int(sqlite3_column_int(stmt, 0)) : 0
        }
    }

    private func bindText(_ stmt: OpaquePointer, index: Int32, value: String) {
        _ = value.withCString { cStr in
            sqlite3_bind_text(stmt, index, cStr, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
        }
    }

    private func columnText(_ stmt: OpaquePointer, _ col: Int32) -> String {
        guard let ptr = sqlite3_column_text(stmt, col) else { return "" }
        return String(cString: ptr)
    }
}
