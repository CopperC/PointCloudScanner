import Foundation
import Observation
import RealityGeometryCore
import RealityGeometryIFC

/// Persists user-created custom IFC dropdown values and reusable assembly archetypes across all scans
/// (`Documents/custom_bim_archetypes.json`).
@MainActor
@Observable
public final class CustomBIMArchetypeStore {
    public static let shared = CustomBIMArchetypeStore()

    private let fileURL: URL
    public private(set) var library: CustomFieldVocabularyLibrary

    public init(fileURL: URL? = nil) {
        if let fileURL {
            self.fileURL = fileURL
        } else {
            let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
                ?? URL(fileURLWithPath: NSTemporaryDirectory())
            self.fileURL = docs.appendingPathComponent("custom_bim_archetypes.json")
        }
        library = Self.load(from: self.fileURL)
    }

    public func fieldKey(field: IFCStandardFieldKind, semanticClass: SemanticClass) -> String {
        "\(field.rawValue)|\(semanticClass.rawValue)"
    }

    public func customValues(for field: IFCStandardFieldKind, semanticClass: SemanticClass) -> [String] {
        library.values(forKey: fieldKey(field: field, semanticClass: semanticClass))
    }

    public func addCustomValue(_ value: String, for field: IFCStandardFieldKind, semanticClass: SemanticClass) {
        library.addValue(value, forKey: fieldKey(field: field, semanticClass: semanticClass))
        persist()
    }

    public func removeCustomValue(_ value: String, for field: IFCStandardFieldKind, semanticClass: SemanticClass) {
        library.removeValue(value, forKey: fieldKey(field: field, semanticClass: semanticClass))
        persist()
    }

    public func archetypes(for semanticClass: SemanticClass) -> [CustomAssemblyArchetype] {
        library.archetypes(for: semanticClass)
    }

    public func saveArchetype(_ archetype: CustomAssemblyArchetype) {
        library.upsertArchetype(archetype)
        persist()
    }

    public func deleteArchetype(id: UUID) {
        library.deleteArchetype(id: id)
        persist()
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(library) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }

    private static func load(from url: URL) -> CustomFieldVocabularyLibrary {
        guard let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode(CustomFieldVocabularyLibrary.self, from: data) else {
            return CustomFieldVocabularyLibrary()
        }
        return decoded
    }
}
