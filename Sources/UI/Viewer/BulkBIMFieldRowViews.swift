import RealityGeometryIFC
import SwiftUI

extension BulkBIMElementInspectorSheet {
    func bulkTextRow(
        label: String,
        summary: BulkValueSummary<String>,
        edit: Binding<BulkFieldEdit<String>>,
        picklist: StandardizedPicklistGroups? = nil,
        presets: [String] = [],
        onSaveCustomValue: ((String) -> Void)? = nil
    ) -> some View {
        let placeholder = summary.isVaries ? "<Varies>" : (summary.commonValue?.isEmpty == true ? "(Empty)" : "Select or type…")
        let textBinding = Binding<String>(
            get: {
                if case let .set(v) = edit.wrappedValue { return v }
                return summary.commonValue ?? ""
            },
            set: { edit.wrappedValue = .set($0) }
        )

        return VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(label)
                    .font(.caption.weight(.medium))
                Spacer()
                Menu {
                    Button("Keep Current" + (summary.isVaries ? " (<Varies>)" : "")) {
                        edit.wrappedValue = .unchanged
                    }
                    if !summary.distinctValues.isEmpty {
                        Section("In Selection") {
                            ForEach(summary.distinctValues) { entry in
                                let display = entry.value.isEmpty ? "(Empty)" : entry.value
                                Button("\(display) (\(entry.count))") {
                                    edit.wrappedValue = .set(entry.value)
                                }
                            }
                        }
                    }
                    if let picklist {
                        if !picklist.templateValues.isEmpty {
                            Section("Project Template") {
                                ForEach(picklist.templateValues, id: \.self) { p in
                                    Button(p) { edit.wrappedValue = .set(p) }
                                }
                            }
                        }
                        if !picklist.customValues.isEmpty {
                            Section("My Custom Values") {
                                ForEach(picklist.customValues, id: \.self) { p in
                                    Button(p) { edit.wrappedValue = .set(p) }
                                }
                            }
                        }
                        if !picklist.standardEnumValues.isEmpty {
                            Section("buildingSMART Standard") {
                                ForEach(picklist.standardEnumValues, id: \.self) { p in
                                    Button(p) { edit.wrappedValue = .set(p) }
                                }
                            }
                        }
                        if !picklist.industryPresets.isEmpty {
                            Section(picklist.industrySectionTitle) {
                                ForEach(picklist.industryPresets, id: \.self) { p in
                                    Button(p) { edit.wrappedValue = .set(p) }
                                }
                            }
                        }
                    } else if !presets.isEmpty {
                        Section("Common Presets") {
                            ForEach(presets, id: \.self) { p in
                                Button(p) { edit.wrappedValue = .set(p) }
                            }
                        }
                    }
                } label: {
                    Text(edit.wrappedValue.isEdited ? "Edited ▾" : (summary.isVaries ? "<Varies> ▾" : "Pick ▾"))
                        .font(.caption2.bold())
                        .foregroundStyle(edit.wrappedValue.isEdited ? FieldPalette.laserCyan : (summary.isVaries ? FieldPalette.safetyVermilion : .secondary))
                        .frame(minHeight: 28)
                }
            }
            HStack(spacing: 6) {
                TextField(placeholder, text: textBinding)
                    .font(.caption)
                    .textFieldStyle(.roundedBorder)
                if case let .set(typed) = edit.wrappedValue,
                   !typed.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                   let onSaveCustomValue {
                    Button("Save") {
                        onSaveCustomValue(typed.trimmingCharacters(in: .whitespacesAndNewlines))
                    }
                    .font(.caption2.bold())
                    .buttonStyle(.borderless)
                }
            }
        }
        .padding(.vertical, 2)
    }

    func bulkEnumRow<T: Hashable & Sendable>(
        label: String,
        summary: BulkValueSummary<T>,
        edit: Binding<BulkFieldEdit<T>>,
        allCases: [T],
        titleFor: @escaping (T) -> String
    ) -> some View {
        let currentLabel: String = if case let .set(v) = edit.wrappedValue {
            titleFor(v)
        } else if let common = summary.commonValue {
            titleFor(common)
        } else if summary.isVaries {
            "<Varies>"
        } else {
            "Choose…"
        }

        return HStack {
            Text(label)
                .font(.caption.weight(.medium))
            Spacer()
            Menu {
                Button("Keep Current" + (summary.isVaries ? " (<Varies>)" : "")) {
                    edit.wrappedValue = .unchanged
                }
                if !summary.distinctValues.isEmpty {
                    Section("In Selection") {
                        ForEach(summary.distinctValues) { entry in
                            Button("\(titleFor(entry.value)) (\(entry.count))") {
                                edit.wrappedValue = .set(entry.value)
                            }
                        }
                    }
                }
                Section("All Options") {
                    ForEach(allCases, id: \.self) { opt in
                        Button(titleFor(opt)) {
                            edit.wrappedValue = .set(opt)
                        }
                    }
                }
            } label: {
                Text(currentLabel)
                    .font(.caption.bold())
                    .foregroundStyle(edit.wrappedValue.isEdited ? FieldPalette.laserCyan : (summary.isVaries ? FieldPalette.safetyVermilion : .primary))
            }
        }
    }

    func bulkBoolRow(
        label: String,
        summary: BulkValueSummary<Bool>,
        edit: Binding<BulkFieldEdit<Bool>>
    ) -> some View {
        let stateTag: Int = switch edit.wrappedValue {
        case .unchanged:
            summary.commonValue == true ? 1 : (summary.commonValue == false ? 0 : -1)
        case let .set(val):
            val ? 1 : 0
        }
        let pickerBinding = Binding<Int>(
            get: { stateTag },
            set: { tag in
                if tag == -1 { edit.wrappedValue = .unchanged } else { edit.wrappedValue = .set(tag == 1) }
            }
        )

        return HStack {
            Text(label)
                .font(.caption.weight(.medium))
            Spacer()
            Picker(label, selection: pickerBinding) {
                Text("No").tag(0)
                Text(summary.isVaries ? "<Varies>" : "Keep").tag(-1)
                Text("Yes").tag(1)
            }
            .pickerStyle(.segmented)
            .frame(maxWidth: 190)
        }
    }

    func bulkFloatRow(
        label: String,
        summary: BulkValueSummary<Float>,
        edit: Binding<BulkFieldEdit<Float>>,
        format: @escaping (Float) -> String,
        presets: [Float],
        unitSystem: MeasurementUnitSystem = .imperial
    ) -> some View {
        let display: String = if case let .set(v) = edit.wrappedValue {
            format(v)
        } else if let common = summary.commonValue {
            format(common)
        } else if summary.isVaries {
            "<Varies>"
        } else {
            "Choose…"
        }
        let unitLabel = unitSystem == .imperial ? "in" : "mm"
        let factor: Float = unitSystem == .imperial ? 39.3701 : 1000.0

        return VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(label)
                    .font(.caption.weight(.medium))
                Spacer()
                Menu {
                    Button("Keep Current" + (summary.isVaries ? " (<Varies>)" : "")) {
                        edit.wrappedValue = .unchanged
                    }
                    if !summary.distinctValues.isEmpty {
                        Section("In Selection") {
                            ForEach(summary.distinctValues) { entry in
                                Button("\(format(entry.value)) (\(entry.count))") {
                                    edit.wrappedValue = .set(entry.value)
                                }
                            }
                        }
                    }
                    Section("Standard Sizes") {
                        ForEach(Array(Set(presets)).sorted(), id: \.self) { val in
                            Button(format(val)) {
                                edit.wrappedValue = .set(val)
                            }
                        }
                    }
                } label: {
                    Text(display)
                        .font(.caption.bold().monospacedDigit())
                        .foregroundStyle(edit.wrappedValue.isEdited ? FieldPalette.laserCyan : (summary.isVaries ? FieldPalette.safetyVermilion : .primary))
                }
            }
            HStack(spacing: 6) {
                Text("Custom (\(unitLabel)):")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                TextField(unitSystem == .imperial ? "e.g. 7.25" : "e.g. 185", text: Binding(
                    get: {
                        if case let .set(v) = edit.wrappedValue {
                            return String(format: unitSystem == .imperial ? "%.2f" : "%.0f", v * factor)
                        }
                        return ""
                    },
                    set: { raw in
                        if let parsed = Float(raw.trimmingCharacters(in: .whitespacesAndNewlines)), parsed > 0 {
                            edit.wrappedValue = .set(parsed / factor)
                        } else if raw.isEmpty {
                            edit.wrappedValue = .unchanged
                        }
                    }
                ))
                .keyboardType(.decimalPad)
                .font(.caption.monospacedDigit())
                .textFieldStyle(.roundedBorder)
                .frame(maxWidth: 96)
            }
        }
    }
}
