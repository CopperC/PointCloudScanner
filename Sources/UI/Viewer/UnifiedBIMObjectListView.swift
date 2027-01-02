import SwiftUI

enum ViewerBIMElementHelper {
    @MainActor
    static func resolveSelectedElement(
        _ target: SelectableBIMTarget,
        in bim: BIMAuthoringSession
    ) -> BIMEditableElement? {
        switch target {
        case let .group(id):
            bim.activeGroups.first { $0.id == id }.map { .group($0) }
        case let .opening(id):
            bim.activeOpenings.first { $0.id == id }.map { .opening($0) }
        case let .mepRun(id):
            bim.activeMEPRuns.first { $0.id == id }.map { .mepRun($0) }
        case let .penetration(id):
            bim.activePenetrations.first { $0.id == id }.map { .penetration($0) }
        }
    }

    @MainActor
    static func resolveBIMProfile(
        for element: BIMEditableElement,
        scan: ScanMetadata,
        bim: BIMAuthoringSession
    ) -> IFCBIMProfile {
        let floorY = StructuralIntersectionEngine.finishedFloorElevation(
            from: bim.activeGroups,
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
        in bim: BIMAuthoringSession
    ) -> (openings: Int, penetrations: Int, edges: Int) {
        guard case let .group(group) = element else { return (0, 0, 0) }
        return (
            openings: bim.hostedOpenings(for: group).count,
            penetrations: bim.hostedPenetrations(for: group).count,
            edges: bim.activeEdges.filter { $0.groupAName == group.name || $0.groupBName == group.name }.count
        )
    }

    @MainActor
    static func openBIMInspector(
        for element: BIMEditableElement,
        readOnly: Bool,
        bim: BIMAuthoringSession,
        modals: inout ViewerModalState
    ) {
        modals.inspectingIsReadOnly = readOnly
        if case let .group(g) = element, let hydrated = bim.ensureBIMProfile(for: g.id) {
            modals.inspectingBIMElement = .group(hydrated)
        } else {
            modals.inspectingBIMElement = element
        }
    }

    @MainActor
    static func saveBIMElement(
        _ element: BIMEditableElement,
        reclassifiedTo newClass: SemanticClass?,
        in bim: BIMAuthoringSession
    ) {
        switch element {
        case let .group(g):
            bim.updateGroup(g)
            if let newClass {
                bim.reclassifyGroup(id: g.id, to: newClass)
            }
        case let .opening(o):
            bim.updateOpening(o)
        case let .mepRun(r):
            bim.updateMEPRun(r)
        case let .penetration(p):
            bim.updatePenetration(p)
        }
    }

    @MainActor
    static func allEditableTargets(in bim: BIMAuthoringSession) -> [(SelectableBIMTarget, BIMEditableElement)] {
        var list: [(SelectableBIMTarget, BIMEditableElement)] = []
        for g in bim.activeGroups { list.append((.group(g.id), .group(g))) }
        for o in bim.activeOpenings { list.append((.opening(o.id), .opening(o))) }
        for r in bim.activeMEPRuns { list.append((.mepRun(r.id), .mepRun(r))) }
        for p in bim.activePenetrations { list.append((.penetration(p.id), .penetration(p))) }
        return list
    }

    @MainActor
    static func allBulkEditableItems(scan: ScanMetadata, bim: BIMAuthoringSession) -> [BulkEditableBIMItem] {
        allEditableTargets(in: bim).map { target, element in
            BulkEditableBIMItem(
                target: target,
                element: element,
                profile: resolveBIMProfile(for: element, scan: scan, bim: bim)
            )
        }
    }

    @MainActor
    static func resolveBulkEditableItems(
        selectedTargets: Set<SelectableBIMTarget>,
        scan: ScanMetadata,
        bim: BIMAuthoringSession
    ) -> [BulkEditableBIMItem] {
        allEditableTargets(in: bim).compactMap { target, element in
            guard selectedTargets.contains(target) else { return nil }
            return BulkEditableBIMItem(
                target: target,
                element: element,
                profile: resolveBIMProfile(for: element, scan: scan, bim: bim)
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
    @Bindable var bim: BIMAuthoringSession
    let scan: ScanMetadata
    let unitSystem: MeasurementUnitSystem
    let element: BIMEditableElement
    let isReadOnly: Bool
    let onInspect: (BIMEditableElement, Bool) -> Void
    var onSwitchToEdit: (() -> Void)?

    var body: some View {
        let profile = ViewerBIMElementHelper.resolveBIMProfile(for: element, scan: scan, bim: bim)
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
                    .background((isReady ? FieldPalette.laserEmerald : FieldPalette.safetyVermilion).opacity(0.2), in: Capsule())
                    .foregroundStyle(isReady ? FieldPalette.laserEmerald : FieldPalette.safetyVermilion)
            }

            if !isReady, !missingHints.isEmpty {
                Text("Missing: \(missingHints.prefix(3).map(\.fieldName).joined(separator: ", "))\(missingHints.count > 3 ? " (+\(missingHints.count - 3))" : "")")
                    .font(.caption2)
                    .foregroundStyle(FieldPalette.safetyVermilion)
                    .lineLimit(2)
            }

            if case let .group(group) = element, let summary = group.planeSummary {
                HStack(spacing: 10) {
                    Text("\(AECUnitFormatter.length(summary.widthMeters, system: unitSystem)) × \(AECUnitFormatter.length(summary.heightMeters, system: unitSystem))")
                    if let revit = profile.revitWall {
                        Text("• \(revit.locationLine.rawValue)")
                            .lineLimit(1)
                    }
                }
                .font(.caption2.monospacedDigit())
                .foregroundStyle(.secondary)
            }

            if case let .group(group) = element, group.semanticClass == .wall {
                let childOpenings = bim.hostedOpenings(for: group)
                let childPens = bim.hostedPenetrations(for: group)
                if !childOpenings.isEmpty || !childPens.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            Text("Hosted (\(childOpenings.count + childPens.count)):")
                                .font(.caption2.bold())
                                .foregroundStyle(.secondary)
                            ForEach(childOpenings) { op in
                                Button {
                                    bim.selectedBIMTarget = .opening(op.id)
                                } label: {
                                    Text(op.bimProfile?.tag ?? op.openingClass.title)
                                        .font(.caption2.bold())
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 3)
                                        .background(op.openingClass.swiftUIColor.opacity(0.2), in: Capsule())
                                        .foregroundStyle(op.openingClass.swiftUIColor)
                                }
                                .buttonStyle(.plain)
                            }
                            ForEach(childPens) { pen in
                                Button {
                                    bim.selectedBIMTarget = .penetration(pen.id)
                                } label: {
                                    Text(pen.bimProfile?.tag ?? "PEN")
                                        .font(.caption2.bold())
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 3)
                                        .background(Color.pink.opacity(0.2), in: Capsule())
                                        .foregroundStyle(Color.pink)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            } else if case let .opening(op) = element {
                let hostWall = bim.activeGroups.first {
                    $0.semanticClass == .wall && ($0.id == op.parentWallGroupID || $0.name == op.parentWallName)
                }
                if let hostWall {
                    Button {
                        bim.selectedBIMTarget = .group(hostWall.id)
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.up.left.square")
                                .font(.caption2)
                            Text("Host Wall: \(hostWall.name)")
                                .font(.caption2.bold())
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Color.accentColor.opacity(0.16), in: Capsule())
                        .foregroundStyle(Color.accentColor)
                    }
                    .buttonStyle(.plain)
                } else {
                    Text("Unhosted — Assign Host Wall in Inspector")
                        .font(.caption2.bold())
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Color.orange.opacity(0.2), in: Capsule())
                        .foregroundStyle(Color.orange)
                }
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
        .sonosInspectorCard(cornerRadius: 12)
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(Color.accentColor.opacity(0.55), lineWidth: 1)
        )
    }
}

struct UnifiedBIMObjectListView: View {
    @Bindable var bim: BIMAuthoringSession
    let scan: ScanMetadata
    let isReadOnly: Bool
    @Binding var modelState: ModelTabState
    let onInspectElement: (BIMEditableElement, Bool) -> Void
    let onOpenBulkInspector: () -> Void
    @State private var collapsedWallIDs: Set<UUID> = []

