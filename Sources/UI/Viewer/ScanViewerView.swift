import simd
import SwiftUI

public struct ScanViewerView: View {
    @Bindable var document: ScanDocumentSession
    let uploadQueue: UploadQueueManager
    @Binding var unitSystem: MeasurementUnitSystem
    let onSaveResumedCapture: (CapturedScanPayload) -> Void
    let onOpenUploadQueue: () -> Void

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @State private var selectedTool: ViewerToolTab = .hygiene
    @State private var didSelectInitialTab = false
    @State private var isInspectorSidebarVisible = true
    @State private var hygieneState = HygieneTabState()
    @State private var modelState = ModelTabState()
    @State private var verifyState = VerifyTabState()
    @State private var deliverState = DeliverTabState()
    @State private var modalState = ViewerModalState()

    public var body: some View {
        let scan = document.metadata
        GeometryReader { geo in
            let useSideBySide = horizontalSizeClass == .regular && geo.size.width >= 680
            if useSideBySide {
                HStack(spacing: 0) {
                    viewportCanvas
                    if isInspectorSidebarVisible {
                        Divider()
                        inspectorSidebar
                            .frame(width: min(400, max(280, geo.size.width * 0.36)))
                            .background(Color(.secondarySystemBackground))
                    }
                }
            } else {
                VStack(spacing: 0) {
                    viewportCanvas
                        .frame(maxWidth: geo.size.width)
                    compactBottomPanel(maxHeight: min(340, max(240, geo.size.height * 0.46)))
                        .frame(maxWidth: geo.size.width)
                        .background(Color(.secondarySystemBackground))
                }
            }
        }
        .navigationTitle(scan.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    modalState.isShowingHelpSheet = true
                } label: {
                    Image(systemName: "questionmark.circle")
                }
                .accessibilityLabel("Field Help")
                .keyboardShortcut("/", modifiers: [.command])
            }

