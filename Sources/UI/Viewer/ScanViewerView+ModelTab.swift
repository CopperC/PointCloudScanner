import simd
import SwiftUI

enum PlanarSelectionFitHelper {
    @MainActor
    static func fitPlanarSelection(
        from seeds: [SIMD3<Float>],
        fallbackBounds: BoundingBox3D,
        cameraEye: SIMD3<Float>?,
        document: ScanDocumentSession,
        state: inout ModelTabState
    ) {
        fitPlanarSelection(
            from: seeds,
            fallbackBounds: fallbackBounds,
            cameraEye: cameraEye,
            sessions: (hygiene: document.hygiene, bim: document.bim),
            state: &state
        )
    }

    @MainActor
    static func fitPlanarSelection(
        from seeds: [SIMD3<Float>],
        fallbackBounds: BoundingBox3D,
        cameraEye: SIMD3<Float>?,
        sessions: (hygiene: HygieneConditioningSession, bim: BIMAuthoringSession),
        state: inout ModelTabState
    ) {
        let hygiene = sessions.hygiene
        let bim = sessions.bim
        do {
            var fitted = try SpatialRelationshipEngine.fitPlane(
                pickedPoints: seeds,
                mode: state.planarPickMode,
                in: hygiene.activePoints,
                useSeededBounds: state.useSeededBounds
            )
            SpatialRelationshipEngine.orientPlanarSelection(
                &fitted,
                in: hygiene.activePoints,
                viewerPosition: cameraEye
            )
            SpatialRelationshipEngine.applyTopologyContext(
                for: &fitted,
                topology: hygiene.activeTopology,
                in: hygiene.activePoints,
                snapBounds: state.useSeededBounds
            )
            fitted.parentScopeBounds = resolvedParentBounds(
                selectedGroupID: state.selectedParentScopeGroupID,
                fallbackBounds: fallbackBounds,
                bim: bim
            )
            state.planarSelection = fitted
            state.selectedSemanticClass = fitted.suggestedClass
            state.planarError = nil
        } catch {
            state.planarError = error.localizedDescription
            state.planarSeedPicks = []
            state.planarSelection = nil
        }
    }

    @MainActor
    static func resolvedParentBounds(
        selectedGroupID: UUID?,
        fallbackBounds: BoundingBox3D,
        bim: BIMAuthoringSession
    ) -> BoundingBox3D {
        if let groupID = selectedGroupID,
           let group = bim.activeGroups.first(where: { $0.id == groupID }),
           let bounds = group.bounds {
            return bounds
        }
        return fallbackBounds
    }

    @MainActor
    static func fitActiveMEPRun(
        scan: ScanMetadata,
        hygiene: HygieneConditioningSession,
        bim: BIMAuthoringSession,
        state: inout ModelTabState
    ) {
        let floorY = StructuralIntersectionEngine.finishedFloorElevation(
            from: bim.activeGroups,
            fallbackMinY: scan.bounds.minY
        )
        do {
            let run: MEPRunPrimitive3D = if state.primitiveMode == .cylinder {
                try MEPPrimitiveEngine.fitCylinder(
                    pickedPoints: state.planarSeedPicks,
                    in: hygiene.activePoints,
                    semanticClass: state.mepCylinderClass,
                    name: state.mepNameInput,
                    floorElevationY: floorY
                )
            } else {
                try MEPPrimitiveEngine.fitRectangularDuct(
                    pickedPoints: state.planarSeedPicks,
                    in: hygiene.activePoints,
                    name: state.mepNameInput,
                    floorElevationY: floorY
                )
            }
            bim.saveMEPRun(run)
            state.mepNameInput = ""
            state.planarSeedPicks = []
            state.planarError = nil
        } catch {
            state.planarError = error.localizedDescription
        }
    }
}

