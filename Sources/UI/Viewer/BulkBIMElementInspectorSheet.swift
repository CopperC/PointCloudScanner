import RealityGeometryIFC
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
    @State private var isShowingCustomWallSheet = false
    private let archetypeStore = CustomBIMArchetypeStore.shared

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
            .sheet(isPresented: $isShowingCustomWallSheet) {
                CustomAssemblyEditorSheet(
                    semanticClass: .wall,
                    schemaTarget: activeTemplate?.schemaTarget ?? .ifc4,
                    unitSystem: unitSystem,
                    initialEntity: "IfcWall",
                    onSaveAndApply: { custom in
                        patch.customArchetype = .set(custom)
                    }
                )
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
                    .background(FieldPalette.laserEmerald.opacity(0.14), in: RoundedRectangle(cornerRadius: 8))
                }
                .buttonStyle(.plain)
            }

            if aggregatedMissingCounts.isEmpty {
                Label("No missing required BIM fields across selection", systemImage: "checkmark.circle.fill")
                    .font(.caption)
                    .foregroundStyle(FieldPalette.laserEmerald)
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Missing BIM Data Hints")
                        .font(.caption2.bold())
                        .foregroundStyle(FieldPalette.safetyVermilion)
                    ForEach(aggregatedMissingCounts, id: \.name) { entry in
                        HStack {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .font(.caption2)
                                .foregroundStyle(FieldPalette.safetyVermilion)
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

    private func commonContext() -> IFCValueContext {
        let first = activeItems.first
        return IFCValueContext(
            schemaTarget: first?.profile.schemaTarget ?? activeTemplate?.schemaTarget ?? .ifc4,
            ifcEntity: first?.profile.ifcEntity ?? "IfcBuildingElementProxy",
            semanticClass: first?.semanticClass ?? .object,
            unitSystem: unitSystem,
            activeTemplate: activeTemplate
        )
    }

    private func disciplineContext(for semanticClass: SemanticClass, items: [BulkEditableBIMItem]) -> IFCValueContext {
        let first = items.first
        return IFCValueContext(
            schemaTarget: first?.profile.schemaTarget ?? activeTemplate?.schemaTarget ?? .ifc4,
            ifcEntity: first?.profile.ifcEntity ?? semanticClass.ifcEntity,
            semanticClass: first?.semanticClass ?? semanticClass,
            unitSystem: unitSystem,
            activeTemplate: activeTemplate
        )
    }

    private var commonEntityName: String? {
        let entities = Set(activeItems.map(\.profile.ifcEntity))
        return entities.count == 1 ? entities.first : nil
    }

    private var commonSection: some View {
        let ctx = commonContext()
        return Section("Common IFC & Readiness Fields") {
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
            if commonEntityName != nil {
                bulkTextRow(
                    label: "PredefinedType",
                    summary: BIMBulkEditEngine.summarize(activeItems.map(\.profile.predefinedType)),
                    edit: $patch.predefinedType,
                    picklist: IFCStandardValueRegistry.picklist(
                        for: .predefinedType,
                        context: ctx,
                        customValues: archetypeStore.customValues(for: .predefinedType, semanticClass: ctx.semanticClass)
                    ),
                    onSaveCustomValue: { archetypeStore.addCustomValue($0, for: .predefinedType, semanticClass: ctx.semanticClass) }
                )
            }
            bulkTextRow(
                label: "ObjectType",
                summary: BIMBulkEditEngine.summarize(activeItems.map(\.profile.objectType)),
                edit: $patch.objectType,
                picklist: IFCStandardValueRegistry.picklist(
                    for: .objectType,
                    context: ctx,
                    customValues: archetypeStore.customValues(for: .objectType, semanticClass: ctx.semanticClass)
                ),
                onSaveCustomValue: { archetypeStore.addCustomValue($0, for: .objectType, semanticClass: ctx.semanticClass) }
            )
            bulkTextRow(
                label: "Building",
                summary: BIMBulkEditEngine.summarize(activeItems.map(\.profile.spatialContainerBuilding)),
                edit: $patch.spatialContainerBuilding,
                picklist: IFCStandardValueRegistry.picklist(
                    for: .building,
                    context: ctx,
                    customValues: archetypeStore.customValues(for: .building, semanticClass: ctx.semanticClass)
                ),
                onSaveCustomValue: { archetypeStore.addCustomValue($0, for: .building, semanticClass: ctx.semanticClass) }
            )
            bulkTextRow(
                label: "Level / Storey",
                summary: BIMBulkEditEngine.summarize(activeItems.map(\.profile.spatialContainerStorey)),
                edit: $patch.spatialContainerStorey,
                picklist: IFCStandardValueRegistry.picklist(
                    for: .storey,
                    context: ctx,
                    customValues: archetypeStore.customValues(for: .storey, semanticClass: ctx.semanticClass)
                ),
                onSaveCustomValue: { archetypeStore.addCustomValue($0, for: .storey, semanticClass: ctx.semanticClass) }
            )
            bulkTextRow(
                label: "Zone / Room",
                summary: BIMBulkEditEngine.summarize(activeItems.map(\.profile.spatialContainerZone)),
                edit: $patch.spatialContainerZone,
                picklist: IFCStandardValueRegistry.picklist(
                    for: .zone,
                    context: ctx,
                    customValues: archetypeStore.customValues(for: .zone, semanticClass: ctx.semanticClass)
                ),
                onSaveCustomValue: { archetypeStore.addCustomValue($0, for: .zone, semanticClass: ctx.semanticClass) }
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
        let wallCtx = disciplineContext(for: .wall, items: wallItems)
        HStack {
            Text("Assembly Archetype")
                .font(.caption.weight(.medium))
            Spacer()
            Menu {
                Button("Keep Current") {
                    patch.wallAssemblyPreset = .unchanged
                    patch.customArchetype = .unchanged
                }
                Section("Standard Wall Assemblies (\(RevitWallAssemblyPreset.allCases.count))") {
                    ForEach(RevitWallAssemblyPreset.allCases) { preset in
                        Button("\(preset.rawValue) (\(thicknessLabel(preset.nominalThicknessMeters)))") {
                            patch.customArchetype = .unchanged
                            patch.wallAssemblyPreset = .set(preset)
                        }
                    }
                }
                let customWalls = archetypeStore.archetypes(for: .wall)
                if !customWalls.isEmpty {
                    Section("My Custom Assemblies") {
                        ForEach(customWalls) { custom in
                            Button("\(custom.name) (\(thicknessLabel(custom.nominalThicknessMeters)))") {
                                patch.wallAssemblyPreset = .unchanged
                                patch.customArchetype = .set(custom)
                            }
                        }
                    }
                }
                Divider()
                Button {
                    isShowingCustomWallSheet = true
                } label: {
                    Label("Add Custom Assembly…", systemImage: "plus.circle")
                }
            } label: {
                let label: String = if case let .set(custom) = patch.customArchetype {
                    custom.name
                } else if case let .set(preset) = patch.wallAssemblyPreset {
                    preset.rawValue
                } else {
                    "Choose…"
                }
                Text(label)
                    .font(.caption.bold())
                    .lineLimit(1)
                    .foregroundStyle((patch.wallAssemblyPreset.isEdited || patch.customArchetype.isEdited) ? FieldPalette.laserCyan : .primary)
            }
        }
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
            presets: RevitWallAssemblyPreset.allCases.map(\.nominalThicknessMeters),
            unitSystem: unitSystem
        )
        bulkTextRow(
            label: "PredefinedType",
            summary: BIMBulkEditEngine.summarize(profiles.map(\.predefinedType)),
            edit: $patch.predefinedType,
            picklist: IFCStandardValueRegistry.picklist(
                for: .predefinedType,
                context: wallCtx,
                customValues: archetypeStore.customValues(for: .predefinedType, semanticClass: .wall)
            ),
            onSaveCustomValue: { archetypeStore.addCustomValue($0, for: .predefinedType, semanticClass: .wall) }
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
            picklist: IFCStandardValueRegistry.picklist(
                for: .fireRating,
                context: wallCtx,
                customValues: archetypeStore.customValues(for: .fireRating, semanticClass: .wall)
            ),
            onSaveCustomValue: { archetypeStore.addCustomValue($0, for: .fireRating, semanticClass: .wall) }
        )
        bulkTextRow(
            label: "Acoustic Rating",
            summary: BIMBulkEditEngine.summarize(profiles.map { $0.wallCommon?.acousticRating ?? "" }),
            edit: $patch.wallAcousticRating,
            picklist: IFCStandardValueRegistry.picklist(
                for: .acousticRating,
                context: wallCtx,
                customValues: archetypeStore.customValues(for: .acousticRating, semanticClass: .wall)
            ),
            onSaveCustomValue: { archetypeStore.addCustomValue($0, for: .acousticRating, semanticClass: .wall) }
        )
        bulkTextRow(
            label: "Material",
            summary: BIMBulkEditEngine.summarize(profiles.map { $0.revitWall?.structuralMaterial ?? "" }),
            edit: $patch.wallStructuralMaterial,
            picklist: IFCStandardValueRegistry.picklist(
                for: .wallMaterial,
                context: wallCtx,
                customValues: archetypeStore.customValues(for: .wallMaterial, semanticClass: .wall)
            ),
            onSaveCustomValue: { archetypeStore.addCustomValue($0, for: .wallMaterial, semanticClass: .wall) }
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
            edit: $patch.wallBaseConstraint,
            picklist: IFCStandardValueRegistry.picklist(
                for: .wallBaseConstraint,
                context: wallCtx,
                customValues: archetypeStore.customValues(for: .wallBaseConstraint, semanticClass: .wall)
            ),
            onSaveCustomValue: { archetypeStore.addCustomValue($0, for: .wallBaseConstraint, semanticClass: .wall) }
        )
        bulkTextRow(
            label: "Top Constraint",
            summary: BIMBulkEditEngine.summarize(profiles.map { $0.revitWall?.topConstraint ?? "" }),
            edit: $patch.wallTopConstraint,
            picklist: IFCStandardValueRegistry.picklist(
                for: .wallTopConstraint,
                context: wallCtx,
                customValues: archetypeStore.customValues(for: .wallTopConstraint, semanticClass: .wall)
            ),
            onSaveCustomValue: { archetypeStore.addCustomValue($0, for: .wallTopConstraint, semanticClass: .wall) }
        )
    }

    @ViewBuilder
    private var slabSectionContent: some View {
        let profiles = slabItems.map(\.profile)
        let slabCtx = disciplineContext(for: .floor, items: slabItems)
        bulkFloatRow(
            label: "Thickness",
            summary: BIMBulkEditEngine.summarize(profiles.compactMap { $0.slabCovering?.nominalThicknessMeters }),
            edit: $patch.slabThicknessMeters,
            format: { thicknessLabel($0) },
            presets: [0.038, 0.1016, 0.1524, 0.2032, 0.2540, 0.3048],
            unitSystem: unitSystem
        )
        bulkTextRow(
            label: "Finish Material",
            summary: BIMBulkEditEngine.summarize(profiles.map { $0.slabCovering?.finishMaterial ?? "" }),
            edit: $patch.slabFinishMaterial,
            picklist: IFCStandardValueRegistry.picklist(
                for: .slabFinishMaterial,
                context: slabCtx,
                customValues: archetypeStore.customValues(for: .slabFinishMaterial, semanticClass: .floor)
            ),
            onSaveCustomValue: { archetypeStore.addCustomValue($0, for: .slabFinishMaterial, semanticClass: .floor) }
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
        let openCtx = disciplineContext(for: .door, items: openingItems)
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
            picklist: IFCStandardValueRegistry.picklist(
                for: .fireRating,
                context: openCtx,
                customValues: archetypeStore.customValues(for: .fireRating, semanticClass: .door)
            ),
            onSaveCustomValue: { archetypeStore.addCustomValue($0, for: .fireRating, semanticClass: .door) }
        )
        bulkTextRow(
            label: "Hardware / Glazing",
            summary: BIMBulkEditEngine.summarize(profiles.map { $0.opening?.specNotes ?? "" }),
            edit: $patch.openingSpecNotes,
            picklist: IFCStandardValueRegistry.picklist(
                for: .openingHardwareGlazing,
                context: openCtx,
                customValues: archetypeStore.customValues(for: .openingHardwareGlazing, semanticClass: .door)
            ),
            onSaveCustomValue: { archetypeStore.addCustomValue($0, for: .openingHardwareGlazing, semanticClass: .door) }
        )
        bulkTextRow(
            label: "Sleeve / Firestop",
            summary: BIMBulkEditEngine.summarize(profiles.map { $0.opening?.sleeveSpec ?? "" }),
            edit: $patch.openingSleeveSpec,
            picklist: IFCStandardValueRegistry.picklist(
                for: .penetrationFirestop,
                context: openCtx,
                customValues: archetypeStore.customValues(for: .penetrationFirestop, semanticClass: .penetration)
            ),
            onSaveCustomValue: { archetypeStore.addCustomValue($0, for: .penetrationFirestop, semanticClass: .penetration) }
        )
    }

    @ViewBuilder
    private var mepSectionContent: some View {
        let profiles = mepItems.map(\.profile)
        let mepCtx = disciplineContext(for: .pipe, items: mepItems)
        bulkTextRow(
            label: "System Class",
            summary: BIMBulkEditEngine.summarize(profiles.map { $0.mep?.systemClassification ?? "" }),
            edit: $patch.mepSystemClassification,
            picklist: IFCStandardValueRegistry.picklist(
                for: .mepSystemClassification,
                context: mepCtx,
                customValues: archetypeStore.customValues(for: .mepSystemClassification, semanticClass: .pipe)
            ),
            onSaveCustomValue: { archetypeStore.addCustomValue($0, for: .mepSystemClassification, semanticClass: .pipe) }
        )
        bulkTextRow(
            label: "Type / Schedule",
            summary: BIMBulkEditEngine.summarize(profiles.map { $0.mep?.typeName ?? "" }),
            edit: $patch.mepTypeName,
            picklist: IFCStandardValueRegistry.picklist(
                for: .mepTypeSchedule,
                context: mepCtx,
                customValues: archetypeStore.customValues(for: .mepTypeSchedule, semanticClass: .pipe)
            ),
            onSaveCustomValue: { archetypeStore.addCustomValue($0, for: .mepTypeSchedule, semanticClass: .pipe) }
        )
        bulkTextRow(
            label: "Material",
            summary: BIMBulkEditEngine.summarize(profiles.map { $0.mep?.material ?? "" }),
            edit: $patch.mepMaterial,
            picklist: IFCStandardValueRegistry.picklist(
                for: .mepMaterial,
                context: mepCtx,
                customValues: archetypeStore.customValues(for: .mepMaterial, semanticClass: .pipe)
            ),
            onSaveCustomValue: { archetypeStore.addCustomValue($0, for: .mepMaterial, semanticClass: .pipe) }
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
            presets: [0, 0.0254, 0.038, 0.0508, 0.0762],
            unitSystem: unitSystem
        )
    }

    private var sharedParameterSection: some View {
        Section("Add Standard IFC / Shared Property (\(activeItems.count))") {
            StandardIFCPropertyComposerView(
                context: commonContext(),
                actionTitle: "Stage IFC Property for All",
                onCommit: { param in
                    patch.addSharedParameter = param
                }
            )
            if let staged = patch.addSharedParameter {
                Text("Will add \(staged.propertySetName).\(staged.name) = \(staged.value)")
                    .font(.caption2)
                    .foregroundStyle(FieldPalette.laserCyan)
            }
        }
    }

    // MARK: - Helpers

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
