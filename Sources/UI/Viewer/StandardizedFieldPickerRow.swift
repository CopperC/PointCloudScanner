import RealityGeometryCore
import RealityGeometryIFC
import SwiftUI

/// Gloved-friendly dropdown-first field editor backed by the 3-tier standardized IFC picklist
/// (Project Template -> buildingSMART Standard -> Regional NA/Metric Industry Presets + optional `Custom…`).
struct StandardizedFieldPickerRow: View {
    let label: String
    @Binding var value: String
    let picklist: StandardizedPicklistGroups
    var isReadOnly: Bool = false
    var allowEmpty: Bool = true
    var placeholder: String = "Select…"
    var onSaveCustomValue: ((String) -> Void)?

    @State private var isEditingCustom = false

    var body: some View {
        if isReadOnly {
            LabeledContent(label, value: value.isEmpty ? "—" : value)
        } else if isEditingCustom || (picklist.isEmpty && !isEditingCustom) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(label)
                        .font(.subheadline)
                    Spacer()
                    if !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, let onSaveCustomValue {
                        Button("Save") {
                            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
                            value = trimmed
                            onSaveCustomValue(trimmed)
                            isEditingCustom = false
                        }
                        .font(.caption.bold())
                        .buttonStyle(.borderless)
                    }
                    if !picklist.isEmpty {
                        Button("List") {
                            isEditingCustom = false
                        }
                        .font(.caption.bold())
                        .buttonStyle(.borderless)
                    }
                }
                TextField(placeholder, text: $value)
                    .textFieldStyle(.roundedBorder)
                    .font(.subheadline)
            }
            .padding(.vertical, 2)
        } else {
            HStack(spacing: 8) {
                Text(label)
                    .font(.subheadline)
                Spacer(minLength: 8)
                Menu {
                    if !picklist.templateValues.isEmpty {
                        Section("Project Template") {
                            ForEach(picklist.templateValues, id: \.self) { option in
                                optionButton(option)
                            }
                        }
                    }
                    if !picklist.customValues.isEmpty {
                        Section("My Custom Values") {
                            ForEach(picklist.customValues, id: \.self) { option in
                                optionButton(option)
                            }
                        }
                    }
                    if !picklist.standardEnumValues.isEmpty {
                        Section("buildingSMART Standard") {
                            ForEach(picklist.standardEnumValues, id: \.self) { option in
                                optionButton(option)
                            }
                        }
                    }
                    if !picklist.industryPresets.isEmpty {
                        Section(picklist.industrySectionTitle) {
                            ForEach(picklist.industryPresets, id: \.self) { option in
                                optionButton(option)
                            }
                        }
                    }
                    Divider()
                    Button {
                        isEditingCustom = true
                    } label: {
                        Label("Custom Value…", systemImage: "pencil")
                    }
                    if allowEmpty, !value.isEmpty {
                        Button(role: .destructive) {
                            value = ""
                        } label: {
                            Label("Clear", systemImage: "xmark.circle")
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(value.isEmpty ? placeholder : value)
                            .font(.subheadline)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                            .foregroundStyle(value.isEmpty ? .secondary : .primary)
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .frame(minHeight: 38, alignment: .trailing)
                    .contentShape(Rectangle())
                }
                .hoverEffect(.highlight)
            }
        }
    }

    private func optionButton(_ option: String) -> some View {
        Button {
            value = option
        } label: {
            HStack {
                Text(option)
                if value == option {
                    Image(systemName: "checkmark")
                }
            }
        }
    }
}

/// Reusable 3-step catalog-driven `Pset_*` property composer shared by Single-Element & Bulk inspectors.
struct StandardIFCPropertyComposerView: View {
    let context: IFCValueContext
    let actionTitle: String
    let onCommit: (CustomBIMParameter) -> Void

    @State private var selectedPset: String = ""
    @State private var selectedPropName: String = ""
    @State private var draftValue: String = ""
    @State private var draftType: BIMParameterDataType = .text
    @State private var useCustomPset = false
    @State private var useCustomProp = false

    private var availablePsets: [String] {
        let std = IFCStandardCatalogStore.shared
            .propertySets(schema: context.schemaTarget, entityName: context.ifcEntity)
            .filter { !$0.isQto }
            .map(\.name)
        let tmpl = context.activeTemplate?.propertyRules.map(\.propertySetName) ?? []
        var seen = Set<String>()
        var out: [String] = []
        for name in tmpl + std + ["Revit_Shared_Params"] where seen.insert(name).inserted {
            out.append(name)
        }
        return out
    }

