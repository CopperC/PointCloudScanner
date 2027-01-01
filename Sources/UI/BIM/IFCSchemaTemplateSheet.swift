import SwiftUI
import UniformTypeIdentifiers

/// Reusable manager and normalizer for contracted Revit / 3rd-party `.ifc` Schema Templates.
/// Allows importing a `.ifc` before scanning so its Pset containers, `Family:Type` catalogs,
/// defaults, and required BIM Data Ready fields wait for field capture & bulk editing.
public struct IFCSchemaTemplateSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var templateCatalog: IFCTemplateCatalogSession
    let onApplyToActiveScan: ((IFCSchemaTemplate, Bool) -> Void)?

    @State private var isImportingIFC = false
    @State private var editingTemplate: IFCSchemaTemplate?

    public init(
        templateCatalog: IFCTemplateCatalogSession,
        onApplyToActiveScan: ((IFCSchemaTemplate, Bool) -> Void)? = nil
    ) {
        self.templateCatalog = templateCatalog
        self.onApplyToActiveScan = onApplyToActiveScan
    }

    public var body: some View {
        NavigationStack {
            List {
                Section {
                    Button {
                        isImportingIFC = true
                    } label: {
                        Label("Import Revit / 3rd-Party .ifc as Template…", systemImage: "doc.badge.plus")
                            .font(.subheadline.weight(.semibold))
                    }
                    Text("Extracts schema version, Building/Storey defaults, optional CRS, Revit Family:Type catalogs, and Pset / Shared Parameter containers with geometry & GUIDs stripped.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                if templateCatalog.templates.isEmpty {
                    Section {
                        ContentUnavailableView(
                            "No IFC Templates Saved",
                            systemImage: "square.stack.3d.down.right",
                            description: Text("Import a client or GC Revit-exported .ifc file to reuse its schema standard on future captures.")
                        )
                    }
                } else {
                    Section("Saved Schema Templates (\(templateCatalog.templates.count))") {
                        ForEach(templateCatalog.templates) { template in
                            templateRow(template)
                        }
                    }
                }

                if templateCatalog.activeTemplateID != nil {
                    Section {
                        Button("Clear Active Template") {
                            templateCatalog.setActiveTemplate(id: nil)
                        }
                        .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("IFC Schema Templates")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .fileImporter(
                isPresented: $isImportingIFC,
                allowedContentTypes: [
                    UTType(filenameExtension: "ifc") ?? .data,
                    .data,
                ],
                allowsMultipleSelection: false
            ) { result in
                if case let .success(urls) = result, let url = urls.first {
                    if let imported = templateCatalog.importTemplate(from: url) {
                        editingTemplate = imported
                    }
                }
            }
            .sheet(item: $editingTemplate) { template in
                IFCSchemaTemplateEditorView(
                    template: template,
                    canApplyToCurrentScan: onApplyToActiveScan != nil,
                    onSave: { updated in
                        templateCatalog.saveTemplate(updated)
                    },
                    onApplyToScan: { updated, overwrite in
                        templateCatalog.saveTemplate(updated)
                        templateCatalog.setActiveTemplate(id: updated.id)
                        onApplyToActiveScan?(updated, overwrite)
                    }
                )
            }
        }
    }

    private func templateRow(_ template: IFCSchemaTemplate) -> some View {
        let isActive = templateCatalog.activeTemplateID == template.id
        return HStack(spacing: 10) {
            Button {
                templateCatalog.setActiveTemplate(id: isActive ? nil : template.id)
            } label: {
                Image(systemName: isActive ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isActive ? Color.accentColor : .secondary)
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(template.name)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                    if isActive {
                        Text("ACTIVE")
                            .font(.caption2.bold())
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1)
                            .background(Color.accentColor.opacity(0.2), in: Capsule())
                            .foregroundStyle(Color.accentColor)
                    }
                }
                Text("\(template.schemaTarget.rawValue) • \(template.classRules.count) Classes • \(template.propertyRules.count) Property Rules")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                if !template.contractedEntityName.isEmpty {
                    Text("Standard: \(template.contractedEntityName)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            Button("Edit") {
                editingTemplate = template
            }
            .buttonStyle(.bordered)
            .controlSize(.mini)

            Button(role: .destructive) {
                templateCatalog.deleteTemplate(id: template.id)
            } label: {
                Image(systemName: "trash")
                    .font(.caption)
            }
            .buttonStyle(.borderless)
        }
        .padding(.vertical, 2)
    }
}

public struct IFCSchemaTemplateEditorView: View {
    @Environment(\.dismiss) private var dismiss

    @State private var draft: IFCSchemaTemplate
    @State private var newStorey = ""
    @State private var newPset = "Revit_Shared_Params"
    @State private var newPropName = ""
    @State private var newPropDefault = ""
    @State private var newPropType: BIMParameterDataType = .text
    @State private var newPropRequired = true

    let canApplyToCurrentScan: Bool
    let onSave: (IFCSchemaTemplate) -> Void
    let onApplyToScan: (IFCSchemaTemplate, Bool) -> Void

    public init(
        template: IFCSchemaTemplate,
        canApplyToCurrentScan: Bool,
        onSave: @escaping (IFCSchemaTemplate) -> Void,
        onApplyToScan: @escaping (IFCSchemaTemplate, Bool) -> Void
    ) {
        _draft = State(initialValue: template)
        self.canApplyToCurrentScan = canApplyToCurrentScan
        self.onSave = onSave
        self.onApplyToScan = onApplyToScan
    }

    public var body: some View {
        NavigationStack {
            Form {
                Section("Contracted Entity & Standard") {
                    TextField("Template Name", text: $draft.name)
                    TextField("Contracted Entity / Owner", text: $draft.contractedEntityName)
                    Picker("IFC Schema Target", selection: $draft.schemaTarget) {
                        ForEach(IFCSchemaTarget.allCases) { target in
                            Text(target.displayTitle).tag(target)
                        }
                    }
                    TextField("Default Project Name", text: $draft.defaultProjectName)
                    TextField("Default Building Name", text: $draft.defaultBuildingName)
                    if let crs = draft.defaultSpatialReference {
                        LabeledContent("Imported CRS", value: crs.name)
                    }
                }

                Section("Storey Levels (\(draft.storeyLevels.count))") {
                    ForEach(draft.storeyLevels, id: \.self) { level in
                        Text(level)
                    }
                    .onDelete { offsets in
                        draft.storeyLevels.remove(atOffsets: offsets)
                    }
                    HStack {
                        TextField("Add level (e.g. Level 1)", text: $newStorey)
                        Button("Add") {
                            let trimmed = newStorey.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard !trimmed.isEmpty, !draft.storeyLevels.contains(trimmed) else { return }
                            draft.storeyLevels.append(trimmed)
                            newStorey = ""
                        }
                        .disabled(newStorey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }

                if !draft.classRules.isEmpty {
                    Section("Class Type Catalogs (\(draft.classRules.count))") {
                        ForEach(draft.classRules.indices, id: \.self) { idx in
                            VStack(alignment: .leading, spacing: 4) {
                                Text("\(draft.classRules[idx].semanticClass.title) • \(draft.classRules[idx].preferredIFCEntity)")
                                    .font(.caption.bold())
                                TextField("Default ObjectType (Family:Type)", text: $draft.classRules[idx].defaultObjectType)
                                    .font(.caption)
                                    .textFieldStyle(.roundedBorder)
                                if !draft.classRules[idx].availableObjectTypes.isEmpty {
                                    Text("Catalog: \(draft.classRules[idx].availableObjectTypes.prefix(4).joined(separator: ", "))")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }

                Section("Normalized Property Rules (\(draft.propertyRules.count))") {
                    ForEach(draft.propertyRules.indices, id: \.self) { idx in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(draft.propertyRules[idx].propertyName)
                                        .font(.subheadline.weight(.medium))
                                    Text("\(draft.propertyRules[idx].propertySetName) • \(draft.propertyRules[idx].dataType.rawValue)")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Toggle("Required", isOn: $draft.propertyRules[idx].isRequired)
                                    .labelsHidden()
                                    .accessibilityLabel("Required for BIM Data Ready")
                            }
                            if draft.propertyRules[idx].dataType == .boolean {
                                Picker("Default", selection: $draft.propertyRules[idx].defaultValue) {
                                    Text("(Unset)").tag("")
                                    Text("True").tag("True")
                                    Text("False").tag("False")
                                }
                                .pickerStyle(.segmented)
                            } else {
                                TextField("Normalized default value…", text: $draft.propertyRules[idx].defaultValue)
                                    .font(.caption)
                                    .textFieldStyle(.roundedBorder)
                            }
                            if !draft.propertyRules[idx].allowedValues.isEmpty {
                                Text("Allowed values: \(draft.propertyRules[idx].allowedValues.prefix(5).joined(separator: ", "))")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(.vertical, 2)
                    }
                    .onDelete { offsets in
                        draft.propertyRules.remove(atOffsets: offsets)
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Add Contracted Property Rule")
                            .font(.caption.bold())
                            .foregroundStyle(.secondary)
                        TextField("Property Set", text: $newPset)
                            .font(.caption)
                        TextField("Property Name", text: $newPropName)
                        HStack(spacing: 8) {
                            TextField("Default Value", text: $newPropDefault)
                            Picker("Type", selection: $newPropType) {
                                ForEach(BIMParameterDataType.allCases) { t in
                                    Text(t.rawValue).tag(t)
                                }
                            }
                            .labelsHidden()
                            .frame(width: 96)
                        }
                        Toggle("Required for BIM Data Ready", isOn: $newPropRequired)
                            .font(.caption)
                        Button("Add Property Rule") {
                            let name = newPropName.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard !name.isEmpty else { return }
                            let pset = newPset.trimmingCharacters(in: .whitespacesAndNewlines)
                            draft.propertyRules.append(
                                IFCTemplatePropertyRule(
                                    propertySetName: pset.isEmpty ? "Revit_Shared_Params" : pset,
                                    propertyName: name,
                                    dataType: newPropType,
                                    defaultValue: newPropDefault.trimmingCharacters(in: .whitespacesAndNewlines),
                                    isRequired: newPropRequired
                                )
                            )
                            newPropName = ""
                            newPropDefault = ""
                        }
                        .disabled(newPropName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }

                if canApplyToCurrentScan {
                    Section("Apply to Active Scan") {
                        Button("Fill Missing Fields on Current Scan") {
                            onApplyToScan(draft, false)
                            dismiss()
                        }
                        Button("Normalize & Overwrite Current Scan Defaults", role: .destructive) {
                            onApplyToScan(draft, true)
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle("Normalize Schema")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        onSave(draft)
                        dismiss()
                    }
                    .bold()
                }
            }
        }
    }
}