            if horizontalSizeClass == .regular {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            isInspectorSidebarVisible.toggle()
                        }
                    } label: {
                        Image(systemName: "sidebar.right")
                            .symbolVariant(isInspectorSidebarVisible ? .fill : .none)
                    }
                    .accessibilityLabel("Toggle Inspector Sidebar")
                    .keyboardShortcut("i", modifiers: [.command])
                }
            }
        }
        .background(iPadKeyboardShortcuts)
        .onAppear {
            hygieneState.syncCropBounds(from: scan.bounds)
            applyContextAwareLandingTabIfNeeded()
            #if DEBUG
                applyDebugViewerRouteIfPresent()
            #endif
        }
        .onChange(of: document.id) { _, _ in
            didSelectInitialTab = false
            verifyState.isQuickRulerActive = false
            hygieneState.syncCropBounds(from: document.metadata.bounds)
            modelState.resetOnScanRevision()
            verifyState.resetOnScanRevision()
            deliverState.resetOnScanRevision()
            applyContextAwareLandingTabIfNeeded()
        }
        .onChange(of: document.hygiene.activeScanRevision) { _, _ in
            hygieneState.syncCropBounds(from: document.metadata.bounds)
            modelState.resetOnScanRevision()
            verifyState.resetOnScanRevision()
            deliverState.resetOnScanRevision()
        }
        .sheet(isPresented: $modalState.isShowingHelpSheet) {
            FieldHelpSheetView(initialTabFilter: selectedTool.rawValue.lowercased())
        }
        .sheet(isPresented: $modalState.isShowingIFCCatalogSheet) {
            IFCStandardCatalogBrowserSheet()
        }
        .sheet(item: $modalState.activeActivityReport) { report in
            ActivityReportSheet(report: report)
        }
        .sheet(isPresented: $modalState.isShowingKeyframeGallery) {
            PosedKeyframeGallerySheet(
                scanID: document.id,
                keyframes: document.activeKeyframes,
                loadImage: { filename in document.keyframeImage(filename: filename) }
            )
        }
        .sheet(isPresented: $modalState.isShowingCRSSheet) {
            CoordinateSystemSheet(
                spatialReference: document.datum.activeSpatialReference,
                onSave: { updatedCRS in document.datum.updateSpatialReference(updatedCRS) },
                onRequestPickControlPoint: { draftCRS in
                    document.datum.updateSpatialReference(draftCRS)
                    modalState.isPickingControlPoint = true
                }
            )
        }
        .sheet(item: $modalState.inspectingBIMElement) { element in
            let floorY = StructuralIntersectionEngine.finishedFloorElevation(
                from: document.bim.activeGroups,
                fallbackMinY: scan.bounds.minY
            )
            let resolvedProfile = ViewerBIMElementHelper.resolveBIMProfile(for: element, scan: scan, bim: document.bim)
            let qaCounts = ViewerBIMElementHelper.resolveQACounts(for: element, in: document.bim)
            let config = BIMInspectorConfiguration(
                unitSystem: unitSystem,
                isReadOnly: modalState.inspectingIsReadOnly,
                qaCounts: qaCounts,
                floorElevationY: floorY,
                jobsite: scan.jobsite
            )
            BIMElementInspectorSheet(
                element: element,
                profile: resolvedProfile,
                config: config,
                onSave: { updatedElement, _, newClass in
                    ViewerBIMElementHelper.saveBIMElement(updatedElement, reclassifiedTo: newClass, in: document.bim)
                },
                onSwitchToEdit: modalState.inspectingIsReadOnly ? {
                    selectedTool = .model
                    modelState.interactionMode = .selectEdit
                } : nil
            )
        }
        .sheet(isPresented: $modalState.isShowingBulkInspector) {
            BulkBIMElementInspectorSheet(
                items: ViewerBIMElementHelper.resolveBulkEditableItems(
                    selectedTargets: modelState.multiSelectedTargets,
                    scan: scan,
                    bim: document.bim
                ),
                unitSystem: unitSystem,
                activeTemplate: document.templateCatalog.activeTemplate,
                onApply: { targets, patch in document.bim.applyBulkBIMPatch(patch, to: targets) }
            )
        }
        .sheet(isPresented: $modalState.isShowingTemplatesSheet) {
            IFCSchemaTemplateSheet(
                templateCatalog: document.templateCatalog,
                onApplyToActiveScan: { updated, overwrite in
                    document.bim.applyIFCTemplate(updated, overwriteExisting: overwrite)
                }
            )
        }
        .fileImporter(
            isPresented: $modalState.isShowingRefIFCImporter,
            allowedContentTypes: [.data, .item],
            allowsMultipleSelection: false
        ) { result in
            if case let .success(urls) = result, let first = urls.first {
                document.datum.importUnifiedReferenceIFC(from: first)
            }
        }
        .fullScreenCover(isPresented: $modalState.isShowingResumeCapture) {
            LiveCaptureView(
                resumeWorldMapData: document.store.loadWorldMapData(for: document.id),
                onSave: onSaveResumedCapture
            )
        }
        .alert(
            modelState.pendingDeleteTitle,
            isPresented: Binding(
                get: { modelState.pendingDeleteTargets != nil },
                set: { if !$0 { modelState.pendingDeleteTargets = nil } }
            )
        ) {
            Button("Remove IFC Objects", role: .destructive) {
                if let toDelete = modelState.pendingDeleteTargets {
                    let removeSet = Set(toDelete)
                    document.bim.deleteBIMTargets(toDelete)
                    modelState.multiSelectedTargets.subtract(removeSet)
                }
                modelState.pendingDeleteTargets = nil
            }
            Button("Cancel", role: .cancel) {
                modelState.pendingDeleteTargets = nil
            }
        } message: {
            Text("All \(document.hygiene.activePoints.count.formatted()) raw scan points will remain intact; only the selected IFC elements and their labels will be removed.")
        }
    }

    private var viewportCanvas: some View {
        ZStack(alignment: .top) {
            MetalPointCloudView(
                snapshot: ViewerRenderSnapshotBuilder.buildSnapshot(
                    document: document,
                    context: .init(
                        selectedTool: selectedTool,
                        hygiene: hygieneState,
                        model: modelState,
                        verify: verifyState,
                        isPickingControlPoint: modalState.isPickingControlPoint
                    )
                ),
                callbacks: MetalViewportCallbacks(
                    onTapPoint: handleViewportTap(_:),
                    onTapBIMTarget: { tapped in
                        if selectedTool == .model, modelState.interactionMode == .selectEdit, modelState.isMultiSelectMode {
                            if let tapped {
                                if modelState.multiSelectedTargets.contains(tapped) {
                                    modelState.multiSelectedTargets.remove(tapped)
                                } else {
                                    modelState.multiSelectedTargets.insert(tapped)
                                }
                            }
                        } else {
                            document.bim.selectedBIMTarget = tapped
                        }
                    },
                    onProjectionUpdate: { verifyState.projectedLabels = $0 },
                    onCameraEyeChanged: { verifyState.latestCameraEye = $0 }
                )
            )

            GeometryReader { geo in
                ForEach(document.activeMeasurements) { m in
                    if let pos = verifyState.projectedLabels[m.id],
                       pos.x >= 0, pos.x <= geo.size.width,
                       pos.y >= 0, pos.y <= geo.size.height {
                        Text(m.formattedDistance(unitSystem: unitSystem))
                            .font(.caption2.bold())
                            .foregroundStyle(.black)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Color.yellow, in: Capsule())
                            .shadow(radius: 2)
                            .position(pos)
                    }
                }
            }
            .allowsHitTesting(false)

            viewportHUD
        }
    }

    private var viewportHUD: some View {
        let scan = document.metadata
        return VStack(spacing: 8) {
            HStack(spacing: 6) {
                HStack(spacing: 4) {
                    Label("\(document.hygiene.activePoints.count.formatted())", systemImage: "circle.grid.3x3.fill")
                    if horizontalSizeClass == .regular {
                        Text("•")
                        Text(scan.dimensionsSummary(unitSystem: unitSystem))
                    }
                }
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .font(.caption2.monospacedDigit())
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .background(.ultraThinMaterial, in: Capsule())

                Spacer(minLength: 4)

                Button {
                    modalState.isShowingCRSSheet = true
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "globe")
                        Text(document.datum.activeSpatialReference.shortBadge)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                    .font(.caption2.bold())
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background(
                        document.datum.activeSpatialReference.isAligned
                            ? Color.green.opacity(0.28)
                            : Color(.systemBackground).opacity(0.2),
                        in: Capsule()
                    )
                    .background(.ultraThinMaterial, in: Capsule())
                    .foregroundStyle(document.datum.activeSpatialReference.isAligned ? .green : .primary)
                }
                .accessibilityLabel("Open Coordinate Reference System and Datum Alignment")

                if !document.activeKeyframes.isEmpty {
                    Button {
                        modalState.isShowingKeyframeGallery = true
                    } label: {
                        HStack(spacing: 3) {
                            Image(systemName: "camera.viewfinder")
                            Text("\(document.activeKeyframes.count)")
                                .font(.caption2.bold())
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 6)
                        .background(.ultraThinMaterial, in: Capsule())
                    }
                    .accessibilityLabel("Open posed field photos")
                }

                if document.undoController.canUndo || document.undoController.canRedo {
                    HStack(spacing: 2) {
                        Button {
                            document.undo()
                        } label: {
                            Image(systemName: "arrow.uturn.backward")
                                .font(.caption)
                                .padding(7)
                        }
                        .disabled(!document.undoController.canUndo)
                        .accessibilityLabel(
                            document.undoController.undoActionName.map { "Undo \($0)" } ?? "Undo"
                        )

                        Button {
                            document.redo()
                        } label: {
                            Image(systemName: "arrow.uturn.forward")
                                .font(.caption)
                                .padding(7)
                        }
                        .disabled(!document.undoController.canRedo)
                        .accessibilityLabel(
                            document.undoController.redoActionName.map { "Redo \($0)" } ?? "Redo"
                        )
                    }
                    .background(.ultraThinMaterial, in: Capsule())
                }

                Button {
                    verifyState.isQuickRulerActive.toggle()
                    if !verifyState.isQuickRulerActive {
                        verifyState.pendingMeasureStart = nil
                    }
                } label: {
                    Image(systemName: "ruler")
                        .font(.caption)
                        .padding(7)
                        .background(verifyState.isQuickRulerActive ? Color.yellow : Color.clear, in: Circle())
                        .background(.ultraThinMaterial, in: Circle())
                        .foregroundStyle(verifyState.isQuickRulerActive ? .black : .primary)
                }
                .accessibilityLabel("Toggle Quick 3D Ruler")

                Button {
                    verifyState.fitTrigger += 1
                } label: {
                    Image(systemName: "arrow.up.left.and.down.right.magnifyingglass")
                        .font(.caption)
                        .padding(7)
                        .background(.ultraThinMaterial, in: Circle())
                }
                .accessibilityLabel("Fit camera to scan")
            }

            if modalState.isPickingControlPoint {
                HStack(spacing: 8) {
                    Text("Tap 3D benchmark point on cloud for Survey Control")
                        .font(.caption.bold())
                    Button("Cancel") {
                        modalState.isPickingControlPoint = false
                        modalState.isShowingCRSSheet = true
                    }
                    .font(.caption2.bold())
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Color.black.opacity(0.2), in: Capsule())
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(.green.opacity(0.92), in: Capsule())
                .foregroundStyle(.black)
            } else if verifyState.isQuickRulerActive || (selectedTool == .verify && verifyState.subMode == .measure) {
                HStack(spacing: 8) {
                    Text(verifyState.pendingMeasureStart == nil ? "Ruler: Tap 1st point" : "Ruler: Tap 2nd point")
                        .font(.caption.bold())
                    if verifyState.isQuickRulerActive {
                        Button("Done") {
                            verifyState.isQuickRulerActive = false
                            verifyState.pendingMeasureStart = nil
                        }
                        .font(.caption2.bold())
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Color.black.opacity(0.2), in: Capsule())
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(.yellow.opacity(0.92), in: Capsule())
                .foregroundStyle(.black)
            } else if selectedTool == .model, modelState.interactionMode == .createNew, modelState.planarSelection == nil {
                Text(
                    modelState.primitiveMode == .plane
                        ? "Plane (\(modelState.planarPickMode.shortTitle)): Tap point \(modelState.planarSeedPicks.count + 1) of \(modelState.planarPickMode.rawValue)"
                        : "\(modelState.primitiveMode.rawValue): Tap point \(modelState.planarSeedPicks.count + 1) (min 3)"
                )
                .font(.caption.bold())
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(.cyan.opacity(0.92), in: Capsule())
                .foregroundStyle(.black)
            } else if let target = document.bim.selectedBIMTarget,
                      let element = ViewerBIMElementHelper.resolveSelectedElement(target, in: document.bim) {
                let profile = ViewerBIMElementHelper.resolveBIMProfile(for: element, scan: scan, bim: document.bim)
                let isReady = profile.apsReadiness.infillStatus == .fieldVerifiedReady
                HStack(spacing: 8) {
                    Circle()
                        .fill(element.semanticClass.swiftUIColor)
                        .frame(width: 9, height: 9)
                    Text(element.displayName)
                        .font(.caption.bold())
                        .lineLimit(1)
                    Image(systemName: isReady ? "checkmark.seal.fill" : "exclamationmark.circle.fill")
                        .font(.caption2)
                        .foregroundStyle(isReady ? .green : .orange)
                    Button {
                        ViewerBIMElementHelper.openBIMInspector(
                            for: element,
                            readOnly: selectedTool == .verify,
                            bim: document.bim,
                            modals: &modalState
                        )
                    } label: {
                        Text(selectedTool == .verify ? "IFC Data" : "Edit IFC")
                            .font(.caption2.bold())
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Color.accentColor, in: Capsule())
                            .foregroundStyle(.white)
                    }
                    Button {
                        document.bim.selectedBIMTarget = nil
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(.ultraThinMaterial, in: Capsule())
            }
        }
        .padding(12)
    }

    private var inspectorSidebar: some View {
        VStack(spacing: 0) {
            Picker("Tool", selection: $selectedTool) {
                ForEach(ViewerToolTab.allCases) { tab in
                    Image(systemName: tab.systemImage).tag(tab)
                }
            }
            .pickerStyle(.segmented)
            .padding(12)

            Divider()

            ScrollView {
                toolContent
                    .padding(14)
            }
        }
    }

    private func compactBottomPanel(maxHeight: CGFloat) -> some View {
        VStack(spacing: 0) {
            Picker("Tool", selection: $selectedTool) {
                ForEach(ViewerToolTab.allCases) { tab in
                    Text(tab.rawValue).tag(tab)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 10)
            .padding(.top, 10)
            .padding(.bottom, 6)

            ScrollView {
                toolContent
                    .padding(.horizontal, 14)
                    .padding(.bottom, 16)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: maxHeight)
        }
    }

    @ViewBuilder
    private var toolContent: some View {
        switch selectedTool {
        case .hygiene:
            HygieneTabInspectorView(
                hygiene: document.hygiene,
                metadata: document.metadata,
                hasClassifiedGroups: !document.bim.activeGroups.isEmpty,
                hasKeyframes: !document.activeKeyframes.isEmpty,
                statusMessage: document.statusMessage,
                state: $hygieneState,
                onResumeCapture: { modalState.isShowingResumeCapture = true },
                onViewMeshInVerify: {
                    selectedTool = .verify
                    verifyState.subMode = .preview
                    verifyState.inspectViewMode = .mesh
                },
                onPresentReport: { modalState.activeActivityReport = $0 }
            )
        case .datum:
            DatumTabInspectorView(
                datum: document.datum,
                onOpenCRSSheet: { modalState.isShowingCRSSheet = true },
                onStartPickControlPoint: { modalState.isPickingControlPoint = true },
                onOpenReferenceIFCImporter: { modalState.isShowingRefIFCImporter = true },
                onOpenTemplatesSheet: { modalState.isShowingTemplatesSheet = true },
                onPresentReport: { modalState.activeActivityReport = $0 }
            )
        case .model:
            ModelTabInspectorView(
                bim: document.bim,
                hygiene: document.hygiene,
                scan: document.metadata,
                activeTemplateName: document.templateCatalog.activeTemplate?.name,
                unitSystem: unitSystem,
                activeCropBox: selectedTool == .hygiene ? hygieneState.cropBox : nil,
                state: $modelState,
                verifyState: $verifyState,
                onOpenTemplatesSheet: { modalState.isShowingTemplatesSheet = true },
                onOpenIFCCatalogSheet: { modalState.isShowingIFCCatalogSheet = true },
                onInspectElement: { el, ro in
                    ViewerBIMElementHelper.openBIMInspector(for: el, readOnly: ro, bim: document.bim, modals: &modalState)
                },
                onOpenBulkInspector: { modalState.isShowingBulkInspector = true },
                onPresentReport: { modalState.activeActivityReport = $0 }
            )
        case .verify:
            VerifyTabInspectorView(
                document: document,
                unitSystem: $unitSystem,
                state: $verifyState,
                modelState: $modelState,
                onSelectTool: { selectedTool = $0 },
                onInspectElement: { el, ro in
                    ViewerBIMElementHelper.openBIMInspector(for: el, readOnly: ro, bim: document.bim, modals: &modalState)
                },
                onOpenBulkInspector: { modalState.isShowingBulkInspector = true },
                onPresentReport: { modalState.activeActivityReport = $0 }
            )
        case .deliver:
            DeliverTabInspectorView(
                document: document,
                uploadQueue: uploadQueue,
                state: $deliverState,
                onOpenUploadQueue: onOpenUploadQueue,
                onPresentReport: { modalState.activeActivityReport = $0 }
            )
        }
    }

    private func handleViewportTap(_ point: SIMD3<Float>) {
        if modalState.isPickingControlPoint {
            document.datum.appendControlPoint(at: point)
            modalState.isPickingControlPoint = false
            modalState.isShowingCRSSheet = true
            return
        }
        if verifyState.isQuickRulerActive || (selectedTool == .verify && verifyState.subMode == .measure) {
            if let start = verifyState.pendingMeasureStart {
                document.addMeasurement(start: start, end: point)
                verifyState.pendingMeasureStart = nil
            } else {
                verifyState.pendingMeasureStart = point
            }
        } else if selectedTool == .model {
            if modelState.primitiveMode == .plane, modelState.planarSelection == nil {
                modelState.planarError = nil
                modelState.planarSeedPicks.append(point)
                if modelState.planarSeedPicks.count == modelState.planarPickMode.rawValue {
                    PlanarSelectionFitHelper.fitPlanarSelection(
                        from: modelState.planarSeedPicks,
                        fallbackBounds: document.metadata.bounds,
                        cameraEye: verifyState.latestCameraEye,
                        document: document,
                        state: &modelState
                    )
                }
            } else if modelState.primitiveMode != .plane {
                modelState.planarError = nil
                modelState.planarSeedPicks.append(point)
            }
        }
    }

    private var iPadKeyboardShortcuts: some View {
        Group {
            Button("") { selectedTool = .hygiene }.keyboardShortcut("1", modifiers: .command)
            Button("") { selectedTool = .datum }.keyboardShortcut("2", modifiers: .command)
            Button("") { selectedTool = .model }.keyboardShortcut("3", modifiers: .command)
            Button("") { selectedTool = .verify }.keyboardShortcut("4", modifiers: .command)
            Button("") { selectedTool = .deliver }.keyboardShortcut("5", modifiers: .command)
            Button("") { verifyState.fitTrigger += 1 }.keyboardShortcut("f", modifiers: .command)
            Button("") { modalState.isShowingTemplatesSheet = true }.keyboardShortcut("t", modifiers: .command)
            Button("") { document.undo() }
                .keyboardShortcut("z", modifiers: .command)
                .disabled(!document.undoController.canUndo)
            Button("") { document.redo() }
                .keyboardShortcut("z", modifiers: [.command, .shift])
                .disabled(!document.undoController.canRedo)
        }
        .frame(width: 0, height: 0)
        .opacity(0)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func applyContextAwareLandingTabIfNeeded() {
        guard !didSelectInitialTab else { return }
        didSelectInitialTab = true
        let bim = document.bim
        let hasIFCObjects = !bim.activeGroups.isEmpty ||
            !bim.activeMEPRuns.isEmpty ||
            !bim.activeOpenings.isEmpty ||
            !bim.activePenetrations.isEmpty
        selectedTool = hasIFCObjects ? .verify : .hygiene
    }

    #if DEBUG
        private func applyDebugViewerRouteIfPresent() {
            let args = ProcessInfo.processInfo.arguments
            guard let idx = args.firstIndex(of: "-docRoute"), idx + 1 < args.count else { return }
            switch args[idx + 1] {
            case "hygiene":
                selectedTool = .hygiene
            case "datum":
                selectedTool = .datum
            case "model":
                selectedTool = .model
                modelState.interactionMode = .selectEdit
                let rep = document.bim.analyzeIFCConstraints()
                modelState.acceptedConstraintIDs = Set(rep.proposals.filter(\.defaultAccepted).map(\.id))
            case "model_create":
                selectedTool = .model
                modelState.interactionMode = .createNew
            case "model_auto":
                selectedTool = .model
                modelState.interactionMode = .autoClassify
            case "verify_preview":
                selectedTool = .verify
                verifyState.subMode = .preview
            case "verify_measure":
                selectedTool = .verify
                verifyState.subMode = .measure
            case "verify_qa":
                selectedTool = .verify
                verifyState.subMode = .qaLOA
            case "deliver":
                selectedTool = .deliver
            case "sheet_crs":
                selectedTool = .datum
                modalState.isShowingCRSSheet = true
            default:
                break
            }
        }
    #endif
}