    private var availableProps: [IFCStandardPropertyRecord] {
        guard !selectedPset.isEmpty else { return [] }
        return IFCStandardCatalogStore.shared.properties(schema: context.schemaTarget, psetName: selectedPset)
    }

    private var activePropRecord: IFCStandardPropertyRecord? {
        availableProps.first { $0.propName == selectedPropName }
    }

    private var valuePicklist: StandardizedPicklistGroups {
        if let rec = activePropRecord {
            return IFCStandardValueRegistry.propertyValuePicklist(
                psetName: selectedPset,
                property: rec,
                context: context
            )
        }
        return StandardizedPicklistGroups()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if useCustomPset {
                HStack(spacing: 6) {
                    TextField("Property Set (e.g. Revit_Shared_Params)", text: $selectedPset)
                        .font(.caption)
                        .textFieldStyle(.roundedBorder)
                    Button("List") { useCustomPset = false }
                        .font(.caption.bold())
                        .buttonStyle(.borderless)
                }
            } else {
                HStack {
                    Text("Property Set")
                        .font(.caption.weight(.medium))
                    Spacer()
                    Menu {
                        ForEach(availablePsets, id: \.self) { pset in
                            Button {
                                selectedPset = pset
                                selectedPropName = ""
                                draftValue = ""
                                useCustomProp = false
                            } label: {
                                HStack {
                                    Text(pset)
                                    if selectedPset == pset { Image(systemName: "checkmark") }
                                }
                            }
                        }
                        Divider()
                        Button {
                            useCustomPset = true
                            useCustomProp = true
                        } label: {
                            Label("Custom Property Set…", systemImage: "pencil")
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Text(selectedPset.isEmpty ? "Select Pset…" : selectedPset)
                                .font(.caption.bold())
                                .lineLimit(1)
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.caption2)
                        }
                        .frame(minHeight: 34)
                    }
                }
            }

            if useCustomProp || availableProps.isEmpty {
                HStack(spacing: 6) {
                    TextField("Parameter Name", text: $selectedPropName)
                        .font(.caption)
                        .textFieldStyle(.roundedBorder)
                    if !availableProps.isEmpty {
                        Button("List") { useCustomProp = false }
                            .font(.caption.bold())
                            .buttonStyle(.borderless)
                    }
                }
            } else {
                HStack {
                    Text("Property")
                        .font(.caption.weight(.medium))
                    Spacer()
                    Menu {
                        ForEach(availableProps) { prop in
                            Button {
                                selectedPropName = prop.propName
                                draftType = prop.dataType
                                draftValue = prop.dataType == .boolean ? "True" : ""
                            } label: {
                                Text(prop.propName)
                                Text(prop.dataType.rawValue)
                                if selectedPropName == prop.propName {
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                        Divider()
                        Button {
                            useCustomProp = true
                        } label: {
                            Label("Custom Property…", systemImage: "pencil")
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Text(selectedPropName.isEmpty ? "Select Property…" : selectedPropName)
                                .font(.caption.bold())
                                .lineLimit(1)
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.caption2)
                        }
                        .frame(minHeight: 34)
                    }
                }
            }

            if draftType == .boolean {
                Picker("Value", selection: $draftValue) {
                    Text("True").tag("True")
                    Text("False").tag("False")
                }
                .pickerStyle(.segmented)
            } else if !valuePicklist.isEmpty {
                StandardizedFieldPickerRow(
                    label: "Value",
                    value: $draftValue,
                    picklist: valuePicklist,
                    placeholder: "Select value…",
                    onSaveCustomValue: { val in
                        draftValue = val
                    }
                )
            } else {
                HStack(spacing: 8) {
                    TextField("Value", text: $draftValue)
                        .font(.caption)
                        .textFieldStyle(.roundedBorder)
                    Picker("Type", selection: $draftType) {
                        ForEach(BIMParameterDataType.allCases) { t in
                            Text(t.rawValue).tag(t)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 96)
                }
            }

            Button {
                let pset = selectedPset.trimmingCharacters(in: .whitespacesAndNewlines)
                let prop = selectedPropName.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !prop.isEmpty else { return }
                onCommit(CustomBIMParameter(
                    propertySetName: pset.isEmpty ? "Revit_Shared_Params" : pset,
                    name: prop,
                    value: draftValue.trimmingCharacters(in: .whitespacesAndNewlines),
                    dataType: draftType
                ))
                selectedPropName = ""
                draftValue = ""
            } label: {
                Label(actionTitle, systemImage: "plus.circle.fill")
                    .font(.caption.bold())
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .disabled(selectedPropName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .onAppear {
            if selectedPset.isEmpty, let first = availablePsets.first {
                selectedPset = first
            }
        }
    }
}
