import SwiftUI

/// Searchable browser for the full bundled buildingSMART `IFC4` (ADD2 TC1) & `IFC4X3_ADD2` SQLite database.
public struct IFCStandardCatalogBrowserSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var selectedSchema: IFCSchemaTarget = .ifc4
    @State private var searchText = ""
    @State private var assignableOnly = true
    @State private var selectedEntity: IFCStandardEntityRecord?

    public let onSelectEntity: ((IFCStandardEntityRecord, String?, [IFCStandardPropertyRecord]) -> Void)?

    private let store = IFCStandardCatalogStore.shared

    public init(onSelectEntity: ((IFCStandardEntityRecord, String?, [IFCStandardPropertyRecord]) -> Void)? = nil) {
        self.onSelectEntity = onSelectEntity
    }

    private var results: [IFCStandardEntityRecord] {
        store.searchEntities(
            schema: selectedSchema,
            query: searchText,
            assignableOnly: assignableOnly,
            limit: 100
        )
    }

    public var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("Schema", selection: $selectedSchema) {
                        Text("IFC4 (\(store.entityCount(schema: .ifc4)))").tag(IFCSchemaTarget.ifc4)
                        Text("IFC4.3 (\(store.entityCount(schema: .ifc4x3)))").tag(IFCSchemaTarget.ifc4x3)
                    }
                    .pickerStyle(.segmented)

                    Toggle("Assignable Occurrences Only", isOn: $assignableOnly)
                        .font(.caption)
                }

                Section("buildingSMART Entities (\(results.count))") {
                    if !store.isAvailable {
                        Text("Catalog database (ifc_catalog.sqlite) not found in app bundle.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else if results.isEmpty {
                        Text("No entities match \"\(searchText)\".")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(results) { entity in
                            NavigationLink(value: entity) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(entity.name)
                                        .font(.subheadline.weight(.semibold))
                                    if !entity.description.isEmpty {
                                        Text(entity.description)
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(2)
                                    }
                                }
                                .padding(.vertical, 2)
                            }
                        }
                    }
                }
            }
            .navigationDestination(for: IFCStandardEntityRecord.self) { entity in
                IFCEntityDetailView(
                    entity: entity,
                    schema: selectedSchema,
                    store: store,
                    onAssign: { predef, props in
                        onSelectEntity?(entity, predef, props)
                        dismiss()
                    }
                )
            }
            .searchable(text: $searchText, prompt: "Search IfcWall, IfcValve, IfcPump, IfcBeam…")
            .navigationTitle("IFC Standard Library")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

private struct IFCEntityDetailView: View {
    let entity: IFCStandardEntityRecord
    let schema: IFCSchemaTarget
    let store: IFCStandardCatalogStore
    let onAssign: (String?, [IFCStandardPropertyRecord]) -> Void

    @State private var chosenPredefinedType: String = ""

    private var predefinedTypes: [IFCStandardPredefinedType] {
        store.predefinedTypes(schema: schema, entityName: entity.name)
    }

    private var psets: [IFCStandardPropertySetSummary] {
        store.propertySets(schema: schema, entityName: entity.name)
    }

    var body: some View {
        List {
            Section("Definition (\(entity.schema))") {
                Text(entity.description.isEmpty ? "Official buildingSMART entity." : entity.description)
                    .font(.caption)
                if let url = URL(string: entity.specURL), !entity.specURL.isEmpty {
                    Link("Open buildingSMART Specification", destination: url)
                        .font(.caption.bold())
                }
            }

            if !predefinedTypes.isEmpty {
                Section("PredefinedType Enum (\(predefinedTypes.count))") {
                    Picker("PredefinedType", selection: $chosenPredefinedType) {
                        Text("Default").tag("")
                        ForEach(predefinedTypes) { pdt in
                            Text(pdt.typeName).tag(pdt.typeName)
                        }
                    }
                }
            }

            if !psets.isEmpty {
                Section("Waiting Property Sets & Quantities (\(psets.count))") {
                    ForEach(psets) { pset in
                        let props = store.properties(schema: schema, psetName: pset.name)
                        DisclosureGroup("\(pset.name) (\(props.count))") {
                            ForEach(props) { prop in
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(prop.propName)
                                        .font(.caption.bold())
                                    if !prop.description.isEmpty {
                                        Text(prop.description)
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                .padding(.vertical, 1)
                            }
                        }
                        .font(.caption.weight(.semibold))
                    }
                }
            }
        }
        .navigationTitle(entity.name)
        .navigationBarTitleDisplayMode(.inline)
    }
}
