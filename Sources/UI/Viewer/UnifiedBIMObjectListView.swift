import SwiftUI

enum ViewerBIMElementHelper {
    @MainActor
    static func resolveSelectedElement(
        _ target: SelectableBIMTarget,
        in viewModel: ScanLibraryViewModel
    ) -> BIMEditableElement? {
        switch target {
        case let .group(id):
            viewModel.bim.activeGroups.first { $0.id == id }.map { .group($0) }
        case let .opening(id):
            viewModel.bim.activeOpenings.first { $0.id == id }.map { .opening($0) }
        case let .mepRun(id):
            viewModel.bim.activeMEPRuns.first { $0.id == id }.map { .mepRun($0) }
        case let .penetration(id):
            viewModel.bim.activePenetrations.first { $0.id == id }.map { .penetration($0) }
        }
    }

    @MainActor
    static func resolveBIMProfile(
        for element: BIMEditableElement,
        scan: ScanMetadata,
        viewModel: ScanLibraryViewModel
    ) -> IFCBIMProfile {
        let floorY = StructuralIntersectionEngine.finishedFloorElevation(
            from: viewModel.bim.activeGroups,
            fallbackMinY: scan.bounds.minY
        )
        switch element {
        case let .group(g):
            return g.bimProfile ?? IFCBIMProfile.makeDefault(
                context: IFCBIMProfile.BuildContext(
                    groupID: g.id,
                    semanticClass: g.semanticClass,
                    sequenceIndex: 1,
                    planeSummary: g.planeSummary,
                    jobsite: scan.jobsite,
                    floorElevationY: floorY
                )
            )
        case let .opening(o):
            return o.bimProfile ?? IFCBIMProfile.makeForOpening(o, sequenceIndex: 1, jobsite: scan.jobsite)
        case let .mepRun(r):
            return r.bimProfile ?? IFCBIMProfile.makeForMEPRun(r, sequenceIndex: 1, jobsite: scan.jobsite)
        case let .penetration(p):
            return p.bimProfile ?? IFCBIMProfile.makeForPenetration(p, sequenceIndex: 1, jobsite: scan.jobsite)
        }
    }

    @MainActor
    static func resolveQACounts(
        for element: BIMEditableElement,
        in viewModel: ScanLibraryViewModel
    ) -> (openings: Int, penetrations: Int, edges: Int) {
        guard case let .group(group) = element else { return (0, 0, 0) }
        return (
            openings: viewModel.bim.hostedOpenings(for: group).count,
            penetrations: viewModel.bim.hostedPenetrations(for: group).count,
            edges: viewModel.bim.activeEdges.filter { $0.groupAName == group.name || $0.groupBName == group.name }.count
        )
    }

    @MainActor
    static func openBIMInspector(
        for element: BIMEditableElement,
        readOnly: Bool,
        viewModel: ScanLibraryViewModel,
        modals: inout ViewerModalState
    ) {
        modals.inspectingIsReadOnly = readOnly
        if case let .group(g) = element, let hydrated = viewModel.bim.ensureBIMProfile(for: g.id) {
            modals.inspectingBIMElement = .group(hydrated)
        } else {
            modals.inspectingBIMElement = element
        }
    }

    @MainActor
    static func saveBIMElement(
        _ element: BIMEditableElement,
        reclassifiedTo newClass: SemanticClass?,
        in viewModel: ScanLibraryViewModel
    ) {
        switch element {
        case let .group(g):
            viewModel.bim.updateGroup(g)
            if let newClass {
                viewModel.bim.reclassifyGroup(id: g.id, to: newClass)
            }
        case let .opening(o):
            viewModel.bim.updateOpening(o)
        case let .mepRun(r):
            viewModel.bim.updateMEPRun(r)
        case let .penetration(p):
            viewModel.bim.updatePenetration(p)
        }
    }

    @MainActor
    static func allEditableTargets(in viewModel: ScanLibraryViewModel) -> [(SelectableBIMTarget, BIMEditableElement)] {
        var list: [(SelectableBIMTarget, BIMEditableElement)] = []
        for g in viewModel.bim.activeGroups { list.append((.group(g.id), .group(g))) }
        for o in viewModel.bim.activeOpenings { list.append((.opening(o.id), .opening(o))) }
        for r in viewModel.bim.activeMEPRuns { list.append((.mepRun(r.id), .mepRun(r))) }
        for p in viewModel.bim.activePenetrations { list.append((.penetration(p.id), .penetration(p))) }
        return list
    }

