import SwiftUI

/// Revit-style Properties Palette for multi-object BIM data authoring:
/// shows shared values or `<Varies>`, distinct-value pickers, manual overrides,
/// aggregated missing-data hints, and collapsible per-discipline sections.
public struct BulkBIMElementInspectorSheet: View {
    @Environment(\.dismiss) private var dismiss

    @State private var activeItems: [BulkEditableBIMItem]
    @State private var patch = BIMBulkPatch()
    @State private var expandWalls = true
    @State private var expandSlabs = true
    @State private var expandOpenings = true
    @State private var expandMEP = true

    @State private var newMissingNote = ""
    @State private var newParamSet = "Revit_Shared_Params"
    @State private var newParamName = ""
    @State private var newParamValue = ""
    @State private var newParamType: BIMParameterDataType = .text

    let unitSystem: MeasurementUnitSystem
    let activeTemplate: IFCSchemaTemplate?
    let onApply: ([SelectableBIMTarget], BIMBulkPatch) -> Void

    public init(
        items: [BulkEditableBIMItem],
        unitSystem: MeasurementUnitSystem,
        activeTemplate: IFCSchemaTemplate? = nil,
        onApply: @escaping ([SelectableBIMTarget], BIMBulkPatch) -> Void
    ) {
        _activeItems = State(initialValue: items)
        self.unitSystem = unitSystem
        self.activeTemplate = activeTemplate
        self.onApply = onApply
    }

    private var wallItems: [BulkEditableBIMItem] {
        activeItems.filter { $0.semanticClass == .wall }
    }

    private var slabItems: [BulkEditableBIMItem] {
        activeItems.filter { $0.semanticClass == .floor || $0.semanticClass == .ceiling }
    }

    private var openingItems: [BulkEditableBIMItem] {
        activeItems.filter { $0.semanticClass == .door || $0.semanticClass == .window || $0.semanticClass == .penetration }
    }

    private var mepItems: [BulkEditableBIMItem] {
        activeItems.filter { $0.semanticClass == .pipe || $0.semanticClass == .duct || $0.semanticClass == .conduit }
    }

    private var previewProfiles: [(SemanticClass, IFCBIMProfile)] {
        activeItems.map { item in
            (item.semanticClass, BIMBulkEditEngine.apply(patch: patch, to: item.profile, semanticClass: item.semanticClass))
        }
    }

    private var aggregatedMissingCounts: [(name: String, count: Int)] {
        var counts: [String: Int] = [:]
        for (cls, profile) in previewProfiles {
            for hint in profile.missingDataHints(for: cls) where !hint.isCustomNote {
                counts[hint.fieldName, default: 0] += 1
            }
        }
        return counts.sorted { lhs, rhs in
            if lhs.value != rhs.value { return lhs.value > rhs.value }
            return lhs.key < rhs.key
        }.map { (name: $0.key, count: $0.value) }
    }

    private var allPreviewItemsReadyForSignOff: Bool {
        guard !previewProfiles.isEmpty else { return false }
        let allComplete = previewProfiles.allSatisfy { $0.1.hasAllRequiredFieldsFilled(for: $0.0) }
        let anyNotMarkedReady = previewProfiles.contains { $0.1.apsReadiness.infillStatus != .fieldVerifiedReady }
        return allComplete && anyNotMarkedReady
    }

