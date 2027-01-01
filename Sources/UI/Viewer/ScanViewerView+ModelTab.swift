import SwiftUI

extension ScanViewerView {
    var planarSelectionControls: some View {
        VStack(alignment: .leading, spacing: 12) {
            Picker("Mode", selection: $relateInteractionMode) {
                ForEach(RelateInteractionMode.allCases) { mode in
                    Text(mode.rawValue).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .onChange(of: relateInteractionMode) { _, newMode in
                if newMode != .createNew {
                    planarSeedPicks = []
                    planarSelection = nil
                    planarError = nil
                }
                if newMode != .autoClassify {
                    previewingCandidateID = nil
                }
            }

            if relateInteractionMode == .selectEdit {
                Button {
                    isShowingTemplatesSheet = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "doc.badge.gearshape")
                            .font(.caption)
                        Text(viewModel.activeIFCTemplate.map { "IFC Template: \($0.name)" } ?? "Load Contracted IFC Schema Template…")
                            .font(.caption.bold())
                            .lineLimit(1)
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption2)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color(.tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 8))
                }
                .buttonStyle(.plain)

                Button {
                    isShowingIFCCatalogSheet = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "books.vertical.fill")
                            .font(.caption)
                            .foregroundStyle(.tint)
                        Text("Browse Full IFC4 & IFC4.3 Standard Library")
                            .font(.caption.bold())
                            .lineLimit(1)
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color(.tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 8))
                }
                .buttonStyle(.plain)

                Text(isMultiSelectMode
                    ? "Tap objects in 3D or the list below to build a batch for Revit-style bulk editing (<Varies>)."
                    : "Tap any classified IFC object in 3D or below to edit its IFC class, Revit parameters, and BIM Data Readiness.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                if !isMultiSelectMode, let target = viewModel.selectedBIMTarget, let element = resolveSelectedElement(target) {
                    selectedElementCard(element, isReadOnly: false)
                }

                if !viewModel.activeGroups.isEmpty {
                    ifcConstraintReviewCard
                }