    @MainActor
    static func allBulkEditableItems(scan: ScanMetadata, viewModel: ScanLibraryViewModel) -> [BulkEditableBIMItem] {
        allEditableTargets(in: viewModel).map { target, element in
            BulkEditableBIMItem(
                target: target,
                element: element,
                profile: resolveBIMProfile(for: element, scan: scan, viewModel: viewModel)
            )
        }
    }

    @MainActor
    static func resolveBulkEditableItems(
        selectedTargets: Set<SelectableBIMTarget>,
        scan: ScanMetadata,
        viewModel: ScanLibraryViewModel
    ) -> [BulkEditableBIMItem] {
        allEditableTargets(in: viewModel).compactMap { target, element in
            guard selectedTargets.contains(target) else { return nil }
            return BulkEditableBIMItem(
                target: target,
                element: element,
                profile: resolveBIMProfile(for: element, scan: scan, viewModel: viewModel)
            )
        }
    }
}

struct ViewerAxisSlider: View {
    let label: String
    @Binding var value: Float
    let range: ClosedRange<Float>

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(label)
                Spacer()
                Text(String(format: "%.2f m", value))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            .font(.caption)
            Slider(value: $value, in: range)
        }
    }
}

struct SelectedBIMElementCardView: View {
    @Bindable var viewModel: ScanLibraryViewModel
    let scan: ScanMetadata
    let element: BIMEditableElement
    let isReadOnly: Bool
    let onInspect: (BIMEditableElement, Bool) -> Void
    var onSwitchToEdit: (() -> Void)?

    var body: some View {
        let profile = ViewerBIMElementHelper.resolveBIMProfile(for: element, scan: scan, viewModel: viewModel)
        let isReady = profile.apsReadiness.infillStatus == .fieldVerifiedReady
        let missingHints = profile.missingDataHints(for: element.semanticClass)
        let hintCount = missingHints.count

        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Circle()
                    .fill(element.semanticClass.swiftUIColor)
                    .frame(width: 9, height: 9)
                Text(element.displayName)
                    .font(.subheadline.bold())
                    .lineLimit(1)
                Spacer()
                Text(profile.ifcEntity)
                    .font(.caption2.monospaced())
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 8) {
                Text(profile.objectType)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer()
                Text(isReady ? "BIM Ready" : (hintCount == 0 ? "Sign Off Ready" : "\(hintCount) Missing"))
                    .font(.caption2.bold())
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background((isReady ? Color.green : Color.orange).opacity(0.2), in: Capsule())
                    .foregroundStyle(isReady ? .green : .orange)
            }

            if !isReady, !missingHints.isEmpty {
                Text("Missing: \(missingHints.prefix(3).map(\.fieldName).joined(separator: ", "))\(missingHints.count > 3 ? " (+\(missingHints.count - 3))" : "")")
                    .font(.caption2)
                    .foregroundStyle(.orange)
                    .lineLimit(2)
            }

            if case let .group(group) = element, let summary = group.planeSummary {
                HStack(spacing: 10) {
                    Text("\(AECUnitFormatter.length(summary.widthMeters, system: viewModel.unitSystem)) × \(AECUnitFormatter.length(summary.heightMeters, system: viewModel.unitSystem))")
                    if let revit = profile.revitWall {
                        Text("• \(revit.locationLine.rawValue)")
                            .lineLimit(1)
                    }
                }
                .font(.caption2.monospacedDigit())
                .foregroundStyle(.secondary)
            }

            HStack(spacing: 8) {
                Button {
                    onInspect(element, isReadOnly)
                } label: {
                    Label(
                        isReadOnly ? "Inspect Full IFC Data" : "Edit IFC & APS Data",
                        systemImage: isReadOnly ? "doc.text.magnifyingglass" : "slider.horizontal.3"
                    )
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)

                if isReadOnly, let onSwitchToEdit {
                    Button("Edit", action: onSwitchToEdit)
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                }
            }
        }
        .padding(10)
        .background(Color(.tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 10))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(Color.accentColor.opacity(0.55), lineWidth: 1)
        )
    }
}