    public var body: some View {
        NavigationStack {
            Form {
                selectionSummarySection
                commonSection

                if !wallItems.isEmpty {
                    Section {
                        DisclosureGroup("Wall Parameters (\(wallItems.count))", isExpanded: $expandWalls) {
                            wallSectionContent
                        }
                    }
                }
                if !slabItems.isEmpty {
                    Section {
                        DisclosureGroup("Floor / Ceiling Parameters (\(slabItems.count))", isExpanded: $expandSlabs) {
                            slabSectionContent
                        }
                    }
                }
                if !openingItems.isEmpty {
                    Section {
                        DisclosureGroup("Opening / Penetration Parameters (\(openingItems.count))", isExpanded: $expandOpenings) {
                            openingSectionContent
                        }
                    }
                }
                if !mepItems.isEmpty {
                    Section {
                        DisclosureGroup("MEP Run Parameters (\(mepItems.count))", isExpanded: $expandMEP) {
                            mepSectionContent
                        }
                    }
                }

                sharedParameterSection
            }
            .navigationTitle("Bulk Edit (\(activeItems.count) Items)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Apply (\(activeItems.count))") {
                        onApply(activeItems.map(\.target), patch)
                        dismiss()
                    }
                    .bold()
                    .disabled(activeItems.isEmpty || !patch.hasAnyChanges)
                }
            }
        }
    }

    // MARK: - Selection Summary & Missing-Data Hints

    private var selectionSummarySection: some View {
        Section("Selection & Missing BIM Data") {
            if let activeTemplate {
                HStack(spacing: 6) {
                    Image(systemName: "doc.badge.gearshape")
                        .font(.caption)
                        .foregroundStyle(.tint)
                    Text("Schema Template: \(activeTemplate.name)")
                        .font(.caption.bold())
                        .lineLimit(1)
                    Spacer()
                    Text(activeTemplate.schemaTarget.rawValue)
                        .font(.caption2.monospaced())
                        .foregroundStyle(.secondary)
                }
            }

            let summaryText = disciplineBreakdownText()
            Text(summaryText)
                .font(.caption.bold())
                .foregroundStyle(.secondary)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(activeItems) { item in
                        HStack(spacing: 4) {
                            Circle()
                                .fill(item.semanticClass.swiftUIColor)
                                .frame(width: 7, height: 7)
                            Text(item.element.displayName)
                                .font(.caption2)
                                .lineLimit(1)
                            if activeItems.count > 1 {
                                Button {
                                    activeItems.removeAll { $0.id == item.id }
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color(.tertiarySystemBackground), in: Capsule())
                    }
                }
            }

            if allPreviewItemsReadyForSignOff {
                Button {
                    patch.infillStatus = .set(.fieldVerifiedReady)
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.seal.fill")
                            .foregroundStyle(.green)
                        Text("All required fields filled — Mark All BIM Data Ready")
                            .font(.caption.bold())
                            .foregroundStyle(.green)
                        Spacer()
                    }
                    .padding(8)
                    .background(Color.green.opacity(0.14), in: RoundedRectangle(cornerRadius: 8))
                }
                .buttonStyle(.plain)
            }

            if aggregatedMissingCounts.isEmpty {
                Label("No missing required BIM fields across selection", systemImage: "checkmark.circle.fill")
                    .font(.caption)
                    .foregroundStyle(.green)
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Missing BIM Data Hints")
                        .font(.caption2.bold())
                        .foregroundStyle(.orange)
                    ForEach(aggregatedMissingCounts, id: \.name) { entry in
                        HStack {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .font(.caption2)
                                .foregroundStyle(.orange)
                            Text("\(entry.count) missing \(entry.name)")
                                .font(.caption)
                            Spacer()
                        }
                    }
                }
            }
        }
    }

    // MARK: - Common Section

    private var commonSection: some View {
        Section("Common IFC & Readiness Fields") {
            bulkEnumRow(
                label: "BIM Data Status",
                summary: BIMBulkEditEngine.summarize(activeItems.map(\.profile.apsReadiness.infillStatus)),
                edit: $patch.infillStatus,
                allCases: APSInfillStatus.allCases,
                titleFor: { $0.displayTitle }
            )
            bulkEnumRow(
                label: "Authoring Intent",
                summary: BIMBulkEditEngine.summarize(activeItems.map(\.profile.apsReadiness.authoringIntent)),
                edit: $patch.authoringIntent,
                allCases: APSAuthoringIntent.allCases,
                titleFor: { $0.rawValue }
            )
            bulkTextRow(
                label: "ObjectType",
                summary: BIMBulkEditEngine.summarize(activeItems.map(\.profile.objectType)),
                edit: $patch.objectType,
                presets: templateObjectTypePresets()
            )
            bulkTextRow(
                label: "Building",
                summary: BIMBulkEditEngine.summarize(activeItems.map(\.profile.spatialContainerBuilding)),
                edit: $patch.spatialContainerBuilding
            )
            bulkTextRow(
                label: "Level / Storey",
                summary: BIMBulkEditEngine.summarize(activeItems.map(\.profile.spatialContainerStorey)),
                edit: $patch.spatialContainerStorey
            )
            bulkTextRow(
                label: "Zone / Room",
                summary: BIMBulkEditEngine.summarize(activeItems.map(\.profile.spatialContainerZone)),
                edit: $patch.spatialContainerZone
            )
            bulkTextRow(
                label: "Notes",
                summary: BIMBulkEditEngine.summarize(activeItems.map(\.profile.apsReadiness.automationNotes)),
                edit: $patch.automationNotes
            )

            HStack(spacing: 8) {
                TextField("Add missing-data reminder to all…", text: $newMissingNote)
                    .font(.caption)
                Button("Stage") {
                    let trimmed = newMissingNote.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !trimmed.isEmpty else { return }
                    patch.addCustomMissingNote = trimmed
                    newMissingNote = ""
                }
                .font(.caption.bold())
                .disabled(newMissingNote.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            if let note = patch.addCustomMissingNote {
                Text("Will flag on all items: \"\(note)\"")
                    .font(.caption2)
                    .foregroundStyle(.blue)
            }
        }
    }

    // MARK: - Discipline Sections

    @ViewBuilder
    private var wallSectionContent: some View {
        let profiles = wallItems.map(\.profile)
        bulkEnumRow(
            label: "Assembly Preset",
            summary: BulkValueSummary(commonValue: nil, distinctValues: []),
            edit: $patch.wallAssemblyPreset,
            allCases: RevitWallAssemblyPreset.allCases,
            titleFor: { $0.rawValue }
        )
        bulkEnumRow(
            label: "Location Line",
            summary: BIMBulkEditEngine.summarize(profiles.compactMap { $0.revitWall?.locationLine }),
            edit: $patch.wallLocationLine,
            allCases: RevitWallLocationLine.allCases,
            titleFor: { $0.rawValue }
        )
        bulkFloatRow(
            label: "Thickness",
            summary: BIMBulkEditEngine.summarize(profiles.compactMap { $0.revitWall?.nominalThicknessMeters }),
            edit: $patch.wallThicknessMeters,
            format: { thicknessLabel($0) },
            presets: RevitWallAssemblyPreset.allCases.map(\.nominalThicknessMeters)
        )
        bulkEnumRow(
            label: "PredefinedType",
            summary: BIMBulkEditEngine.summarize(profiles.compactMap { IFCWallPredefinedType(rawValue: $0.predefinedType) }),
            edit: $patch.wallPredefinedType,
            allCases: IFCWallPredefinedType.allCases,
            titleFor: { $0.rawValue }
        )
        bulkEnumRow(
            label: "Phase Status",
            summary: BIMBulkEditEngine.summarize(profiles.compactMap { $0.wallCommon?.status }),
            edit: $patch.wallStatus,
            allCases: IFCElementStatus.allCases,
            titleFor: { $0.rawValue }
        )
        bulkTextRow(
            label: "Fire Rating",
            summary: BIMBulkEditEngine.summarize(profiles.map { $0.wallCommon?.fireRating ?? "" }),
            edit: $patch.wallFireRating,
            presets: mergedPresets(base: ["Non-Rated", "1 HR", "2 HR", "3 HR"], propertyName: "FireRating")
        )
        bulkTextRow(
            label: "Acoustic Rating",
            summary: BIMBulkEditEngine.summarize(profiles.map { $0.wallCommon?.acousticRating ?? "" }),
            edit: $patch.wallAcousticRating,
            presets: ["STC 40", "STC 45", "STC 50", "STC 55"]
        )
        bulkTextRow(
            label: "Material",
            summary: BIMBulkEditEngine.summarize(profiles.map { $0.revitWall?.structuralMaterial ?? "" }),
            edit: $patch.wallStructuralMaterial,
            presets: ["Concrete Masonry Unit", "Metal Stud / Gypsum", "Cast-in-Place Concrete"]
        )
        bulkBoolRow(
            label: "IsExternal",
            summary: BIMBulkEditEngine.summarize(profiles.compactMap { $0.wallCommon?.isExternal }),
            edit: $patch.wallIsExternal
        )
        bulkBoolRow(
            label: "LoadBearing",
            summary: BIMBulkEditEngine.summarize(profiles.compactMap { $0.wallCommon?.loadBearing }),
            edit: $patch.wallLoadBearing
        )
        bulkTextRow(
            label: "Base Constraint",
            summary: BIMBulkEditEngine.summarize(profiles.map { $0.revitWall?.baseConstraintLevel ?? "" }),
            edit: $patch.wallBaseConstraint
        )
        bulkTextRow(
            label: "Top Constraint",
            summary: BIMBulkEditEngine.summarize(profiles.map { $0.revitWall?.topConstraint ?? "" }),
            edit: $patch.wallTopConstraint
        )
    }

    @ViewBuilder
    private var slabSectionContent: some View {
        let profiles = slabItems.map(\.profile)
        bulkFloatRow(
            label: "Thickness",
            summary: BIMBulkEditEngine.summarize(profiles.compactMap { $0.slabCovering?.nominalThicknessMeters }),
            edit: $patch.slabThicknessMeters,
            format: { thicknessLabel($0) },
            presets: [0.038, 0.1016, 0.1524, 0.2032]
        )
        bulkTextRow(
            label: "Finish Material",
            summary: BIMBulkEditEngine.summarize(profiles.map { $0.slabCovering?.finishMaterial ?? "" }),
            edit: $patch.slabFinishMaterial,
            presets: ["Concrete", "2'×4' ACT Grid", "Epoxy Flooring", "Gypsum Board"]
        )
        bulkEnumRow(
            label: "Phase Status",
            summary: BIMBulkEditEngine.summarize(profiles.compactMap { $0.slabCovering?.status }),
            edit: $patch.slabStatus,
            allCases: IFCElementStatus.allCases,
            titleFor: { $0.rawValue }
        )
        bulkBoolRow(
            label: "IsExternal",
            summary: BIMBulkEditEngine.summarize(profiles.compactMap { $0.slabCovering?.isExternal }),
            edit: $patch.slabIsExternal
        )
        bulkBoolRow(
            label: "LoadBearing",
            summary: BIMBulkEditEngine.summarize(profiles.compactMap { $0.slabCovering?.loadBearing }),
            edit: $patch.slabLoadBearing
        )
    }

    @ViewBuilder
    private var openingSectionContent: some View {
        let profiles = openingItems.map(\.profile)
        bulkEnumRow(
            label: "Phase Status",
            summary: BIMBulkEditEngine.summarize(profiles.compactMap { $0.opening?.status }),
            edit: $patch.openingStatus,
            allCases: IFCElementStatus.allCases,
            titleFor: { $0.rawValue }
        )
        bulkTextRow(
            label: "Fire Rating",
            summary: BIMBulkEditEngine.summarize(profiles.map { $0.opening?.fireRating ?? "" }),
            edit: $patch.openingFireRating,
            presets: ["Non-Rated", "45 Min", "90 Min", "2 HR UL"]
        )
        bulkTextRow(
            label: "Hardware / Glazing",
            summary: BIMBulkEditEngine.summarize(profiles.map { $0.opening?.specNotes ?? "" }),
            edit: $patch.openingSpecNotes
        )
        bulkTextRow(
            label: "Sleeve / Firestop",
            summary: BIMBulkEditEngine.summarize(profiles.map { $0.opening?.sleeveSpec ?? "" }),
            edit: $patch.openingSleeveSpec
        )
    }

    @ViewBuilder
    private var mepSectionContent: some View {
        let profiles = mepItems.map(\.profile)
        bulkTextRow(
            label: "System Class",
            summary: BIMBulkEditEngine.summarize(profiles.map { $0.mep?.systemClassification ?? "" }),
            edit: $patch.mepSystemClassification,
            presets: ["Chilled Water Supply", "Domestic Cold Water", "Supply Air", "Return Air", "Power Conduit"]
        )
        bulkTextRow(
            label: "Type / Schedule",
            summary: BIMBulkEditEngine.summarize(profiles.map { $0.mep?.typeName ?? "" }),
            edit: $patch.mepTypeName
        )
        bulkTextRow(
            label: "Material",
            summary: BIMBulkEditEngine.summarize(profiles.map { $0.mep?.material ?? "" }),
            edit: $patch.mepMaterial,
            presets: ["Copper Type L", "Schedule 40 Steel", "Galvanized Sheet Metal", "EMT", "PVC"]
        )
        bulkEnumRow(
            label: "Phase Status",
            summary: BIMBulkEditEngine.summarize(profiles.compactMap { $0.mep?.status }),
            edit: $patch.mepStatus,
            allCases: IFCElementStatus.allCases,
            titleFor: { $0.rawValue }
        )
        bulkFloatRow(
            label: "Insulation",
            summary: BIMBulkEditEngine.summarize(profiles.compactMap { $0.mep?.insulationThicknessMeters }),
            edit: $patch.mepInsulationThicknessMeters,
            format: { thicknessLabel($0) },
            presets: [0, 0.0254, 0.038, 0.0508]
        )
    }

    private var sharedParameterSection: some View {
        Section("Add Shared Parameter to All (\(activeItems.count))") {
            TextField("Property Set", text: $newParamSet)
                .font(.caption)
            TextField("Parameter Name", text: $newParamName)
            HStack(spacing: 8) {
                TextField("Value", text: $newParamValue)
                Picker("Type", selection: $newParamType) {
                    ForEach(BIMParameterDataType.allCases) { t in
                        Text(t.rawValue).tag(t)
                    }
                }
                .labelsHidden()
                .frame(width: 96)
            }
            Button("Stage Shared Parameter") {
                let name = newParamName.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !name.isEmpty else { return }
                let pset = newParamSet.trimmingCharacters(in: .whitespacesAndNewlines)
                patch.addSharedParameter = CustomBIMParameter(
                    propertySetName: pset.isEmpty ? "Revit_Shared_Params" : pset,
                    name: name,
                    value: newParamValue.trimmingCharacters(in: .whitespacesAndNewlines),
                    dataType: newParamType
                )
            }
            .disabled(newParamName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            if let staged = patch.addSharedParameter {
                Text("Will add \(staged.propertySetName).\(staged.name) = \(staged.value)")
                    .font(.caption2)
                    .foregroundStyle(.blue)
            }
        }
    }

    // MARK: - Reusable <Varies> Row Builders

    private func bulkTextRow(
        label: String,
        summary: BulkValueSummary<String>,
        edit: Binding<BulkFieldEdit<String>>,
        presets: [String] = []
    ) -> some View {
        let placeholder = summary.isVaries ? "<Varies>" : (summary.commonValue?.isEmpty == true ? "(Empty)" : "Type value…")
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
                    if !presets.isEmpty {
                        Section("Common Presets") {
                            ForEach(presets, id: \.self) { p in
                                Button(p) { edit.wrappedValue = .set(p) }
                            }
                        }
                    }
                } label: {
                    Text(edit.wrappedValue.isEdited ? "Edited ▾" : (summary.isVaries ? "<Varies> ▾" : "Pick ▾"))
                        .font(.caption2.bold())
                        .foregroundStyle(edit.wrappedValue.isEdited ? Color.blue : (summary.isVaries ? Color.orange : Color.secondary))
                }
            }
            TextField(placeholder, text: textBinding)
                .font(.caption)
                .textFieldStyle(.roundedBorder)
        }
        .padding(.vertical, 2)
    }

    private func bulkEnumRow<T: Hashable & Sendable>(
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
                    .foregroundStyle(edit.wrappedValue.isEdited ? Color.blue : (summary.isVaries ? Color.orange : Color.primary))
            }
        }
    }

    private func bulkBoolRow(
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

    private func bulkFloatRow(
        label: String,
        summary: BulkValueSummary<Float>,
        edit: Binding<BulkFieldEdit<Float>>,
        format: @escaping (Float) -> String,
        presets: [Float]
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
                    .foregroundStyle(edit.wrappedValue.isEdited ? Color.blue : (summary.isVaries ? Color.orange : Color.primary))
            }
        }
    }

    private func templateObjectTypePresets() -> [String] {
        guard let activeTemplate else { return [] }
        let present = Set(activeItems.map(\.semanticClass))
        var values: [String] = []
        for cls in present {
            if let rule = activeTemplate.classRule(for: cls) {
                values.append(contentsOf: rule.availableObjectTypes)
            }
        }
        return Array(Set(values)).sorted()
    }

    private func mergedPresets(base: [String], propertyName: String) -> [String] {
        guard let activeTemplate else { return base }
        let fromTemplate = activeTemplate.propertyRules
            .filter { $0.propertyName == propertyName }
            .flatMap(\.allowedValues)
        return Array(Set(base + fromTemplate)).sorted()
    }

    private func disciplineBreakdownText() -> String {
        var counts: [SemanticClass: Int] = [:]
        for item in activeItems {
            counts[item.semanticClass, default: 0] += 1
        }
        let parts = counts.sorted { $0.key.rawValue < $1.key.rawValue }.map { cls, n in
            "\(n) \(cls.title)\(n == 1 ? "" : "s")"
        }
        return "\(activeItems.count) Selected • " + parts.joined(separator: ", ")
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