                unifiedBIMObjectList(isReadOnly: false)
            } else if relateInteractionMode == .autoClassify {
                autoClassifyControls
            } else {
                Picker("Primitive", selection: $relatePrimitiveMode) {
                    ForEach(RelatePrimitiveMode.allCases) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .onChange(of: relatePrimitiveMode) { _, _ in
                    planarSeedPicks = []
                    planarSelection = nil
                    planarError = nil
                }

                if relatePrimitiveMode == .plane {
                    Text("Planar Selection Mode")
                        .font(.caption.bold())
                        .foregroundStyle(.secondary)

                    Picker("Pick Mode", selection: $planarPickMode) {
                        ForEach(PlanarPickMode.allCases) { mode in
                            Text(mode.shortTitle).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: planarPickMode) { _, _ in
                        planarSeedPicks = []
                        planarSelection = nil
                        planarError = nil
                    }

                    Text(planarPickMode.description)
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    HStack(spacing: 8) {
                        if !planarSeedPicks.isEmpty, planarSelection == nil {
                            Button("Undo Pick") {
                                planarSeedPicks.removeLast()
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }

                        if planarSelection != nil || !planarSeedPicks.isEmpty {
                            Button("Clear Plane", role: .destructive) {
                                planarSeedPicks = []
                                planarSelection = nil
                                planarError = nil
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }

                        Spacer()

                        if planarSelection == nil, !viewModel.activePoints.isEmpty {
                            Button {
                                showTopologyOverlay.toggle()
                            } label: {
                                Image(systemName: "cube.transparent")
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .tint(showTopologyOverlay ? .purple : .secondary)

                            Button("Demo Wall") {
                                pickDemoWallSeeds()
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }
                    }
                } else {
                    mepRunControls
                }

                if let planarError {
                    Text(planarError)
                        .font(.caption)
                        .foregroundStyle(.red)
                }

                if relatePrimitiveMode == .plane, let plane = planarSelection {
                    planarModelInspector(plane)
                }
            }

            mepSummarySections

            if !viewModel.activeEdges.isEmpty || !viewModel.activeCorners.isEmpty {
                Divider()
                Text("Structural Edges (\(viewModel.activeEdges.count)) & Corners (\(viewModel.activeCorners.count))")
                    .font(.caption.bold())
                    .foregroundStyle(.secondary)

                ForEach(viewModel.activeEdges) { edge in
                    HStack(spacing: 6) {
                        Image(systemName: "line.diagonal")
                            .font(.caption)
                            .foregroundStyle(.green)
                        VStack(alignment: .leading, spacing: 1) {
                            Text("\(edge.kind.rawValue): \(edge.groupAName) ∩ \(edge.groupBName)")
                                .font(.caption2.weight(.medium))
                            Text(String(format: "Length %.2f m • Angle %.1f°", edge.lengthMeters, edge.dihedralAngleDegrees))
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                    .padding(7)
                    .background(Color(.tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 8))
                }

                ForEach(viewModel.activeCorners) { corner in
                    HStack(spacing: 6) {
                        Image(systemName: "skew")
                            .font(.caption)
                            .foregroundStyle(.yellow)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(corner.parentGroupNames.joined(separator: " ∩ "))
                                .font(.caption2.weight(.medium))
                            if let aff = corner.elevationAFFMeters {
                                Text("Corner AFF \(AECUnitFormatter.length(aff, system: viewModel.unitSystem))")
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                        }
                        Spacer()
                    }
                    .padding(7)
                    .background(Color(.tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 8))
                }
            }

            if !viewModel.activeRelationships.isEmpty {
                Divider()
                Text("Inferred Spatial Relationships (\(viewModel.activeRelationships.count))")
                    .font(.caption.bold())
                    .foregroundStyle(.secondary)

                ForEach(viewModel.activeRelationships) { rel in
                    HStack(spacing: 6) {
                        Image(systemName: "point.3.connected.trianglepath.dotted")
                            .font(.caption)
                            .foregroundStyle(.tint)
                        VStack(alignment: .leading, spacing: 1) {
                            Text("\(rel.sourceName) ↔ \(rel.targetName)")
                                .font(.caption.weight(.medium))
                            Text(rel.kind.summaryLabel)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                    .padding(7)
                    .background(Color(.tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 8))
                }
            }
        }
    }

    var autoClassifyControls: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Deterministic 6-stage constraint solver: locks floor/ceiling datums, builds outward-normal walls & corners, detects hosted openings/trim, linear MEP runs & penetrations, and interior objects as tentative drafts for review.")
                .font(.caption)
                .foregroundStyle(.secondary)

            Picker("Tolerance", selection: $autoClassifyConfig.tolerance) {
                ForEach(AutoClassifyTolerancePreset.allCases) { preset in
                    Text(preset.rawValue).tag(preset)
                }
            }
            .pickerStyle(.segmented)

            HStack(spacing: 6) {
                planeLayerToggle("Arch", color: .blue, isOn: $autoClassifyConfig.includeArchShell)
                planeLayerToggle("Open/Trim", color: .orange, isOn: $autoClassifyConfig.includeOpeningsAndTrim)
                planeLayerToggle("MEP", color: .red, isOn: $autoClassifyConfig.includeMEPAndPenetrations)
                planeLayerToggle("Objects", color: .teal, isOn: $autoClassifyConfig.includeSurfacesAndObjects)
            }

            Button {
                runAutoClassify()
            } label: {
                HStack(spacing: 8) {
                    if isRunningAutoClassify {
                        ProgressView().controlSize(.small)
                        Text("Solving Spatial Constraints…")
                    } else {
                        Label("Run Auto-Classify", systemImage: "wand.and.stars")
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .disabled(isRunningAutoClassify || viewModel.activePoints.count < 120)

            if let proposal = autoClassifyProposal {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(String(format: "Azimuth %.0f° • Coverage %.0f%% • %.2fs", proposal.dominantAzimuthDegrees, proposal.classifiedPointCoverageRatio * 100, proposal.elapsedSeconds))
                            .font(.caption2.bold().monospacedDigit())
                        Spacer()
                    }
                    HStack(spacing: 12) {
                        if let f = proposal.finishedFloorY {
                            Text("FFE \(AECUnitFormatter.length(f, system: viewModel.unitSystem))")
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                        if let c = proposal.primaryCeilingY {
                            Text("Ceiling \(AECUnitFormatter.length(c, system: viewModel.unitSystem))")
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(8)
                .background(Color(.tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 8))

                let selectedCount = stagedCandidates.count(where: \.isSelected)
                HStack(spacing: 6) {
                    Button("All") {
                        for i in stagedCandidates.indices {
                            stagedCandidates[i].isSelected = true
                        }
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                    Button("≥75%") {
                        for i in stagedCandidates.indices {
                            stagedCandidates[i].isSelected = stagedCandidates[i].confidencePercent >= 75
                        }
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                    Button("None") {
                        for i in stagedCandidates.indices {
                            stagedCandidates[i].isSelected = false
                        }
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                    Spacer()
                    Text("\(selectedCount)/\(stagedCandidates.count) selected")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                }

                ForEach(stagedCandidates) { cand in
                    autoClassifyCandidateRow(cand)
                }

                Button {
                    viewModel.commitAutoClassifyCandidates(stagedCandidates)
                    previewingCandidateID = nil
                    autoClassifyProposal = nil
                    stagedCandidates = []
                    colorMode = .classification
                    relateInteractionMode = .selectEdit
                } label: {
                    Label("Commit Selected (\(selectedCount))", systemImage: "checkmark.circle.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(.green)
                .disabled(selectedCount == 0)
            }
        }
    }

    func autoClassifyCandidateRow(_ cand: AutoClassifyCandidate) -> some View {
        let isPreviewing = previewingCandidateID == cand.id
        return HStack(spacing: 8) {
            Button {
                if let idx = stagedCandidates.firstIndex(where: { $0.id == cand.id }) {
                    stagedCandidates[idx].isSelected.toggle()
                }
            } label: {
                Image(systemName: cand.isSelected ? "checkmark.square.fill" : "square")
                    .foregroundStyle(cand.isSelected ? Color.accentColor : .secondary)
            }
            .buttonStyle(.plain)

            Button {
                previewingCandidateID = isPreviewing ? nil : cand.id
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 5) {
                        Image(systemName: cand.semanticClass.systemImage)
                            .font(.caption2)
                            .foregroundStyle(cand.semanticClass.swiftUIColor)
                        Text(cand.displayName)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                        Spacer()
                        Text("\(cand.confidencePercent)%")
                            .font(.caption2.bold().monospacedDigit())
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(
                                (cand.confidencePercent >= 75 ? Color.green : (cand.confidencePercent >= 55 ? Color.orange : Color.red)).opacity(0.22),
                                in: Capsule()
                            )
                    }
                    HStack(spacing: 4) {
                        ForEach(cand.constraintBadges.prefix(3), id: \.self) { badge in
                            Text(badge)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .buttonStyle(.plain)

            Button(role: .destructive) {
                stagedCandidates.removeAll { $0.id == cand.id }
                if previewingCandidateID == cand.id {
                    previewingCandidateID = nil
                }
            } label: {
                Image(systemName: "trash")
                    .font(.caption)
            }
            .buttonStyle(.plain)
            .foregroundStyle(.red.opacity(0.8))
        }
        .padding(8)
        .background(
            isPreviewing ? Color.cyan.opacity(0.16) : Color(.tertiarySystemBackground),
            in: RoundedRectangle(cornerRadius: 8)
        )
    }

    func runAutoClassify() {
        let pts = viewModel.activePoints
        let jobsite = scan.jobsite
        let cfg = autoClassifyConfig
        let priors = AutoClassifyPriors(
            topology: viewModel.activeTopology,
            mesh: viewModel.activeMesh,
            roomPlanPriors: viewModel.activeRoomPlanPriors
        )
        isRunningAutoClassify = true
        previewingCandidateID = nil
        Task.detached(priority: .userInitiated) {
            let proposal = SpatialAutoClassifier.classify(
                points: pts,
                jobsite: jobsite,
                config: cfg,
                priors: priors
            )
            await MainActor.run {
                autoClassifyProposal = proposal
                stagedCandidates = proposal.candidates
                if viewModel.activeTopology == nil, let built = proposal.topologyGraph {
                    viewModel.activeTopology = built
                }
                isRunningAutoClassify = false
                let covPct = Int((proposal.classifiedPointCoverageRatio * 100.0).rounded())
                activeActivityReport = ActivityReport(
                    title: "Auto-Classify Complete",
                    subtitle: "6-stage deterministic solver (Topology + Neural Priors)",
                    icon: "wand.and.stars",
                    outcome: proposal.candidates.isEmpty ? .noChange : .completed,
                    metrics: [
                        ActivityReportMetric(label: "Candidates", value: "\(proposal.candidates.count)"),
                        ActivityReportMetric(label: "Point Coverage", value: "\(covPct)%"),
                        ActivityReportMetric(label: "Elapsed", value: String(format: "%.2f s", proposal.elapsedSeconds)),
                        ActivityReportMetric(label: "Nomenclature", value: "IFC4 Standard"),
                    ],
                    details: [
                        "Staged \(proposal.candidates.count) candidate buildingSMART IFC4 elements covering \(covPct)% of the scan.",
                        "Review candidates below, delete any false positives, and tap Accept to commit them to your BIM model.",
                    ],
                    nextStep: "Accept candidates, then run Phase E IFC Snaps & Relationships in Select / Edit."
                )
            }
        }
    }

    func planarModelInspector(_ plane: PlanarSelectionModel) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            // Summary metrics card
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("\(AECUnitFormatter.length(plane.widthMeters, system: viewModel.unitSystem)) × \(AECUnitFormatter.length(plane.heightMeters, system: viewModel.unitSystem)) (\(AECUnitFormatter.area(plane.areaSquareMeters, system: viewModel.unitSystem)))")
                        .font(.subheadline.bold().monospacedDigit())
                    Spacer()
                    Text("\(plane.activeIndices.count.formatted()) pts")
                        .font(.caption.bold().monospacedDigit())
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(.cyan.opacity(0.22), in: Capsule())
                }

                Text(
                    String(
                        format: "Core: %d • Fringe: %d • Outer: %d • Invert: %d",
                        plane.coreIndices.count,
                        plane.fringeIndices.count,
                        plane.outerFootprintIndices.count,
                        plane.invertedIndices.count
                    )
                )
                .font(.caption2.monospacedDigit())
                .foregroundStyle(.secondary)

                if plane.mode == .sevenPoint {
                    HStack(spacing: 6) {
                        Image(systemName: plane.confidenceRating.isWarning ? "exclamationmark.triangle.fill" : "checkmark.seal.fill")
                            .foregroundStyle(plane.confidenceRating.isWarning ? .orange : .green)
                        Text(plane.confidenceRating.badgeText)
                            .font(.caption2)
                    }
                }

                if let topoSummary = plane.topologyEdgeSummary {
                    HStack(spacing: 5) {
                        Image(systemName: "cube.transparent.fill")
                            .font(.caption2)
                            .foregroundStyle(.purple)
                        Text("Holistic: \(topoSummary)")
                            .font(.caption2.bold())
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color.purple.opacity(0.14), in: Capsule())
                }
            }
            .padding(10)
            .background(Color(.tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 10))

            // Selection Polarity: Inner | Outer | Invert
            VStack(alignment: .leading, spacing: 6) {
                Text("Selection Polarity")
                    .font(.caption2.bold())
                    .foregroundStyle(.secondary)
                Picker("Polarity", selection: Binding(
                    get: { plane.polarity },
                    set: { newPolarity in
                        updatePlanar { $0.polarity = newPolarity }
                    }
                )) {
                    ForEach(SelectionPolarity.allCases) { p in
                        Text(p.rawValue).tag(p)
                    }
                }
                .pickerStyle(.segmented)

                if plane.polarity == .invert {
                    Picker("Invert Scope", selection: Binding(
                        get: { plane.invertScope },
                        set: { newScope in
                            updatePlanar {
                                $0.invertScope = newScope
                                if newScope == .withinParentBounds {
                                    $0.parentScopeBounds = resolvedParentBounds()
                                }
                            }
                        }
                    )) {
                        ForEach(InvertScope.allCases) { scope in
                            Text(scope.rawValue).tag(scope)
                        }
                    }
                    .pickerStyle(.segmented)

                    if plane.invertScope == .withinParentBounds, !viewModel.activeGroups.isEmpty {
                        Picker("Parent Group", selection: $selectedParentScopeGroupID) {
                            Text("Active Crop / Scan Bounds").tag(UUID?.none)
                            ForEach(viewModel.activeGroups) { g in
                                Text(g.name).tag(UUID?.some(g.id))
                            }
                        }
                        .pickerStyle(.menu)
                        .font(.caption)
                        .onChange(of: selectedParentScopeGroupID) { _, _ in
                            updatePlanar { $0.parentScopeBounds = resolvedParentBounds() }
                        }
                    }
                }
            }

            if plane.mode == .sevenPoint, plane.polarity == .inner {
                Picker("7-Pt Zone", selection: Binding(
                    get: { plane.zoneMode },
                    set: { newZone in
                        updatePlanar { $0.zoneMode = newZone }
                    }
                )) {
                    ForEach(SevenPointZoneMode.allCases) { zone in
                        Text(zone.rawValue).tag(zone)
                    }
                }
                .pickerStyle(.segmented)
            }

            // Visual layer toggles + Flip Normal
            HStack(spacing: 6) {
                planeLayerToggle("CP", color: .cyan, isOn: $planeVisibility.showCP)
                planeLayerToggle("AP1/2", color: .orange, isOn: $planeVisibility.showPrimaryAP)
                if plane.mode == .sevenPoint {
                    planeLayerToggle("AP3/4", color: .pink, isOn: $planeVisibility.showSecondaryAP)
                }
                planeLayerToggle("Normal", color: .green, isOn: $planeVisibility.showNormal)
                planeLayerToggle("Solid", color: .mint, isOn: $planeVisibility.showExtrusionPreview)
                Spacer()
                Button {
                    var updated = plane
                    updated.flipNormal()
                    SpatialRelationshipEngine.evaluateMembership(for: &updated, in: viewModel.activePoints)
                    planarSelection = updated
                } label: {
                    Label("Flip", systemImage: "arrow.left.arrow.right")
                }
                .buttonStyle(.bordered)
                .controlSize(.mini)
            }

            // Manual Depth Override
            DisclosureGroup("Depth & Outer Limits (T / B / L / R)") {
                VStack(alignment: .leading, spacing: 8) {
                    axisSlider(
                        label: "AP1 (-Depth)",
                        value: Binding(
                            get: { planarSelection?.ap1Offset ?? 0 },
                            set: { val in updatePlanar { $0.ap1Offset = min(0, val) } }
                        ),
                        range: -0.60 ... 0.0
                    )
                    axisSlider(
                        label: "AP2 (+Depth)",
                        value: Binding(
                            get: { planarSelection?.ap2Offset ?? 0 },
                            set: { val in updatePlanar { $0.ap2Offset = max(0, val) } }
                        ),
                        range: 0.0 ... 0.60
                    )

                    if plane.mode == .threePoint, plane.coreThicknessMeters < 0.005 {
                        Button("Quick Sweep ±4 cm Slab") {
                            updatePlanar(recomputeBounds: true) {
                                $0.ap1Offset = -0.04
                                $0.ap2Offset = 0.04
                            }
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }

                    Divider()

                    Toggle("Seeded Connected Bounds", isOn: $useSeededBounds)
                        .font(.caption)
                        .onChange(of: useSeededBounds) { _, newVal in
                            updatePlanar(recomputeBounds: true) {
                                $0.useSeededConnectedBounds = newVal
                            }
                        }

                    axisSlider(
                        label: "Left (minU)",
                        value: Binding(
                            get: { planarSelection?.minU ?? -1 },
                            set: { val in updatePlanar { $0.minU = min(val, $0.maxU - 0.1) } }
                        ),
                        range: -6.0 ... 6.0
                    )
                    axisSlider(
                        label: "Right (maxU)",
                        value: Binding(
                            get: { planarSelection?.maxU ?? 1 },
                            set: { val in updatePlanar { $0.maxU = max(val, $0.minU + 0.1) } }
                        ),
                        range: -6.0 ... 6.0
                    )
                    axisSlider(
                        label: "Bottom (minV)",
                        value: Binding(
                            get: { planarSelection?.minV ?? -1 },
                            set: { val in updatePlanar { $0.minV = min(val, $0.maxV - 0.1) } }
                        ),
                        range: -4.0 ... 4.0
                    )
                    axisSlider(
                        label: "Top (maxV)",
                        value: Binding(
                            get: { planarSelection?.maxV ?? 1 },
                            set: { val in updatePlanar { $0.maxV = max(val, $0.minV + 0.1) } }
                        ),
                        range: -4.0 ... 4.0
                    )
                }
                .padding(.top, 6)
            }
            .font(.caption.bold())

            // Semantic Classification & Actions (unified IFC4 taxonomy)
            HStack(spacing: 8) {
                Picker("Class", selection: $selectedSemanticClass) {
                    ForEach(SemanticClass.allCases) { cls in
                        Label(cls.ifcDisplayTitle, systemImage: cls.systemImage).tag(cls)
                    }
                }
                .pickerStyle(.menu)

                TextField(viewModel.nextDefaultGroupName(for: selectedSemanticClass), text: $groupNameInput)
                    .textFieldStyle(.roundedBorder)
                    .font(.caption)
            }

            if selectedSemanticClass == .wall {
                HStack(spacing: 8) {
                    Image(systemName: "square.stack.3d.up")
                        .font(.caption)
                        .foregroundStyle(.mint)
                    Text("Extrude Along +Normal:")
                        .font(.caption2.bold())
                        .foregroundStyle(.secondary)
                    Spacer()
                    Picker("Wall Assembly", selection: $selectedWallPreset) {
                        ForEach(RevitWallAssemblyPreset.allCases) { preset in
                            Text(preset.rawValue).tag(preset)
                        }
                    }
                    .pickerStyle(.menu)
                    .font(.caption)
                }
            }

            HStack(spacing: 8) {
                Button {
                    let flatnessRMS = SpatialRelationshipEngine.computeFlatnessRMS(
                        indices: plane.activeIndices,
                        plane: plane,
                        in: viewModel.activePoints
                    )
                    let prevTopID = viewModel.activeGroups.first?.id
                    viewModel.classifySelection(
                        indices: plane.activeIndices,
                        as: selectedSemanticClass,
                        groupName: groupNameInput,
                        planeSummary: plane.summary,
                        flatnessRMSMeters: flatnessRMS
                    )
                    if selectedSemanticClass == .wall,
                       let newID = viewModel.activeGroups.first?.id,
                       newID != prevTopID {
                        viewModel.applyWallPreset(selectedWallPreset, to: newID)
                    }
                    groupNameInput = ""
                    colorMode = .classification
                } label: {
                    Label("Classify & Group", systemImage: "tag.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .disabled(plane.activeIndices.isEmpty)

                Button(role: .destructive) {
                    viewModel.deleteSelectedPoints(indices: plane.activeIndices)
                    planarSelection = nil
                    planarSeedPicks = []
                } label: {
                    Label("Remove", systemImage: "trash")
                }
                .buttonStyle(.bordered)
                .disabled(plane.activeIndices.isEmpty)
            }

            if abs(plane.normal.y) < 0.55 {
                Button {
                    let wallLabel = groupNameInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        ? "Wall \(viewModel.activeGroups.count + 1)"
                        : groupNameInput
                    viewModel.detectAndSaveOpenings(on: plane, wallName: wallLabel)
                } label: {
                    Label("Detect Doors & Windows on Wall", systemImage: "door.left.hand.open")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
    }

    func planeLayerToggle(_ title: String, color: Color, isOn: Binding<Bool>) -> some View {
        Button {
            isOn.wrappedValue.toggle()
        } label: {
            Text(title)
                .font(.caption2.bold())
                .padding(.horizontal, 7)
                .padding(.vertical, 4)
                .background(isOn.wrappedValue ? color.opacity(0.26) : Color(.tertiarySystemBackground), in: Capsule())
                .foregroundStyle(isOn.wrappedValue ? color : .secondary)
        }
        .buttonStyle(.plain)
    }

    var mepRunControls: some View {
        VStack(alignment: .leading, spacing: 8) {
            if relatePrimitiveMode == .cylinder {
                Picker("Run Class", selection: $mepCylinderClass) {
                    Text("Conduit").tag(SemanticClass.conduit)
                    Text("Pipe").tag(SemanticClass.pipe)
                }
                .pickerStyle(.segmented)
            }

            Text("Tap 3–5 points along the \(relatePrimitiveMode.rawValue.lowercased()) run, then tap Fit. On the Mechanical Room demo, use Demo MEP to extract the 3-conduit bank, 4\" pipe, duct & wall penetrations.")
                .font(.caption)
                .foregroundStyle(.secondary)

            TextField("Run label (optional)", text: $mepNameInput)
                .textFieldStyle(.roundedBorder)
                .font(.caption)

            HStack(spacing: 8) {
                Button("Fit (\(planarSeedPicks.count) pts)") {
                    fitActiveMEPRun()
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .disabled(planarSeedPicks.count < 3)

                if !planarSeedPicks.isEmpty {
                    Button("Clear", role: .destructive) {
                        planarSeedPicks = []
                        planarError = nil
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }

                Spacer()

                if scan.name.contains("Mechanical") || scan.jobsite.trade == .mechanical {
                    Button("Demo MEP") {
                        viewModel.runDemoMEPExtraction()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }
        }
    }

    @ViewBuilder
    var mepSummarySections: some View {
        if !viewModel.activeMEPRuns.isEmpty {
            Divider()
            Text("MEP Runs (\(viewModel.activeMEPRuns.count))")
                .font(.caption.bold())
                .foregroundStyle(.secondary)
            ForEach(viewModel.activeMEPRuns) { run in
                HStack(spacing: 8) {
                    Image(systemName: run.semanticClass.systemImage)
                        .foregroundStyle(run.semanticClass.swiftUIColor)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(run.name)
                            .font(.caption.weight(.semibold))
                        Text(run.fieldCallout(unitSystem: viewModel.unitSystem))
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button(role: .destructive) {
                        viewModel.deleteMEPRun(id: run.id)
                    } label: {
                        Image(systemName: "trash")
                    }
                    .buttonStyle(.borderless)
                }
                .padding(8)
                .background(Color(.tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 8))
            }
        }

        if !viewModel.activeBanks.isEmpty {
            Divider()
            Text("Parallel Banks (\(viewModel.activeBanks.count))")
                .font(.caption.bold())
                .foregroundStyle(.secondary)
            ForEach(viewModel.activeBanks) { bank in
                VStack(alignment: .leading, spacing: 2) {
                    Text(bank.name)
                        .font(.caption.weight(.semibold))
                    Text(bank.fieldCallout(unitSystem: viewModel.unitSystem))
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(8)
                .background(Color(.tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 8))
            }
        }

        if !viewModel.activePenetrations.isEmpty {
            Divider()
            Text("Wall / Slab Penetrations (\(viewModel.activePenetrations.count))")
                .font(.caption.bold())
                .foregroundStyle(.secondary)
            ForEach(viewModel.activePenetrations) { pen in
                HStack(spacing: 8) {
                    Image(systemName: SemanticClass.penetration.systemImage)
                        .foregroundStyle(SemanticClass.penetration.swiftUIColor)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(pen.mepRunName) → \(pen.hostPlaneName)")
                            .font(.caption.weight(.semibold))
                        Text(pen.fieldCallout(unitSystem: viewModel.unitSystem))
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }
                .padding(8)
                .background(Color(.tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 8))
            }
        }
    }

    // MARK: - Phase E: IFC Constraint Regularization & Relationship Review Card

    var ifcConstraintReviewCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("IFC Snaps & Relationships", systemImage: "square.and.line.vertical.and.square.filled")
                    .font(.caption.bold())
                    .foregroundStyle(.tint)
                Spacer()
                if let rep = viewModel.activeRegularizationReport {
                    Text("\(rep.relationships.count) links")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }

            Button {
                let rep = viewModel.analyzeIFCConstraints()
                acceptedConstraintIDs = Set(rep.proposals.filter(\.defaultAccepted).map(\.id))
                let tight = rep.relationships.count { $0.cornerQualification == .observedTight }
                let ant = rep.relationships.count { $0.cornerQualification == .anticipatedOccluded }
                let soft = rep.relationships.count { $0.cornerQualification == .softOrDrifted }
                activeActivityReport = ActivityReport(
                    title: "IFC Snaps & Relationships",
                    subtitle: "Deterministic Manhattan frame + raw-cloud RMS cross-check",
                    icon: "square.and.line.vertical.and.square.filled",
                    outcome: rep.varianceCount > 0 ? .attention : .completed,
                    metrics: [
                        ActivityReportMetric(label: "Verified Snaps", value: "\(rep.verifiedCount)"),
                        ActivityReportMetric(label: "Variances Kept", value: "\(rep.varianceCount)"),
                        ActivityReportMetric(label: "Building Frame", value: String(format: "%.1f°", rep.dominantAzimuthDegrees)),
                        ActivityReportMetric(label: "IFC Links", value: "\(rep.relationships.count)"),
                    ],
                    details: [
                        "Found \(rep.verifiedCount) verified plumb/level/parallel/coplanar snaps (ΔRMS ≤ 12 mm) and \(rep.varianceCount) real as-built variances (unchecked by default).",
                        "Qualified \(rep.relationships.count) wall corners & floor/ceiling/beam seams: \(tight) Observed Tight, \(ant) Anticipated (Occluded), \(soft) Soft/Drifted.",
                    ],
                    nextStep: "Review the checked snaps below and tap Apply Accepted Snaps to record provenance in Pset_ScanToBIMAccuracy."
                )
            } label: {
                Label("Analyze Plumb / Parallel Snaps & Links", systemImage: "wand.and.stars")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .controlSize(.small)

            if let rep = viewModel.activeRegularizationReport {
                if rep.proposals.isEmpty {
                    Text("All authored elements already align with the building frame (\(String(format: "%.1f°", rep.dominantAzimuthDegrees))).")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(rep.proposals) { prop in
                        let isChecked = acceptedConstraintIDs.contains(prop.id)
                        Button {
                            if isChecked {
                                acceptedConstraintIDs.remove(prop.id)
                            } else {
                                acceptedConstraintIDs.insert(prop.id)
                            }
                        } label: {
                            HStack(alignment: .top, spacing: 6) {
                                Image(systemName: isChecked ? "checkmark.square.fill" : "square")
                                    .foregroundStyle(isChecked ? Color.accentColor : .secondary)
                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 4) {
                                        Text(prop.groupName)
                                            .font(.caption2.bold())
                                            .lineLimit(1)
                                        Spacer()
                                        Text(prop.status == .verifiedRegularized ? "Verified" : "Variance")
                                            .font(.system(size: 9, weight: .bold))
                                            .padding(.horizontal, 5)
                                            .padding(.vertical, 1)
                                            .background(
                                                (prop.status == .verifiedRegularized ? Color.green : Color.orange).opacity(0.2),
                                                in: Capsule()
                                            )
                                            .foregroundStyle(prop.status == .verifiedRegularized ? .green : .orange)
                                    }
                                    Text(prop.summary)
                                        .font(.caption2.monospacedDigit())
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                    }

                    Button {
                        let appliedCount = acceptedConstraintIDs.count
                        viewModel.applyIFCConstraintProposals(acceptedIDs: acceptedConstraintIDs)
                        acceptedConstraintIDs = []
                        activeActivityReport = ActivityReport(
                            title: "IFC Constraints Applied",
                            subtitle: "Regularized planes & recorded As-Is vs. Regularized provenance",
                            icon: "checkmark.seal.fill",
                            outcome: .completed,
                            metrics: [
                                ActivityReportMetric(label: "Snaps Applied", value: "\(appliedCount)"),
                                ActivityReportMetric(label: "Provenance Pset", value: "Pset_ScanToBIMAccuracy"),
                            ],
                            details: [
                                "Applied \(appliedCount) approved geometric snap(s) to your authored IFC elements.",
                                "Stored MeasuredSkewDeg, AsIsRMS_mm, RegularizedRMS_mm, and ConstraintStatus on every modified element.",
                                "Updated structural edges, corners, and persisted groups.json.",
                            ],
                            nextStep: "Open Tab 4 (Verify) to preview exportable IFC solids, or Tab 5 (Deliver) to export IFC4 / STEP AP242."
                        )
                    } label: {
                        Label("Apply Accepted Snaps (\(acceptedConstraintIDs.count))", systemImage: "checkmark.seal.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    .disabled(acceptedConstraintIDs.isEmpty)
                }

                let qualifiedLinks = rep.relationships.filter { $0.cornerQualification != nil }
                if !qualifiedLinks.isEmpty {
                    Divider()
                    Text("RMS-Qualified Corners & Seams (\(qualifiedLinks.count))")
                        .font(.caption2.bold())
                        .foregroundStyle(.secondary)
                    ForEach(qualifiedLinks.prefix(8)) { rel in
                        HStack(spacing: 6) {
                            Text("\(rel.sourceName) ∩ \(rel.targetName)")
                                .font(.caption2)
                                .lineLimit(1)
                            Spacer()
                            if let sig = rel.cornerUncertaintyMeters {
                                Text(String(format: "σ %.0fmm", sig * 1000.0))
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                            if let q = rel.cornerQualification {
                                let col: Color = switch q {
                                case .observedTight: .green
                                case .anticipatedOccluded: .cyan
                                case .softOrDrifted: .orange
                                }
                                Text(q.rawValue)
                                    .font(.system(size: 9, weight: .bold))
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1)
                                    .background(col.opacity(0.2), in: Capsule())
                                    .foregroundStyle(col)
                            }
                        }
                    }
                }
            }
        }
        .padding(10)
        .background(Color(.tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 10))
    }
}