    var body: some View {
        let total = bim.activeGroups.count + bim.activeOpenings.count + bim.activeMEPRuns.count + bim.activePenetrations.count
        if total == 0 {
            Text("No classified IFC objects yet. Switch to Model → Create New to classify walls, floors, openings, or MEP runs.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.vertical, 4)
        } else {
            let allItems = ViewerBIMElementHelper.allBulkEditableItems(scan: scan, bim: bim)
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
                        } else if let current = bim.selectedBIMTarget {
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
            } else if isReadOnly || !modelState.bimFilterCriteria.isActive {
                nestedWallTreeView(items: filteredItems)
            } else {
                ForEach(filteredItems) { item in
                    bimObjectRow(
                        target: item.target,
                        element: item.element,
                        subtitle: subtitleForBIMItem(item),
                        onDelete: {
                            bim.deleteBIMTargets([item.target])
                            modelState.multiSelectedTargets.remove(item.target)
                        }
                    )
                }
            }
        }
    }

    @ViewBuilder
    private func nestedWallTreeView(items: [BulkEditableBIMItem]) -> some View {
        let wallsByID = Dictionary(
            bim.activeGroups.filter { $0.semanticClass == .wall }.map { ($0.id, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        let wallsByName = Dictionary(
            bim.activeGroups.filter { $0.semanticClass == .wall }.map { ($0.name, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        let grouped = groupItemsByHostWall(items: items, wallsByID: wallsByID, wallsByName: wallsByName)

        ForEach(grouped.topLevel) { item in
            if case let .group(wall) = item.element, wall.semanticClass == .wall {
                let children = grouped.childrenByWall[wall.id] ?? []
                let isCollapsed = collapsedWallIDs.contains(wall.id)
                let openCount = children.count { if case .opening = $0.element { return true }; return false }
                let penCount = children.count { if case .penetration = $0.element { return true }; return false }
                let badge = hostChildBadge(openings: openCount, penetrations: penCount)

                bimObjectRow(
                    target: item.target,
                    element: item.element,
                    subtitle: badge.map { "\(subtitleForBIMItem(item)) • \($0)" } ?? subtitleForBIMItem(item),
                    onDelete: {
                        bim.deleteBIMTargets([item.target])
                        modelState.multiSelectedTargets.remove(item.target)
                    },
                    disclosureToggle: children.isEmpty ? nil : (
                        isExpanded: !isCollapsed,
                        toggle: {
                            if isCollapsed {
                                collapsedWallIDs.remove(wall.id)
                            } else {
                                collapsedWallIDs.insert(wall.id)
                            }
                        }
                    )
                )

                if !children.isEmpty, !isCollapsed {
                    VStack(spacing: 4) {
                        ForEach(children) { child in
                            HStack(spacing: 0) {
                                Rectangle()
                                    .fill(Color.accentColor.opacity(0.35))
                                    .frame(width: 2)
                                    .padding(.vertical, 2)
                                    .padding(.leading, 12)
                                    .padding(.trailing, 6)
                                bimObjectRow(
                                    target: child.target,
                                    element: child.element,
                                    subtitle: subtitleForBIMItem(child),
                                    onDelete: {
                                        bim.deleteBIMTargets([child.target])
                                        modelState.multiSelectedTargets.remove(child.target)
                                    }
                                )
                            }
                        }
                    }
                }
            } else {
                bimObjectRow(
                    target: item.target,
                    element: item.element,
                    subtitle: subtitleForBIMItem(item),
                    onDelete: {
                        bim.deleteBIMTargets([item.target])
                        modelState.multiSelectedTargets.remove(item.target)
                    }
                )
            }
        }

        if !grouped.unhosted.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 5) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.caption2)
                        .foregroundStyle(.orange)
                    Text("Unhosted Openings (Needs Host Wall)")
                        .font(.caption2.bold())
                        .foregroundStyle(.orange)
                }
                .padding(.top, 4)
                ForEach(grouped.unhosted) { orphan in
                    bimObjectRow(
                        target: orphan.target,
                        element: orphan.element,
                        subtitle: subtitleForBIMItem(orphan),
                        onDelete: {
                            bim.deleteBIMTargets([orphan.target])
                            modelState.multiSelectedTargets.remove(orphan.target)
                        }
                    )
                }
            }
        }
    }

    private func groupItemsByHostWall(
        items: [BulkEditableBIMItem],
        wallsByID: [UUID: PointGroup],
        wallsByName: [String: PointGroup]
    ) -> (topLevel: [BulkEditableBIMItem], childrenByWall: [UUID: [BulkEditableBIMItem]], unhosted: [BulkEditableBIMItem]) {
        var topLevel: [BulkEditableBIMItem] = []
        var childrenByWall: [UUID: [BulkEditableBIMItem]] = [:]
        var unhosted: [BulkEditableBIMItem] = []

        for item in items {
            switch item.element {
            case let .opening(op):
                let host = op.parentWallGroupID.flatMap { wallsByID[$0] } ?? wallsByName[op.parentWallName]
                if let host {
                    childrenByWall[host.id, default: []].append(item)
                } else {
                    unhosted.append(item)
                }
            case let .penetration(pen):
                let host = wallsByID[pen.hostPlaneGroupID] ?? wallsByName[pen.hostPlaneName]
                if let host {
                    childrenByWall[host.id, default: []].append(item)
                } else {
                    topLevel.append(item)
                }
            case .group, .mepRun:
                topLevel.append(item)
            }
        }
        return (topLevel, childrenByWall, unhosted)
    }

    private func hostChildBadge(openings: Int, penetrations: Int) -> String? {
        var parts: [String] = []
        if openings > 0 {
            parts.append("\(openings) Opening\(openings == 1 ? "" : "s")")
        }
        if penetrations > 0 {
            parts.append("\(penetrations) Pen\(penetrations == 1 ? "" : "s")")
        }
        return parts.isEmpty ? nil : parts.joined(separator: " • ")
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
            .sonosInspectorCard(cornerRadius: 10)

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
                        let chipColor: Color = mode == .missingData ? FieldPalette.safetyVermilion : FieldPalette.laserEmerald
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

            if modelState.bimFilterCriteria.isActive, !filteredItems.isEmpty, !modelState.isMultiSelectMode {
                Button {
                    modelState.isMultiSelectMode = true
                    modelState.multiSelectedTargets = Set(filteredTargets)
                    onOpenBulkInspector()
                } label: {
                    Label("Bulk Edit Shown (\(filteredItems.count))", systemImage: "square.and.pencil")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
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
        onDelete: (() -> Void)?,
        disclosureToggle: (isExpanded: Bool, toggle: () -> Void)? = nil
    ) -> some View {
        let isMultiSelected = !isReadOnly && modelState.isMultiSelectMode && modelState.multiSelectedTargets.contains(target)
        let isSelected = isMultiSelected || (!modelState.isMultiSelectMode && bim.selectedBIMTarget == target)
        let profile = ViewerBIMElementHelper.resolveBIMProfile(for: element, scan: scan, bim: bim)
        let isReady = profile.apsReadiness.infillStatus == .fieldVerifiedReady
        let missingHints = profile.missingDataHints(for: element.semanticClass)
        let hintSummary = missingHints.prefix(2).map(\.fieldName).joined(separator: ", ")

        return HStack(spacing: 8) {
            if let disclosureToggle {
                Button(action: disclosureToggle.toggle) {
                    Image(systemName: disclosureToggle.isExpanded ? "chevron.down" : "chevron.right")
                        .font(.caption2.bold())
                        .foregroundStyle(.secondary)
                        .frame(width: 18, height: 22)
                }
                .buttonStyle(.borderless)
            }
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
                        .foregroundStyle(isReady ? FieldPalette.laserEmerald : FieldPalette.safetyVermilion)
                    if isReady {
                        Text("BIM Ready • \(subtitle)")
                            .lineLimit(1)
                    } else if !hintSummary.isEmpty {
                        Text("Missing: \(hintSummary)\(missingHints.count > 2 ? " (+\(missingHints.count - 2))" : "")")
                            .foregroundStyle(FieldPalette.safetyVermilion)
                            .lineLimit(1)
                    } else {
                        Text("Ready to sign off • \(subtitle)")
                            .foregroundStyle(FieldPalette.laserEmerald)
                            .lineLimit(1)
                    }
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
            }
            Spacer()
            if !modelState.isMultiSelectMode {
                Button {
                    bim.selectedBIMTarget = target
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
                bim.selectedBIMTarget = isSelected ? nil : target
            }
        }
    }
}