struct UnifiedBIMObjectListView: View {
    @Bindable var viewModel: ScanLibraryViewModel
    let scan: ScanMetadata
    let isReadOnly: Bool
    @Binding var modelState: ModelTabState
    let onInspectElement: (BIMEditableElement, Bool) -> Void
    let onOpenBulkInspector: () -> Void

    var body: some View {
        let total = viewModel.bim.activeGroups.count + viewModel.bim.activeOpenings.count + viewModel.bim.activeMEPRuns.count + viewModel.bim.activePenetrations.count
        if total == 0 {
            Text("No classified IFC objects yet. Switch to Model → Create New to classify walls, floors, openings, or MEP runs.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.vertical, 4)
        } else {
            let allItems = ViewerBIMElementHelper.allBulkEditableItems(scan: scan, viewModel: viewModel)
            let facets = BIMFilterEngine.extractFacets(from: allItems)
            let filteredItems = isReadOnly ? allItems : BIMFilterEngine.filter(allItems, criteria: modelState.bimFilterCriteria)

            Divider()
            HStack {
                Text(isReadOnly ? "Exportable IFC Objects (\(total))" : "Showing \(filteredItems.count) of \(allItems.count) IFC Objects")
                    .font(.caption.bold())
                    .foregroundStyle(.secondary)
                Spacer()
                if !isReadOnly {
                    if modelState.bimFilterCriteria.isActive {
                        Button("Reset") {
                            modelState.bimFilterCriteria.reset()
                        }
                        .font(.caption2.bold())
                        .buttonStyle(.borderless)
                    }
                    Button {
                        modelState.isMultiSelectMode.toggle()
                        if !modelState.isMultiSelectMode {
                            modelState.multiSelectedTargets.removeAll()
                        } else if let current = viewModel.bim.selectedBIMTarget {
                            modelState.multiSelectedTargets.insert(current)
                        }
                    } label: {
                        Label(
                            modelState.isMultiSelectMode ? "Done" : "Select Multiple",
                            systemImage: modelState.isMultiSelectMode ? "checkmark.circle.fill" : "checklist"
                        )
                        .font(.caption2.bold())
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                }
            }

            if !isReadOnly {
                bimFilterControls(facets: facets)
                scopeCurationBar(allItems: allItems, filteredItems: filteredItems)
            }

            if filteredItems.isEmpty {
                Text("No IFC objects match the active filters.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 6)
            } else {
                ForEach(filteredItems) { item in
                    bimObjectRow(
                        target: item.target,
                        element: item.element,
                        subtitle: subtitleForBIMItem(item),
                        onDelete: {
                            viewModel.bim.deleteBIMTargets([item.target])
                            modelState.multiSelectedTargets.remove(item.target)
                        }
                    )
                }
            }
        }
    }

    private func subtitleForBIMItem(_ item: BulkEditableBIMItem) -> String {
        switch item.element {
        case let .group(group):
            group.bimProfile?.objectType ?? group.semanticClass.ifcDisplayTitle
        case let .opening(opening):
            "\(opening.openingClass.ifcEntity) • \(opening.parentWallName)"
        case let .mepRun(run):
            "\(run.semanticClass.ifcEntity) • \(run.tradeSizeLabel)"
        case let .penetration(pen):
            "IfcOpeningElement • \(pen.hostPlaneName)"
        }
    }

    private func bimFilterControls(facets: BIMFilterFacets) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TextField("Search name, type, level, fire rating, material…", text: $modelState.bimFilterCriteria.searchText)
                    .font(.caption)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                if !modelState.bimFilterCriteria.searchText.isEmpty {
                    Button {
                        modelState.bimFilterCriteria.searchText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(Color(.tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 8))

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(facets.presentClasses) { entry in
                        let cls = entry.value
                        let isOn = modelState.bimFilterCriteria.selectedClasses.contains(cls)
                        Button {
                            if isOn {
                                modelState.bimFilterCriteria.selectedClasses.remove(cls)
                            } else {
                                modelState.bimFilterCriteria.selectedClasses.insert(cls)
                            }
                        } label: {
                            Text("\(cls.title) (\(entry.count))")
                                .font(.caption2.bold())
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(isOn ? cls.swiftUIColor.opacity(0.28) : Color(.tertiarySystemBackground), in: Capsule())
                                .foregroundStyle(isOn ? cls.swiftUIColor : .secondary)
                        }
                        .buttonStyle(.plain)
                    }

                    ForEach([BIMReadinessFilter.missingData, .bimDataReady, .readyToSignOff]) { mode in
                        let isOn = modelState.bimFilterCriteria.readiness == mode
                        let chipColor: Color = mode == .missingData ? .orange : .green
                        Button {
                            modelState.bimFilterCriteria.readiness = isOn ? .all : mode
                        } label: {
                            Text(mode.rawValue)
                                .font(.caption2.bold())
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(isOn ? chipColor.opacity(0.28) : Color(.tertiarySystemBackground), in: Capsule())
                                .foregroundStyle(isOn ? chipColor : .secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            DisclosureGroup(isExpanded: $modelState.isShowingAttributeFilters) {
                VStack(alignment: .leading, spacing: 6) {
                    enumFilterMenu(
                        label: "Creation Scope",
                        current: modelState.bimFilterCriteria.categoryScope.rawValue,
                        isActive: modelState.bimFilterCriteria.categoryScope != .all
                    ) {
                        ForEach(BIMElementCategoryScope.allCases) { scope in
                            Button(scope.rawValue) { modelState.bimFilterCriteria.categoryScope = scope }
                        }
                    }

                    enumFilterMenu(
                        label: "BIM Data Status",
                        current: modelState.bimFilterCriteria.readiness.rawValue,
                        isActive: modelState.bimFilterCriteria.readiness != .all
                    ) {
                        ForEach(BIMReadinessFilter.allCases) { status in
                            Button(status.rawValue) { modelState.bimFilterCriteria.readiness = status }
                        }
                    }

                    optionalFacetMenu(
                        label: "Authoring Intent",
                        selected: Binding(
                            get: { modelState.bimFilterCriteria.authoringIntent?.rawValue },
                            set: { val in modelState.bimFilterCriteria.authoringIntent = val.flatMap(APSAuthoringIntent.init(rawValue:)) }
                        ),
                        options: facets.intents.map { ($0.value.rawValue, $0.count) }
                    )

                    optionalFacetMenu(
                        label: "Lifecycle Status",
                        selected: Binding(
                            get: { modelState.bimFilterCriteria.lifecycleStatus?.rawValue },
                            set: { val in modelState.bimFilterCriteria.lifecycleStatus = val.flatMap(IFCElementStatus.init(rawValue:)) }
                        ),
                        options: facets.lifecycleStatuses.map { ($0.value.rawValue, $0.count) }
                    )

                    optionalFacetMenu(label: "Level / Storey", selected: $modelState.bimFilterCriteria.storey, options: facets.storeys.map { ($0.value, $0.count) })
                    optionalFacetMenu(label: "Zone / Room", selected: $modelState.bimFilterCriteria.zone, options: facets.zones.map { ($0.value, $0.count) })
                    optionalFacetMenu(label: "ObjectType", selected: $modelState.bimFilterCriteria.objectType, options: facets.objectTypes.map { ($0.value, $0.count) })
                    optionalFacetMenu(label: "Fire Rating", selected: $modelState.bimFilterCriteria.fireRating, options: facets.fireRatings.map { ($0.value, $0.count) })
                    optionalFacetMenu(label: "Material / System", selected: $modelState.bimFilterCriteria.materialOrSystem, options: facets.materialsAndSystems.map { ($0.value, $0.count) })
                    optionalFacetMenu(label: "Missing BIM Field", selected: $modelState.bimFilterCriteria.missingFieldName, options: facets.missingFields.map { ($0.value, $0.count) })
                }
                .padding(.top, 6)
            } label: {
                HStack(spacing: 6) {
                    Label("More Attribute Filters", systemImage: "line.3.horizontal.decrease.circle")
                        .font(.caption.bold())
                    if modelState.bimFilterCriteria.activeFilterCount > 0 {
                        Text("\(modelState.bimFilterCriteria.activeFilterCount)")
                            .font(.caption2.bold())
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1)
                            .background(Color.accentColor.opacity(0.22), in: Capsule())
                    }
                }
            }
        }
    }

    private func enumFilterMenu(
        label: String,
        current: String,
        isActive: Bool,
        @ViewBuilder content: () -> some View
    ) -> some View {
        HStack {
            Text(label)
                .font(.caption2.weight(.medium))
                .foregroundStyle(.secondary)
            Spacer()
            Menu {
                content()
            } label: {
                Text("\(current) ▾")
                    .font(.caption2.bold())
                    .foregroundStyle(isActive ? Color.accentColor : .primary)
            }
        }
    }

    private func optionalFacetMenu(
        label: String,
        selected: Binding<String?>,
        options: [(String, Int)]
    ) -> some View {
        HStack {
            Text(label)
                .font(.caption2.weight(.medium))
                .foregroundStyle(.secondary)
            Spacer()
            Menu {
                Button("Any") { selected.wrappedValue = nil }
                ForEach(options, id: \.0) { value, count in
                    Button("\(value) (\(count))") {
                        selected.wrappedValue = value
                    }
                }
            } label: {
                Text("\(selected.wrappedValue ?? "Any") ▾")
                    .font(.caption2.bold())
                    .lineLimit(1)
                    .foregroundStyle(selected.wrappedValue != nil ? Color.accentColor : .primary)
            }
        }
    }

    private func scopeCurationBar(
        allItems: [BulkEditableBIMItem],
        filteredItems: [BulkEditableBIMItem]
    ) -> some View {
        let allTargetsSet = Set(allItems.map(\.target))
        let filteredTargets = filteredItems.map(\.target)
        let unselectedOthers = Array(allTargetsSet.subtracting(modelState.multiSelectedTargets))

        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Button {
                    modelState.isMultiSelectMode = true
                    modelState.multiSelectedTargets = Set(filteredTargets)
                } label: {
                    Label("Select All Shown (\(filteredItems.count))", systemImage: "checkmark.square")
                        .font(.caption2.bold())
                }
                .buttonStyle(.bordered)
                .controlSize(.mini)
                .disabled(filteredItems.isEmpty)

                Menu {
                    Button("Select All Shown (\(filteredItems.count))") {
                        modelState.isMultiSelectMode = true
                        modelState.multiSelectedTargets = Set(filteredTargets)
                    }
                    .disabled(filteredItems.isEmpty)

                    Button("Select Inverse (\(unselectedOthers.count))") {
                        modelState.isMultiSelectMode = true
                        modelState.multiSelectedTargets = Set(unselectedOthers)
                    }
                    .disabled(allItems.isEmpty)

                    if !modelState.multiSelectedTargets.isEmpty {
                        Divider()
                        Button("Bulk Edit Selected (\(modelState.multiSelectedTargets.count))") {
                            onOpenBulkInspector()
                        }
                        Button("Delete Selected IFC Objects (\(modelState.multiSelectedTargets.count)) — Keep Points", role: .destructive) {
                            let c = modelState.multiSelectedTargets.count
                            modelState.pendingDeleteTitle = "Delete \(c) IFC Object\(c == 1 ? "" : "s")?"
                            modelState.pendingDeleteTargets = Array(modelState.multiSelectedTargets)
                        }
                        if !unselectedOthers.isEmpty {
                            Button("Keep Only Selected (Delete \(unselectedOthers.count) Others) — Keep Points", role: .destructive) {
                                modelState.pendingDeleteTitle = "Keep Only Selected & Delete \(unselectedOthers.count) Other IFC Object\(unselectedOthers.count == 1 ? "" : "s")?"
                                modelState.pendingDeleteTargets = unselectedOthers
                            }
                        }
                    }

                    Divider()
                    Button("Clear All IFC Objects (\(allItems.count)) — Keep Points", role: .destructive) {
                        modelState.pendingDeleteTitle = "Clear All \(allItems.count) IFC Objects?"
                        modelState.pendingDeleteTargets = Array(allTargetsSet)
                    }
                    .disabled(allItems.isEmpty)
                } label: {
                    Label("Curate ▾", systemImage: "slider.horizontal.2.square.on.square")
                        .font(.caption2.bold())
                }
                .buttonStyle(.bordered)
                .controlSize(.mini)

                if !modelState.multiSelectedTargets.isEmpty {
                    Spacer()
                    Button("Clear") {
                        modelState.multiSelectedTargets.removeAll()
                    }
                    .font(.caption2.bold())
                    .buttonStyle(.borderless)
                }
            }

            if modelState.isMultiSelectMode, !modelState.multiSelectedTargets.isEmpty {
                HStack(spacing: 8) {
                    Button(action: onOpenBulkInspector) {
                        Label("Bulk Edit (\(modelState.multiSelectedTargets.count))", systemImage: "square.and.pencil")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)

                    Button(role: .destructive) {
                        let c = modelState.multiSelectedTargets.count
                        modelState.pendingDeleteTitle = "Delete \(c) IFC Object\(c == 1 ? "" : "s")?"
                        modelState.pendingDeleteTargets = Array(modelState.multiSelectedTargets)
                    } label: {
                        Label("Delete (\(modelState.multiSelectedTargets.count))", systemImage: "trash")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }
        }
    }

    private func bimObjectRow(
        target: SelectableBIMTarget,
        element: BIMEditableElement,
        subtitle: String,
        onDelete: (() -> Void)?
    ) -> some View {
        let isMultiSelected = !isReadOnly && modelState.isMultiSelectMode && modelState.multiSelectedTargets.contains(target)
        let isSelected = isMultiSelected || (!modelState.isMultiSelectMode && viewModel.bim.selectedBIMTarget == target)
        let profile = ViewerBIMElementHelper.resolveBIMProfile(for: element, scan: scan, viewModel: viewModel)
        let isReady = profile.apsReadiness.infillStatus == .fieldVerifiedReady
        let missingHints = profile.missingDataHints(for: element.semanticClass)
        let hintSummary = missingHints.prefix(2).map(\.fieldName).joined(separator: ", ")

        return HStack(spacing: 8) {
            if !isReadOnly, modelState.isMultiSelectMode {
                Image(systemName: isMultiSelected ? "checkmark.square.fill" : "square")
                    .foregroundStyle(isMultiSelected ? Color.accentColor : .secondary)
            }
            Circle()
                .fill(element.semanticClass.swiftUIColor)
                .frame(width: 9, height: 9)
            VStack(alignment: .leading, spacing: 2) {
                Text(element.displayName)
                    .font(.subheadline.weight(.medium))
                    .lineLimit(1)
                HStack(spacing: 4) {
                    Image(systemName: isReady ? "checkmark.seal.fill" : "exclamationmark.triangle.fill")
                        .font(.caption2)
                        .foregroundStyle(isReady ? .green : .orange)
                    if isReady {
                        Text("BIM Ready • \(subtitle)")
                            .lineLimit(1)
                    } else if !hintSummary.isEmpty {
                        Text("Missing: \(hintSummary)\(missingHints.count > 2 ? " (+\(missingHints.count - 2))" : "")")
                            .foregroundStyle(.orange)
                            .lineLimit(1)
                    } else {
                        Text("Ready to sign off • \(subtitle)")
                            .foregroundStyle(.green)
                            .lineLimit(1)
                    }
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
            }
            Spacer()
            if !modelState.isMultiSelectMode {
                Button {
                    viewModel.bim.selectedBIMTarget = target
                    onInspectElement(element, isReadOnly)
                } label: {
                    Text(isReadOnly ? "IFC" : "Edit")
                        .font(.caption2.bold())
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Color.accentColor.opacity(0.18), in: Capsule())
                        .foregroundStyle(Color.accentColor)
                }
                .buttonStyle(.borderless)
                if !isReadOnly, let onDelete {
                    Button(role: .destructive, action: onDelete) {
                        Image(systemName: "trash")
                            .font(.caption)
                    }
                    .buttonStyle(.borderless)
                }
            }
        }
        .padding(8)
        .background(
            isSelected ? Color.accentColor.opacity(0.14) : Color(.tertiarySystemBackground),
            in: RoundedRectangle(cornerRadius: 8)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(isSelected ? Color.accentColor : Color.clear, lineWidth: 1.5)
        )
        .contentShape(Rectangle())
        .onTapGesture {
            if !isReadOnly, modelState.isMultiSelectMode {
                if modelState.multiSelectedTargets.contains(target) {
                    modelState.multiSelectedTargets.remove(target)
                } else {
                    modelState.multiSelectedTargets.insert(target)
                }
            } else {
                viewModel.bim.selectedBIMTarget = isSelected ? nil : target
            }
        }
    }
}