struct ModelTabInspectorView: View {
    @Bindable var bim: BIMAuthoringSession
    @Bindable var hygiene: HygieneConditioningSession
    let scan: ScanMetadata
    let activeTemplateName: String?
    let unitSystem: MeasurementUnitSystem
    let activeCropBox: BoundingBox3D?
    @Binding var state: ModelTabState
    @Binding var verifyState: VerifyTabState
    let onOpenTemplatesSheet: () -> Void
    let onOpenIFCCatalogSheet: () -> Void
    let onInspectElement: (BIMEditableElement, Bool) -> Void
    let onOpenBulkInspector: () -> Void
    let onPresentReport: (ActivityReport) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Picker("Mode", selection: $state.interactionMode) {
                ForEach(RelateInteractionMode.allCases) { mode in
                    Text(mode.rawValue).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .onChange(of: state.interactionMode) { _, newMode in
                if newMode != .createNew {
                    state.clearPlanarDraft()
                }
                if newMode != .autoClassify {
                    state.previewingCandidateID = nil
                }
            }

            switch state.interactionMode {
            case .selectEdit:
                selectEditSection
            case .autoClassify:
                AutoClassifyPanelView(
                    bim: bim,
                    hygiene: hygiene,
                    scan: scan,
                    unitSystem: unitSystem,
                    state: $state,
                    colorMode: $verifyState.colorMode,
                    onPresentReport: onPresentReport
                )
            case .createNew:
                createNewSection
            }

            mepSummarySections
            structuralTopologySummarySections
        }
    }

    @ViewBuilder
    private var selectEditSection: some View {
        Button(action: onOpenTemplatesSheet) {
            HStack(spacing: 6) {
                Image(systemName: "doc.badge.gearshape")
                    .font(.caption)
                Text(activeTemplateName.map { "IFC Template: \($0)" } ?? "Load Contracted IFC Schema Template…")
                    .font(.caption.bold())
                    .lineLimit(1)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption2)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .sonosInspectorCard(cornerRadius: 10)
        }
        .buttonStyle(.plain)

        Button(action: onOpenIFCCatalogSheet) {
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
            .sonosInspectorCard(cornerRadius: 10)
        }
        .buttonStyle(.plain)

        Text(
            state.isMultiSelectMode
                ? "Tap objects in 3D or the list below to build a batch for Revit-style bulk editing (<Varies>)."
                : "Tap any classified IFC object in 3D or below to edit its IFC class, Revit parameters, and BIM Data Readiness."
        )
        .font(.caption)
        .foregroundStyle(.secondary)

        if !state.isMultiSelectMode,
           let target = bim.selectedBIMTarget,
           let element = ViewerBIMElementHelper.resolveSelectedElement(target, in: bim) {
            SelectedBIMElementCardView(
                bim: bim,
                scan: scan,
                unitSystem: unitSystem,
                element: element,
                isReadOnly: false,
                onInspect: onInspectElement
            )
        }

        if !bim.activeGroups.isEmpty {
            IFCConstraintReviewCardView(
                bim: bim,
                acceptedConstraintIDs: $state.acceptedConstraintIDs,
                onPresentReport: onPresentReport
            )
        }

        UnifiedBIMObjectListView(
            bim: bim,
            scan: scan,
            isReadOnly: false,
            modelState: $state,
            onInspectElement: onInspectElement,
            onOpenBulkInspector: onOpenBulkInspector
        )
    }

