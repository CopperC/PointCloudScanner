import RealityGeometryCore
import RealityGeometryIFC
import SwiftUI

/// Modal editor allowing field users to define and persist a reusable custom BIM assembly archetype
/// (walls, slabs, ceilings, roofs, doors, windows, structural framing, MEP, or equipment).
struct CustomAssemblyEditorSheet: View {
    let semanticClass: SemanticClass
    let schemaTarget: IFCSchemaTarget
    let unitSystem: MeasurementUnitSystem
    let initialEntity: String
    let onSaveAndApply: (CustomAssemblyArchetype) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var ifcEntity = ""
    @State private var predefinedType = "NOTDEFINED"
    @State private var familyName = ""
    @State private var typeName = ""
    @State private var thicknessMeters: Float = 0.1524
    @State private var material = ""
    @State private var fireRating = ""
    @State private var isExternal = false
    @State private var loadBearing = false

    private var valueContext: IFCValueContext {
        IFCValueContext(
            schemaTarget: schemaTarget,
            ifcEntity: ifcEntity.isEmpty ? initialEntity : ifcEntity,
            semanticClass: semanticClass,
            unitSystem: unitSystem
        )
    }

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Archetype Identity") {
                    TextField("Archetype Name (e.g. CMU 10\" Insulated)", text: $name)
                    TextField("IFC Entity (e.g. \(initialEntity))", text: $ifcEntity)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                    StandardizedFieldPickerRow(
                        label: "PredefinedType",
                        value: $predefinedType,
                        picklist: IFCStandardValueRegistry.picklist(for: .predefinedType, context: valueContext),
                        allowEmpty: false
                    )
                    StandardizedFieldPickerRow(
                        label: "Family Name",
                        value: $familyName,
                        picklist: IFCStandardValueRegistry.picklist(for: .familyName, context: valueContext)
                    )
                    TextField("Type Name (defaults to Archetype Name)", text: $typeName)
                }

                Section("Dimensions & Performance") {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("Nominal Thickness")
                            Spacer()
                            Text(thicknessLabel(thicknessMeters))
                                .font(.subheadline.bold().monospacedDigit())
                        }
                        Slider(value: $thicknessMeters, in: 0.01 ... 0.80, step: 0.005)
                    }
                    StandardizedFieldPickerRow(
                        label: "Material",
                        value: $material,
                        picklist: IFCStandardValueRegistry.picklist(
                            for: semanticClass == .wall ? .wallMaterial : (semanticClass == .pipe || semanticClass == .duct || semanticClass == .conduit ? .mepMaterial : .slabFinishMaterial),
                            context: valueContext
                        )
                    )
                    StandardizedFieldPickerRow(
                        label: "Fire Rating",
                        value: $fireRating,
                        picklist: IFCStandardValueRegistry.picklist(for: .fireRating, context: valueContext)
                    )
                    Toggle("IsExternal", isOn: $isExternal)
                    Toggle("LoadBearing", isOn: $loadBearing)
                }
            }
            .navigationTitle("New Custom Assembly")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save & Apply") {
                        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
                        let archetype = CustomAssemblyArchetype(
                            name: trimmedName,
                            semanticClass: semanticClass,
                            ifcEntity: ifcEntity.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? initialEntity : ifcEntity,
                            predefinedType: predefinedType.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "NOTDEFINED" : predefinedType,
                            familyName: familyName.trimmingCharacters(in: .whitespacesAndNewlines),
                            typeName: typeName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? trimmedName : typeName.trimmingCharacters(in: .whitespacesAndNewlines),
                            nominalThicknessMeters: thicknessMeters,
                            material: material.trimmingCharacters(in: .whitespacesAndNewlines),
                            fireRating: fireRating.trimmingCharacters(in: .whitespacesAndNewlines),
                            isExternal: isExternal,
                            loadBearing: loadBearing
                        )
                        CustomBIMArchetypeStore.shared.saveArchetype(archetype)
                        onSaveAndApply(archetype)
                        dismiss()
                    }
                    .disabled(!canSave)
                }
            }
            .onAppear {
                ifcEntity = initialEntity
                if let firstFamily = IFCStandardValueRegistry.picklist(for: .familyName, context: valueContext).industryPresets.first {
                    familyName = firstFamily
                }
                let defaultTypes = IFCStandardValueRegistry.picklist(for: .predefinedType, context: valueContext).standardEnumValues
                if let first = defaultTypes.first {
                    predefinedType = first
                }
            }
        }
    }

    private func thicknessLabel(_ meters: Float) -> String {
        switch unitSystem {
        case .imperial:
            String(format: "%.2f in (%.0f mm)", meters * 39.3701, meters * 1000)
        case .metric:
            String(format: "%.0f mm (%.2f in)", meters * 1000, meters * 39.3701)
        }
    }
}

/// Searchable picker over all bundled buildingSMART `Ifc*` entities plus direct custom entity input.
struct CustomIFCEntityPickerSheet: View {
    let schemaTarget: IFCSchemaTarget
    let currentEntity: String
    let onSelectEntity: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var searchText = ""
    @State private var customEntity = ""

    private var matchingEntities: [IFCStandardEntityRecord] {
        IFCStandardCatalogStore.shared.searchEntities(
            schema: schemaTarget,
            query: searchText,
            assignableOnly: true,
            limit: 120
        )
    }

    var body: some View {
        NavigationStack {
            List {
                Section("Custom IFC Entity") {
                    HStack(spacing: 8) {
                        TextField("e.g. IfcPump or CustomEntity", text: $customEntity)
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)
                        Button("Use") {
                            let trimmed = customEntity.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard !trimmed.isEmpty else { return }
                            onSelectEntity(trimmed)
                            dismiss()
                        }
                        .font(.caption.bold())
                        .disabled(customEntity.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }

                Section("buildingSMART \(schemaTarget.displayTitle) (\(matchingEntities.count))") {
                    ForEach(matchingEntities) { record in
                        Button {
                            onSelectEntity(record.name)
                            dismiss()
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(record.name)
                                        .font(.subheadline.weight(.medium))
                                        .foregroundStyle(.primary)
                                    if !record.description.isEmpty {
                                        Text(record.description)
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(2)
                                    }
                                }
                                Spacer()
                                if record.name.caseInsensitiveCompare(currentEntity) == .orderedSame {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(.tint)
                                }
                            }
                        }
                    }
                }
            }
            .searchable(text: $searchText, prompt: "Search IfcPump, IfcChiller, IfcValve…")
            .navigationTitle("Select IFC Entity")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .onAppear {
                customEntity = currentEntity
            }
        }
    }
}