    @ViewBuilder
    private var createNewSection: some View {
        Picker("Primitive", selection: $state.primitiveMode) {
            ForEach(RelatePrimitiveMode.allCases) { mode in
                Text(mode.rawValue).tag(mode)
            }
        }
        .pickerStyle(.segmented)
        .onChange(of: state.primitiveMode) { _, _ in
            state.clearPlanarDraft()
        }

        if state.primitiveMode == .plane {
            Text("Planar Selection Mode")
                .font(.caption.bold())
                .foregroundStyle(.secondary)

            Picker("Pick Mode", selection: $state.planarPickMode) {
                ForEach(PlanarPickMode.allCases) { mode in
                    Text(mode.shortTitle).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .onChange(of: state.planarPickMode) { _, _ in
                state.clearPlanarDraft()
            }

            Text(state.planarPickMode.description)
                .font(.caption)
                .foregroundStyle(.secondary)

            HStack(spacing: 8) {
                if !state.planarSeedPicks.isEmpty, state.planarSelection == nil {
                    Button("Undo Pick") {
                        state.planarSeedPicks.removeLast()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }

                if state.planarSelection != nil || !state.planarSeedPicks.isEmpty {
                    Button("Clear Plane", role: .destructive) {
                        state.clearPlanarDraft()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }

                Spacer()

                if state.planarSelection == nil, !hygiene.activePoints.isEmpty {
                    Button {
                        verifyState.showTopologyOverlay.toggle()
                    } label: {
                        Image(systemName: "cube.transparent")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .tint(verifyState.showTopologyOverlay ? .purple : .secondary)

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

        if let planarError = state.planarError {
            Text(planarError)
                .font(.caption)
                .foregroundStyle(.red)
        }

        if state.primitiveMode == .plane, let plane = state.planarSelection {
            PlanarSelectionInspectorView(
                bim: bim,
                hygiene: hygiene,
                scan: scan,
                unitSystem: unitSystem,
                activeCropBox: activeCropBox,
                plane: plane,
                state: $state,
                colorMode: $verifyState.colorMode
            )
        }
    }

    private var mepRunControls: some View {
        VStack(alignment: .leading, spacing: 8) {
            if state.primitiveMode == .cylinder {
                Picker("Run Class", selection: $state.mepCylinderClass) {
                    Text("Conduit").tag(SemanticClass.conduit)
                    Text("Pipe").tag(SemanticClass.pipe)
                }
                .pickerStyle(.segmented)
            }

            Text("Tap 3–5 points along the \(state.primitiveMode.rawValue.lowercased()) run, then tap Fit. On the Mechanical Room demo, use Demo MEP to extract the 3-conduit bank, 4\" pipe, duct & wall penetrations.")
                .font(.caption)
                .foregroundStyle(.secondary)

            TextField("Run label (optional)", text: $state.mepNameInput)
                .textFieldStyle(.roundedBorder)
                .font(.caption)

            HStack(spacing: 8) {
                Button("Fit (\(state.planarSeedPicks.count) pts)") {
                    PlanarSelectionFitHelper.fitActiveMEPRun(
                        scan: scan,
                        hygiene: hygiene,
                        bim: bim,
                        state: &state
                    )
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .disabled(state.planarSeedPicks.count < 3)

                if !state.planarSeedPicks.isEmpty {
                    Button("Clear", role: .destructive) {
                        state.planarSeedPicks = []
                        state.planarError = nil
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }

                Spacer()

                if scan.name.contains("Mechanical") || scan.jobsite.trade == .mechanical {
                    Button("Demo MEP") {
                        bim.runDemoMEPExtraction()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }
        }
    }

    @ViewBuilder
    private var mepSummarySections: some View {
        if !bim.activeMEPRuns.isEmpty {
            Divider()
            Text("MEP Runs (\(bim.activeMEPRuns.count))")
                .font(.caption.bold())
                .foregroundStyle(.secondary)
            ForEach(bim.activeMEPRuns) { run in
                HStack(spacing: 8) {
                    Image(systemName: run.semanticClass.systemImage)
                        .foregroundStyle(run.semanticClass.swiftUIColor)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(run.name)
                            .font(.caption.weight(.semibold))
                        Text(run.fieldCallout(unitSystem: unitSystem))
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button(role: .destructive) {
                        bim.deleteMEPRun(id: run.id)
                    } label: {
                        Image(systemName: "trash")
                    }
                    .buttonStyle(.borderless)
                }
                .padding(8)
                .sonosInspectorCard(cornerRadius: 10)
            }
        }

        if !bim.activeBanks.isEmpty {
            Divider()
            Text("Parallel Banks (\(bim.activeBanks.count))")
                .font(.caption.bold())
                .foregroundStyle(.secondary)
            ForEach(bim.activeBanks) { bank in
                VStack(alignment: .leading, spacing: 2) {
                    Text(bank.name)
                        .font(.caption.weight(.semibold))
                    Text(bank.fieldCallout(unitSystem: unitSystem))
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(8)
                .sonosInspectorCard(cornerRadius: 10)
            }
        }

        if !bim.activePenetrations.isEmpty {
            Divider()
            Text("Wall / Slab Penetrations (\(bim.activePenetrations.count))")
                .font(.caption.bold())
                .foregroundStyle(.secondary)
            ForEach(bim.activePenetrations) { pen in
                HStack(spacing: 8) {
                    Image(systemName: SemanticClass.penetration.systemImage)
                        .foregroundStyle(SemanticClass.penetration.swiftUIColor)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(pen.mepRunName) → \(pen.hostPlaneName)")
                            .font(.caption.weight(.semibold))
                        Text(pen.fieldCallout(unitSystem: unitSystem))
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }
                .padding(8)
                .sonosInspectorCard(cornerRadius: 10)
            }
        }
    }

    @ViewBuilder
    private var structuralTopologySummarySections: some View {
        if !bim.activeEdges.isEmpty || !bim.activeCorners.isEmpty {
            Divider()
            Text("Structural Edges (\(bim.activeEdges.count)) & Corners (\(bim.activeCorners.count))")
                .font(.caption.bold())
                .foregroundStyle(.secondary)

            ForEach(bim.activeEdges) { edge in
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
                .sonosInspectorCard(cornerRadius: 10)
            }

            ForEach(bim.activeCorners) { corner in
                HStack(spacing: 6) {
                    Image(systemName: "skew")
                        .font(.caption)
                        .foregroundStyle(.yellow)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(corner.parentGroupNames.joined(separator: " ∩ "))
                            .font(.caption2.weight(.medium))
                        if let aff = corner.elevationAFFMeters {
                            Text("Corner AFF \(AECUnitFormatter.length(aff, system: unitSystem))")
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                }
                .padding(7)
                .sonosInspectorCard(cornerRadius: 10)
            }
        }

        if !bim.activeRelationships.isEmpty {
            Divider()
            Text("Inferred Spatial Relationships (\(bim.activeRelationships.count))")
                .font(.caption.bold())
                .foregroundStyle(.secondary)

            ForEach(bim.activeRelationships) { rel in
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
                .sonosInspectorCard(cornerRadius: 10)
            }
        }
    }

    private func pickDemoWallSeeds() {
        let highConf = hygiene.activePoints.filter { $0.confidence >= 2 }
        let samplePool = highConf.isEmpty ? hygiene.activePoints : highConf
        let wallZ = samplePool.map(\.z).min() ?? -1.8
        let midX = scan.bounds.center.x
        let baseSeeds: [SIMD3<Float>] = [
            SIMD3<Float>(midX - 0.9, 0.8, wallZ),
            SIMD3<Float>(midX, 1.4, wallZ),
            SIMD3<Float>(midX + 0.9, 0.9, wallZ),
            SIMD3<Float>(midX - 0.4, 1.8, wallZ - 0.02),
            SIMD3<Float>(midX + 0.4, 1.1, wallZ + 0.025),
            SIMD3<Float>(midX - 0.2, 1.6, wallZ - 0.045),
            SIMD3<Float>(midX + 0.2, 1.5, wallZ + 0.045),
        ]
        let needed = Array(baseSeeds.prefix(state.planarPickMode.rawValue))
        state.planarSeedPicks = needed
        PlanarSelectionFitHelper.fitPlanarSelection(
            from: needed,
            fallbackBounds: activeCropBox ?? scan.bounds,
            cameraEye: verifyState.latestCameraEye,
            sessions: (hygiene: hygiene, bim: bim),
            state: &state
        )
    }
}

struct AutoClassifyPanelView: View {
    @Bindable var bim: BIMAuthoringSession
    @Bindable var hygiene: HygieneConditioningSession
    let scan: ScanMetadata
    let unitSystem: MeasurementUnitSystem
    @Binding var state: ModelTabState
    @Binding var colorMode: PointColorMode
    let onPresentReport: (ActivityReport) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Deterministic 6-stage constraint solver: locks floor/ceiling datums, builds outward-normal walls & corners, detects hosted openings/trim, linear MEP runs & penetrations, and interior objects as tentative drafts for review.")
                .font(.caption)
                .foregroundStyle(.secondary)

            Picker("Tolerance", selection: $state.autoClassifyConfig.tolerance) {
                ForEach(AutoClassifyTolerancePreset.allCases) { preset in
                    Text(preset.rawValue).tag(preset)
                }
            }
            .pickerStyle(.segmented)

            HStack(spacing: 6) {
                planeLayerChip("Arch", color: .blue, isOn: $state.autoClassifyConfig.includeArchShell)
                planeLayerChip("Open/Trim", color: .orange, isOn: $state.autoClassifyConfig.includeOpeningsAndTrim)
                planeLayerChip("MEP", color: .red, isOn: $state.autoClassifyConfig.includeMEPAndPenetrations)
                planeLayerChip("Objects", color: .teal, isOn: $state.autoClassifyConfig.includeSurfacesAndObjects)
            }

            if !bim.activeGroups.isEmpty {
                VStack(alignment: .leading, spacing: 2) {
                    Toggle("Skip existing IFC elements", isOn: $state.autoClassifyConfig.skipAlreadyClassifiedPoints)
                        .font(.caption.weight(.medium))
                        .tint(.accentColor)
                    Text("Preserves RoomPlan & classified elements; analyzes only new points.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }

            Button(action: runAutoClassify) {
                HStack(spacing: 8) {
                    if state.isRunningAutoClassify {
                        ProgressView().controlSize(.small)
                        Text("Solving Spatial Constraints…")
                    } else {
                        Label("Run Auto-Classify", systemImage: "wand.and.stars")
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .disabled(state.isRunningAutoClassify || hygiene.activePoints.count < 120)

            if let proposal = state.autoClassifyProposal {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(String(format: "Azimuth %.0f° • Coverage %.0f%% • %.2fs", proposal.dominantAzimuthDegrees, proposal.classifiedPointCoverageRatio * 100, proposal.elapsedSeconds))
                            .font(.caption2.bold().monospacedDigit())
                        Spacer()
                    }
                    HStack(spacing: 12) {
                        if let f = proposal.finishedFloorY {
                            Text("FFE \(AECUnitFormatter.length(f, system: unitSystem))")
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                        if let c = proposal.primaryCeilingY {
                            Text("Ceiling \(AECUnitFormatter.length(c, system: unitSystem))")
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(8)
                .sonosInspectorCard(cornerRadius: 10)

                let selectedCount = state.stagedCandidates.count(where: \.isSelected)
                HStack(spacing: 6) {
                    Button("All") {
                        for i in state.stagedCandidates.indices { state.stagedCandidates[i].isSelected = true }
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                    Button("≥75%") {
                        for i in state.stagedCandidates.indices {
                            state.stagedCandidates[i].isSelected = state.stagedCandidates[i].confidencePercent >= 75
                        }
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                    Button("None") {
                        for i in state.stagedCandidates.indices { state.stagedCandidates[i].isSelected = false }
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                    Spacer()
                    Text("\(selectedCount)/\(state.stagedCandidates.count) selected")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                }

                ForEach(state.stagedCandidates) { cand in
                    candidateRow(cand)
                }

                Button {
                    bim.commitAutoClassifyCandidates(state.stagedCandidates)
                    state.previewingCandidateID = nil
                    state.autoClassifyProposal = nil
                    state.stagedCandidates = []
                    colorMode = .classification
                    state.interactionMode = .selectEdit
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

    private func candidateRow(_ cand: AutoClassifyCandidate) -> some View {
        let isPreviewing = state.previewingCandidateID == cand.id
        return HStack(spacing: 8) {
            Button {
                if let idx = state.stagedCandidates.firstIndex(where: { $0.id == cand.id }) {
                    state.stagedCandidates[idx].isSelected.toggle()
                }
            } label: {
                Image(systemName: cand.isSelected ? "checkmark.square.fill" : "square")
                    .foregroundStyle(cand.isSelected ? Color.accentColor : .secondary)
            }
            .buttonStyle(.plain)

            Button {
                state.previewingCandidateID = isPreviewing ? nil : cand.id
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
                state.stagedCandidates.removeAll { $0.id == cand.id }
                if state.previewingCandidateID == cand.id {
                    state.previewingCandidateID = nil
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

    private func runAutoClassify() {
        let pts = hygiene.activePoints
        let jobsite = scan.jobsite
        let cfg = state.autoClassifyConfig
        let existingGroupIDs = bim.activeGroupIndices
        let existingGroups = bim.activeGroups
        let priors = AutoClassifyPriors(
            topology: hygiene.activeTopology,
            mesh: hygiene.activeMesh,
            roomPlanPriors: hygiene.activeRoomPlanPriors,
            existingGroupIndices: existingGroupIDs,
            existingGroups: existingGroups
        )
        state.isRunningAutoClassify = true
        state.previewingCandidateID = nil
        Task.detached(priority: .userInitiated) {
            let proposal = SpatialAutoClassifier.classify(
                points: pts,
                jobsite: jobsite,
                config: cfg,
                priors: priors
            )
            await MainActor.run {
                state.autoClassifyProposal = proposal
                state.stagedCandidates = proposal.candidates
                if hygiene.activeTopology == nil, let built = proposal.topologyGraph {
                    hygiene.activeTopology = built
                }
                state.isRunningAutoClassify = false
                let covPct = Int((proposal.classifiedPointCoverageRatio * 100.0).rounded())
                onPresentReport(ActivityReport(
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
                        "Review candidates below, delete any false positives, and tap Commit Selected to commit them to your BIM model.",
                    ],
                    nextStep: "Commit candidates, then run Phase E IFC Snaps & Relationships in Select / Edit."
                ))
            }
        }
    }
}

struct PlanarSelectionInspectorView: View {
    @Bindable var bim: BIMAuthoringSession
    @Bindable var hygiene: HygieneConditioningSession
    let scan: ScanMetadata
    let unitSystem: MeasurementUnitSystem
    let activeCropBox: BoundingBox3D?
    let plane: PlanarSelectionModel
    @Binding var state: ModelTabState
    @Binding var colorMode: PointColorMode
    @State private var isShowingCustomWallSheet = false
    private let archetypeStore = CustomBIMArchetypeStore.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("\(AECUnitFormatter.length(plane.widthMeters, system: unitSystem)) × \(AECUnitFormatter.length(plane.heightMeters, system: unitSystem)) (\(AECUnitFormatter.area(plane.areaSquareMeters, system: unitSystem)))")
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
            .sonosInspectorCard(cornerRadius: 12)

            VStack(alignment: .leading, spacing: 6) {
                Text("Selection Polarity")
                    .font(.caption2.bold())
                    .foregroundStyle(.secondary)
                Picker("Polarity", selection: Binding(
                    get: { plane.polarity },
                    set: { newPolarity in updatePlanar { $0.polarity = newPolarity } }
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

                    if plane.invertScope == .withinParentBounds, !bim.activeGroups.isEmpty {
                        Picker("Parent Group", selection: $state.selectedParentScopeGroupID) {
                            Text("Active Crop / Scan Bounds").tag(UUID?.none)
                            ForEach(bim.activeGroups) { g in
                                Text(g.name).tag(UUID?.some(g.id))
                            }
                        }
                        .pickerStyle(.menu)
                        .font(.caption)
                        .onChange(of: state.selectedParentScopeGroupID) { _, _ in
                            updatePlanar { $0.parentScopeBounds = resolvedParentBounds() }
                        }
                    }
                }
            }

            if plane.mode == .sevenPoint, plane.polarity == .inner {
                Picker("7-Pt Zone", selection: Binding(
                    get: { plane.zoneMode },
                    set: { newZone in updatePlanar { $0.zoneMode = newZone } }
                )) {
                    ForEach(SevenPointZoneMode.allCases) { zone in
                        Text(zone.rawValue).tag(zone)
                    }
                }
                .pickerStyle(.segmented)
            }

            HStack(spacing: 6) {
                planeLayerChip("CP", color: .cyan, isOn: $state.planeVisibility.showCP)
                planeLayerChip("AP1/2", color: .orange, isOn: $state.planeVisibility.showPrimaryAP)
                if plane.mode == .sevenPoint {
                    planeLayerChip("AP3/4", color: .pink, isOn: $state.planeVisibility.showSecondaryAP)
                }
                planeLayerChip("Normal", color: .green, isOn: $state.planeVisibility.showNormal)
                planeLayerChip("Solid", color: .mint, isOn: $state.planeVisibility.showExtrusionPreview)
                Spacer()
                Button {
                    var updated = plane
                    updated.flipNormal()
                    SpatialRelationshipEngine.evaluateMembership(for: &updated, in: hygiene.activePoints)
                    state.planarSelection = updated
                } label: {
                    Label("Flip", systemImage: "arrow.left.arrow.right")
                }
                .buttonStyle(.bordered)
                .controlSize(.mini)
            }

            DisclosureGroup("Depth & Outer Limits (T / B / L / R)") {
                VStack(alignment: .leading, spacing: 8) {
                    ViewerAxisSlider(
                        label: "AP1 (-Depth)",
                        value: Binding(
                            get: { state.planarSelection?.ap1Offset ?? 0 },
                            set: { val in updatePlanar { $0.ap1Offset = min(0, val) } }
                        ),
                        range: -0.60 ... 0.0
                    )
                    ViewerAxisSlider(
                        label: "AP2 (+Depth)",
                        value: Binding(
                            get: { state.planarSelection?.ap2Offset ?? 0 },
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

                    Toggle("Seeded Connected Bounds", isOn: $state.useSeededBounds)
                        .font(.caption)
                        .onChange(of: state.useSeededBounds) { _, newVal in
                            updatePlanar(recomputeBounds: true) { $0.useSeededConnectedBounds = newVal }
                        }

                    ViewerAxisSlider(
                        label: "Left (minU)",
                        value: Binding(
                            get: { state.planarSelection?.minU ?? -1 },
                            set: { val in updatePlanar { $0.minU = min(val, $0.maxU - 0.1) } }
                        ),
                        range: -6.0 ... 6.0
                    )
                    ViewerAxisSlider(
                        label: "Right (maxU)",
                        value: Binding(
                            get: { state.planarSelection?.maxU ?? 1 },
                            set: { val in updatePlanar { $0.maxU = max(val, $0.minU + 0.1) } }
                        ),
                        range: -6.0 ... 6.0
                    )
                    ViewerAxisSlider(
                        label: "Bottom (minV)",
                        value: Binding(
                            get: { state.planarSelection?.minV ?? -1 },
                            set: { val in updatePlanar { $0.minV = min(val, $0.maxV - 0.1) } }
                        ),
                        range: -4.0 ... 4.0
                    )
                    ViewerAxisSlider(
                        label: "Top (maxV)",
                        value: Binding(
                            get: { state.planarSelection?.maxV ?? 1 },
                            set: { val in updatePlanar { $0.maxV = max(val, $0.minV + 0.1) } }
                        ),
                        range: -4.0 ... 4.0
                    )
                }
                .padding(.top, 6)
            }
            .font(.caption.bold())

            HStack(spacing: 8) {
                Menu {
                    ForEach(SemanticClass.allCases) { cls in
                        Button {
                            state.selectedSemanticClass = cls
                        } label: {
                            Text(cls.title)
                            if cls != .unclassified {
                                Text(cls.ifcEntity)
                            }
                            Image(systemName: state.selectedSemanticClass == cls ? "checkmark" : cls.systemImage)
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: state.selectedSemanticClass.systemImage)
                            .font(.caption)
                        Text(state.selectedSemanticClass.title)
                            .lineLimit(1)
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.caption2)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .sonosInspectorCard(cornerRadius: 10)
                }
                .foregroundStyle(.tint)

                TextField(bim.nextDefaultGroupName(for: state.selectedSemanticClass), text: $state.groupNameInput)
                    .textFieldStyle(.roundedBorder)
                    .font(.caption)
            }

            if state.selectedSemanticClass == .wall {
                HStack(spacing: 8) {
                    Image(systemName: "square.stack.3d.up")
                        .font(.caption)
                        .foregroundStyle(.mint)
                    Text("Extrude Along +Normal:")
                        .font(.caption2.bold())
                        .foregroundStyle(.secondary)
                    Spacer()
                    Menu {
                        Section("Standard Wall Assemblies (\(RevitWallAssemblyPreset.allCases.count))") {
                            ForEach(RevitWallAssemblyPreset.allCases) { preset in
                                Button(preset.rawValue) {
                                    state.selectedCustomWallArchetype = nil
                                    state.selectedWallPreset = preset
                                }
                            }
                        }
                        let customWalls = archetypeStore.archetypes(for: .wall)
                        if !customWalls.isEmpty {
                            Section("My Custom Assemblies") {
                                ForEach(customWalls) { custom in
                                    Button(custom.name) {
                                        state.selectedCustomWallArchetype = custom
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
                        HStack(spacing: 4) {
                            Text(state.selectedCustomWallArchetype?.name ?? state.selectedWallPreset.rawValue)
                                .lineLimit(1)
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.caption2)
                        }
                        .font(.caption)
                    }
                }
                .sheet(isPresented: $isShowingCustomWallSheet) {
                    CustomAssemblyEditorSheet(
                        semanticClass: .wall,
                        schemaTarget: .ifc4,
                        unitSystem: unitSystem,
                        initialEntity: "IfcWall",
                        onSaveAndApply: { custom in
                            state.selectedCustomWallArchetype = custom
                        }
                    )
                }
            }

            HStack(spacing: 8) {
                Button {
                    let flatnessRMS = SpatialRelationshipEngine.computeFlatnessRMS(
                        indices: plane.activeIndices,
                        plane: plane,
                        in: hygiene.activePoints
                    )
                    let prevTopID = bim.activeGroups.first?.id
                    bim.classifySelection(
                        indices: plane.activeIndices,
                        as: state.selectedSemanticClass,
                        groupName: state.groupNameInput,
                        planeSummary: plane.summary,
                        flatnessRMSMeters: flatnessRMS
                    )
                    if state.selectedSemanticClass == .wall,
                       let newID = bim.activeGroups.first?.id,
                       newID != prevTopID {
                        if let custom = state.selectedCustomWallArchetype {
                            bim.applyCustomArchetype(custom, to: newID)
                        } else {
                            bim.applyWallPreset(state.selectedWallPreset, to: newID)
                        }
                    }
                    state.groupNameInput = ""
                    colorMode = .classification
                } label: {
                    Label("Classify & Group", systemImage: "tag.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .disabled(plane.activeIndices.isEmpty)

                Button(role: .destructive) {
                    hygiene.deleteSelectedPoints(indices: plane.activeIndices)
                    state.clearPlanarDraft()
                } label: {
                    Label("Remove", systemImage: "trash")
                }
                .buttonStyle(.bordered)
                .disabled(plane.activeIndices.isEmpty)
            }

            if abs(plane.normal.y) < 0.55 {
                Button {
                    let wallLabel = state.groupNameInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        ? "Wall \(bim.activeGroups.count + 1)"
                        : state.groupNameInput
                    bim.detectAndSaveOpenings(on: plane, wallName: wallLabel)
                } label: {
                    Label("Detect Doors & Windows on Wall", systemImage: "door.left.hand.open")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
    }

    private func updatePlanar(recomputeBounds: Bool = false, mutate: (inout PlanarSelectionModel) -> Void) {
        guard var current = state.planarSelection else { return }
        mutate(&current)
        if recomputeBounds {
            SpatialRelationshipEngine.computeAutomaticPlanarLimits(for: &current, in: hygiene.activePoints)
        }
        SpatialRelationshipEngine.evaluateMembership(for: &current, in: hygiene.activePoints)
        state.planarSelection = current
    }

    private func resolvedParentBounds() -> BoundingBox3D {
        PlanarSelectionFitHelper.resolvedParentBounds(
            selectedGroupID: state.selectedParentScopeGroupID,
            fallbackBounds: activeCropBox ?? scan.bounds,
            bim: bim
        )
    }
}

struct IFCConstraintReviewCardView: View {
    @Bindable var bim: BIMAuthoringSession
    @Binding var acceptedConstraintIDs: Set<UUID>
    let onPresentReport: (ActivityReport) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("IFC Snaps & Relationships", systemImage: "square.and.line.vertical.and.square.filled")
                    .font(.caption.bold())
                    .foregroundStyle(.tint)
                Spacer()
                if let rep = bim.activeRegularizationReport {
                    Text("\(rep.relationships.count) links")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }

            Button {
                let rep = bim.analyzeIFCConstraints()
                acceptedConstraintIDs = Set(rep.proposals.filter(\.defaultAccepted).map(\.id))
                let tight = rep.relationships.count { $0.cornerQualification == .observedTight }
                let ant = rep.relationships.count { $0.cornerQualification == .anticipatedOccluded }
                let soft = rep.relationships.count { $0.cornerQualification == .softOrDrifted }
                onPresentReport(ActivityReport(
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
                ))
            } label: {
                Label("Analyze Plumb / Parallel Snaps & Links", systemImage: "wand.and.stars")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .controlSize(.small)

            if let rep = bim.activeRegularizationReport {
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
                        bim.applyIFCConstraintProposals(acceptedIDs: acceptedConstraintIDs)
                        acceptedConstraintIDs = []
                        onPresentReport(ActivityReport(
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
                        ))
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
        .sonosInspectorCard(cornerRadius: 12)
    }
}

@MainActor
private func planeLayerChip(_ title: String, color: Color, isOn: Binding<Bool>) -> some View {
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
