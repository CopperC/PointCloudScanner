import simd
import SwiftUI

public struct ScanViewerView: View {
    @Bindable var document: ScanDocumentSession
    let uploadQueue: UploadQueueManager
    @Binding var unitSystem: MeasurementUnitSystem
    let onSaveResumedCapture: (CapturedScanPayload) -> Void
    let onOpenUploadQueue: () -> Void

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage(AppAppearanceTheme.storageKey) private var themeRaw = AppAppearanceTheme.systemAuto.rawValue
    @AppStorage("pencilPrecisionMode") private var pencilPrecisionMode = true

    @State private var selectedTool: ViewerToolTab = .hygiene
    @State private var didSelectInitialTab = false
    @State private var isInspectorSidebarVisible = true
    @State private var sheetDetent: SonosSheetDetent = .half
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
                        Rectangle()
                            .fill(tokens.hairline)
                            .frame(width: 1)
                        inspectorSidebar
                            .frame(width: min(400, max(300, geo.size.width * 0.35)))
                            .background(tokens.sheetBackground)
                    }
                }
                .background(tokens.pageBackground)
            } else {
                ZStack(alignment: .bottom) {
                    viewportCanvas
                        .frame(maxWidth: geo.size.width, maxHeight: geo.size.height)
                    SonosBottomSheetContainer(
                        detent: $sheetDetent,
                        containerHeight: geo.size.height,
                        tokens: tokens
                    ) {
                        SonosOperationalHeaderView(
                            status: currentOperationalStatus,
                            tokens: tokens,
                            onNextAction: handleOperationalNextAction
                        )
                    } content: {
                        VStack(spacing: 12) {
                            WorkflowTabBarView(
                                selectedTool: $selectedTool,
                                status: currentOperationalStatus,
                                showLabels: true,
                                tokens: tokens
                            )
                            toolContent
                        }
                    }
                }
                .background(tokens.pageBackground)
            }
        }
        .navigationTitle(scan.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(tokens.pageBackground, for: .navigationBar)
        .toolbar {
            if document.undoController.canUndo || document.undoController.canRedo {
                ToolbarItem(placement: .topBarTrailing) {
                    HStack(spacing: 2) {
                        Button {
                            document.undo()
                        } label: {
                            Image(systemName: "arrow.uturn.backward")
                                .font(.system(size: 14))
                        }
                        .disabled(!document.undoController.canUndo)
                        .accessibilityLabel(document.undoController.undoActionName.map { "Undo \($0)" } ?? "Undo")

                        Button {
                            document.redo()
                        } label: {
                            Image(systemName: "arrow.uturn.forward")
                                .font(.system(size: 14))
                        }
                        .disabled(!document.undoController.canRedo)
                        .accessibilityLabel(document.undoController.redoActionName.map { "Redo \($0)" } ?? "Redo")
                    }
                    .foregroundStyle(tokens.primaryInk)
                }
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
                            .foregroundStyle(tokens.primaryInk)
                    }
                    .hoverEffect(.highlight)
                    .accessibilityLabel("Toggle Inspector Sidebar")
                    .keyboardShortcut("i", modifiers: [.command])
                }
            }

            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Section("Appearance") {
                        ForEach(AppAppearanceTheme.allCases) { themeOption in
                            Button {
                                themeRaw = themeOption.rawValue
                            } label: {
                                Label(
                                    themeOption.displayName,
                                    systemImage: activeTheme == themeOption ? "checkmark" : themeOption.systemImage
                                )
                            }
                        }
                    }
                    Section("Units") {
                        Button {
                            unitSystem = .imperial
                        } label: {
                            Label("Imperial (ft / in)", systemImage: unitSystem == .imperial ? "checkmark" : "ruler")
                        }
                        Button {
                            unitSystem = .metric
                        } label: {
                            Label("Metric (m / mm)", systemImage: unitSystem == .metric ? "checkmark" : "ruler")
                        }
                    }
                    Section("Capture Tools") {
                        Button {
                            modalState.isShowingCRSSheet = true
                        } label: {
                            Label("Datum & CRS (\(document.datum.activeSpatialReference.shortBadge))", systemImage: "globe")
                        }
                        if !document.activeKeyframes.isEmpty {
                            Button {
                                modalState.isShowingKeyframeGallery = true
                            } label: {
                                Label("Posed Field Photos (\(document.activeKeyframes.count))", systemImage: "camera.viewfinder")
                            }
                        }
                        Button {
                            modalState.isShowingTemplatesSheet = true
                        } label: {
                            Label("IFC Schema Templates", systemImage: "doc.badge.gearshape")
                        }
                        Button {
                            modalState.isShowingIFCCatalogSheet = true
                        } label: {
                            Label("buildingSMART IFC Catalog", systemImage: "books.vertical")
                        }
                    }
                    Divider()
                    Button {
                        modalState.isShowingHelpSheet = true
                    } label: {
                        Label("Field Help", systemImage: "questionmark.circle")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(tokens.primaryInk)
                        .frame(minWidth: 36, minHeight: 36)
                }
                .hoverEffect(.highlight)
                .accessibilityLabel("Viewer Menu")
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
            let hostWalls = document.bim.activeGroups
                .filter { $0.semanticClass == .wall }
                .map { HostWallOption(id: $0.id, name: $0.name) }
            let config = BIMInspectorConfiguration(
                unitSystem: unitSystem,
                isReadOnly: modalState.inspectingIsReadOnly,
                qaCounts: qaCounts,
                floorElevationY: floorY,
                jobsite: scan.jobsite,
                availableHostWalls: hostWalls
            )
            BIMElementInspectorSheet(
                element: element,
                profile: resolvedProfile,
                config: config,
                activeTemplate: document.templateCatalog.activeTemplate,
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
            let isStage2Envelope = document.metadata.captureQuality?.isRoomPlanEnvelopeOnly == true
            LiveCaptureView(
                resumeWorldMapData: document.store.loadWorldMapData(for: document.id),
                appendTargetScanName: isStage2Envelope ? document.metadata.name : nil,
                onSave: { payload in
                    if isStage2Envelope {
                        Task { await document.appendRelocalizedLiDARPass(payload: payload) }
                    } else {
                        onSaveResumedCapture(payload)
                    }
                }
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

    private var activeTheme: AppAppearanceTheme {
        AppAppearanceTheme(rawValue: themeRaw) ?? .systemAuto
    }

    private var tokens: SonosThemeTokens {
        activeTheme.tokens(for: colorScheme)
    }

    private var primaryRenderSnapshot: RenderSceneSnapshot {
        ViewerRenderSnapshotBuilder.buildSnapshot(
            document: document,
            context: .init(
                selectedTool: selectedTool,
                hygiene: hygieneState,
                model: modelState,
                verify: verifyState,
                isPickingControlPoint: modalState.isPickingControlPoint,
                viewportClearColor: activeTheme.viewportClearColor(systemColorScheme: colorScheme),
                isDarkViewport: activeTheme.isDarkViewport(systemColorScheme: colorScheme),
                pencilPrecisionMode: pencilPrecisionMode
            )
        )
    }

    private var primaryCanvasCallbacks: MetalViewportCallbacks {
        MetalViewportCallbacks(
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
            onCameraEyeChanged: { verifyState.latestCameraEye = $0 },
            onCameraOrientationChanged: { verifyState.cameraOrientation = $0 },
            onCropBoxDragged: { updatedBox, activeHandle in
                hygieneState.applyCropBox(updatedBox)
                hygieneState.activeCropHandle = activeHandle
            },
            onHoveredCropHandleChanged: { hovered in
                hygieneState.hoveredCropHandle = hovered
            },
            onHover3DPoint: { hovered in
                verifyState.hovered3DPoint = hovered
            },
            onPencilSqueeze: { _ in
                withAnimation(.snappy(duration: 0.18)) {
                    verifyState.isShowingPencilPalette.toggle()
                }
            },
            onPencilDoubleTap: {
                toggleQuickRuler()
            },
            onContextMenuAction: { action in
                handleContextMenuAction(action)
            }
        )
    }

    private var viewportModeCornerLabel: String {
        switch verifyState.inspectViewMode {
        case .overlay: "3D IFC + Cloud"
        case .ifcPreview: "3D IFC Preview"
        case .mesh: "3D Mesh"
        case .pointCloudOnly: "3D Point Cloud"
        }
    }

    private var splitDividerSummary: String {
        let pts = document.hygiene.activePoints.count.formatted()
        let status = currentOperationalStatus
        let bimText = status.bimTotalCount > 0
            ? "\(status.bimReadyCount)/\(status.bimTotalCount) BIM Ready"
            : status.stage.shortBadge
        return "\(pts) PTS • \(bimText)"
    }

    private var viewportCanvas: some View {
        let isCompact = horizontalSizeClass != .regular
        let theme = activeTheme
        let bottomControlInset: CGFloat = isCompact ? 168 : 12
        return ZStack(alignment: .top) {
            if verifyState.canvasLayoutMode == .split {
                VStack(spacing: 0) {
                    ZStack(alignment: .bottomTrailing) {
                        MetalPointCloudView(
                            snapshot: primaryRenderSnapshot,
                            callbacks: primaryCanvasCallbacks
                        )
                        SonosCanvasCornerTag(text: viewportModeCornerLabel, tokens: tokens)
                            .padding(10)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                    SonosSplitMetricDivider(text: splitDividerSummary, tokens: tokens)

                    ZStack(alignment: .bottomTrailing) {
                        MetalPointCloudView(
                            snapshot: primaryRenderSnapshot,
                            callbacks: MetalViewportCallbacks(
                                onTapPoint: handleViewportTap(_:),
                                onTapBIMTarget: { tapped in
                                    document.bim.selectedBIMTarget = tapped
                                }
                            ),
                            initialCameraPreset: .top
                        )
                        SonosCanvasCornerTag(text: "2D Ortho Plan", tokens: tokens)
                            .padding(10)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.bottom, isCompact ? 156 : 0)
                }
            } else {
                ZStack(alignment: .bottomLeading) {
                    MetalPointCloudView(
                        snapshot: primaryRenderSnapshot,
                        callbacks: primaryCanvasCallbacks
                    )
                    SonosCanvasCornerTag(
                        text: verifyState.canvasLayoutMode == .twoD ? "2D Ortho Plan" : viewportModeCornerLabel,
                        tokens: tokens
                    )
                    .padding(.leading, 12)
                    .padding(.bottom, bottomControlInset)
                }
            }

            GeometryReader { geo in
                ForEach(document.activeMeasurements) { m in
                    if let pos = verifyState.projectedLabels[m.id],
                       pos.x >= 0, pos.x <= geo.size.width,
                       pos.y >= 0, pos.y <= geo.size.height {
                        Text(m.formattedDistance(unitSystem: unitSystem))
                            .font(.caption2.bold().monospacedDigit())
                            .foregroundStyle(tokens.isDark ? Color(white: 0.08) : Color.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(tokens.isDark ? Color(white: 0.94) : Color(white: 0.10), in: Capsule())
                            .shadow(color: .black.opacity(0.22), radius: 2)
                            .position(pos)
                    }
                }

                if let hover = verifyState.hovered3DPoint,
                   hover.screenPoint.x >= 0, hover.screenPoint.x <= geo.size.width,
                   hover.screenPoint.y >= 0, hover.screenPoint.y <= geo.size.height {
                    hoverSnapReticle(hover, viewportWidth: geo.size.width)
                }
            }
            .allowsHitTesting(false)

            viewportHUD

            VStack {
                Spacer()
                HStack(alignment: .bottom, spacing: 10) {
                    if verifyState.isShowingPencilPalette {
                        PencilQuickPaletteView(
                            activeTheme: theme,
                            isQuickRulerActive: verifyState.isQuickRulerActive,
                            isCropEnabled: hygieneState.cropEnabled,
                            isOrthographic: verifyState.cameraOrientation.isOrthographic,
                            pencilPrecisionMode: pencilPrecisionMode,
                            canUndo: document.undoController.canUndo,
                            canRedo: document.undoController.canRedo,
                            onToggleRuler: toggleQuickRuler,
                            onLaunchPlanePick: { mode in
                                selectedTool = .model
                                modelState.interactionMode = .createNew
                                modelState.primitiveMode = .plane
                                modelState.planarPickMode = mode
                                modelState.clearPlanarDraft()
                                verifyState.isShowingPencilPalette = false
                            },
                            onToggleCropBox: toggleCropBoxFromQuickAction,
                            onToggleOrthographic: toggleOrthographicProjection,
                            onHomeFit: sendHomeFitCommand,
                            onTogglePencilPrecision: { pencilPrecisionMode.toggle() },
                            onUndo: { document.undo() },
                            onRedo: { document.redo() },
                            onClose: { verifyState.isShowingPencilPalette = false }
                        )
                    }
                    Spacer()
                    ViewCubeOverlayView(
                        orientation: verifyState.cameraOrientation,
                        trueNorthAzimuthDegrees: document.datum.activeSpatialReference.mapConversion.trueNorthAzimuthDegrees,
                        isCompact: isCompact,
                        activeTheme: theme,
                        onSelectPreset: { preset in
                            verifyState.pendingCameraCommand = CameraCommand(
                                kind: .preset(preset, autoOrtho: preset.isOrthogonalFace)
                            )
                        },
                        onOrbitDelta: { dx, dy in
                            verifyState.pendingCameraCommand = CameraCommand(
                                kind: .orbitDelta(dx: dx, dy: dy)
                            )
                        },
                        onToggleOrthographic: toggleOrthographicProjection
                    )
                }
                .padding(.horizontal, 12)
                .padding(.bottom, bottomControlInset)
            }
        }
        .onChange(of: verifyState.canvasLayoutMode) { oldMode, newMode in
            if newMode == .twoD {
                verifyState.pendingCameraCommand = CameraCommand(kind: .preset(.top, autoOrtho: true))
            } else if oldMode == .twoD, newMode == .threeD {
                verifyState.pendingCameraCommand = CameraCommand(kind: .preset(.homeIso, autoOrtho: true))
            }
        }
    }

    private func hoverSnapReticle(_ hover: Hovered3DPoint, viewportWidth: CGFloat) -> some View {
        let p = hover.worldPosition
        let aff = hover.elevationAFFMeters
        let labelText = if unitSystem == .imperial {
            String(format: "%.2f, %.2f, %.2f ft • AFF %.2f ft", p.x * 3.28084, p.y * 3.28084, p.z * 3.28084, aff * 3.28084)
        } else {
            String(format: "%.2f, %.2f, %.2f m • AFF %.2f m", p.x, p.y, p.z, aff)
        }
        let clampedX = min(max(hover.screenPoint.x, 96), max(96, viewportWidth - 96))
        let labelY = max(24, hover.screenPoint.y - 26)
        return ZStack {
            Circle()
                .stroke(FieldPalette.laserCyan, lineWidth: 1.5)
                .frame(width: 18, height: 18)
                .position(hover.screenPoint)
            Circle()
                .fill(tokens.isDark ? Color.white : Color.black)
                .frame(width: 4, height: 4)
                .position(hover.screenPoint)
            Text(labelText)
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .foregroundStyle(FieldPalette.laserCyan)
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(Color.black.opacity(0.76), in: Capsule())
                .position(x: clampedX, y: labelY)
        }
    }

    private var viewportHUD: some View {
        let scan = document.metadata
        let hudBtnSize: CGFloat = horizontalSizeClass == .regular ? 40 : 36
        return VStack(spacing: 8) {
            ZStack {
                HStack(spacing: 6) {
                    if horizontalSizeClass == .regular {
                        HStack(spacing: 5) {
                            Image(systemName: "circle.grid.3x3.fill")
                                .font(.system(size: 10))
                            Text("\(document.hygiene.activePoints.count.formatted()) pts")
                                .lineLimit(1)
                        }
                        .font(.system(size: 11, weight: .medium).monospacedDigit())
                        .foregroundStyle(tokens.primaryInk)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(tokens.cardBackground.opacity(0.92), in: Capsule())
                        .overlay(Capsule().stroke(tokens.hairline, lineWidth: 1))
                    }

                    Spacer(minLength: 4)

                    HStack(spacing: 6) {
                        Button {
                            toggleQuickRuler()
                        } label: {
                            Image(systemName: "ruler")
                                .font(.system(size: 13, weight: .medium))
                                .frame(width: hudBtnSize, height: hudBtnSize)
                                .contentShape(Circle())
                                .background(
                                    verifyState.isQuickRulerActive ? FieldPalette.laserCyan : tokens.cardBackground.opacity(0.92),
                                    in: Circle()
                                )
                                .overlay(Circle().stroke(tokens.hairline, lineWidth: 1))
                                .foregroundStyle(verifyState.isQuickRulerActive ? .black : tokens.primaryInk)
                        }
                        .hoverEffect(.highlight)
                        .accessibilityLabel("Toggle Quick 3D Ruler")

                        if horizontalSizeClass == .regular {
                            Button {
                                withAnimation(.snappy(duration: 0.18)) {
                                    verifyState.isShowingPencilPalette.toggle()
                                }
                            } label: {
                                Image(systemName: "applepencil.tip")
                                    .font(.system(size: 13, weight: .medium))
                                    .frame(width: hudBtnSize, height: hudBtnSize)
                                    .contentShape(Circle())
                                    .background(
                                        verifyState.isShowingPencilPalette ? tokens.primaryFill : tokens.cardBackground.opacity(0.92),
                                        in: Circle()
                                    )
                                    .overlay(Circle().stroke(tokens.hairline, lineWidth: 1))
                                    .foregroundStyle(verifyState.isShowingPencilPalette ? tokens.primaryFillText : tokens.primaryInk)
                            }
                            .hoverEffect(.highlight)
                            .accessibilityLabel("Toggle Apple Pencil Quick Palette")
                        }
                    }
                }

                SonosSegmentedPill(
                    items: ViewerCanvasLayoutMode.allCases,
                    selection: $verifyState.canvasLayoutMode,
                    title: { $0.rawValue },
                    tokens: tokens
                )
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
                .background(FieldPalette.laserEmerald.opacity(0.92), in: Capsule())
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
                .background(FieldPalette.laserCyan.opacity(0.92), in: Capsule())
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
                        .foregroundStyle(isReady ? FieldPalette.laserEmerald : FieldPalette.safetyVermilion)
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
                            .background(tokens.primaryFill, in: Capsule())
                            .foregroundStyle(tokens.primaryFillText)
                    }
                    Button {
                        document.bim.selectedBIMTarget = nil
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(tokens.secondaryInk)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(tokens.cardBackground.opacity(0.95), in: Capsule())
                .overlay(Capsule().stroke(tokens.hairline, lineWidth: 1))
            }
        }
        .padding(12)
    }

    private var currentOperationalStatus: ScanOperationalStatus {
        ScanOperationalStatus.evaluate(
            document: document,
            uploadQueue: uploadQueue,
            isExporting: deliverState.isExporting,
            isGeneratingOrtho: deliverState.isGeneratingOrtho
        )
    }

    private func handleOperationalNextAction(_ action: RecommendedNextAction) {
        if action.launchesStage2MEP {
            modalState.isShowingResumeCapture = true
        } else if let target = action.targetTab {
            selectedTool = target
        }
    }

    private var inspectorSidebar: some View {
        let opStatus = currentOperationalStatus
        return VStack(spacing: 0) {
            VStack(spacing: 12) {
                SonosOperationalHeaderView(
                    status: opStatus,
                    tokens: tokens,
                    onNextAction: handleOperationalNextAction
                )
                WorkflowTabBarView(
                    selectedTool: $selectedTool,
                    status: opStatus,
                    showLabels: false,
                    tokens: tokens
                )
            }
            .padding(14)

            Rectangle()
                .fill(tokens.hairline)
                .frame(height: 1)

            ScrollView {
                toolContent
                    .padding(14)
            }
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

    private func sendHomeFitCommand() {
        verifyState.pendingCameraCommand = CameraCommand(kind: .fitHome)
    }

    private func toggleOrthographicProjection() {
        verifyState.pendingCameraCommand = CameraCommand(
            kind: .setOrthographic(!verifyState.cameraOrientation.isOrthographic)
        )
    }

    private func toggleQuickRuler() {
        verifyState.isQuickRulerActive.toggle()
        if !verifyState.isQuickRulerActive {
            verifyState.pendingMeasureStart = nil
        }
    }

    private func toggleCropBoxFromQuickAction() {
        selectedTool = .hygiene
        hygieneState.cropEnabled.toggle()
    }

    private func handleContextMenuAction(_ action: ViewportContextAction) {
        switch action {
        case let .editElement(target):
            document.bim.selectedBIMTarget = target
            if let element = ViewerBIMElementHelper.resolveSelectedElement(target, in: document.bim) {
                ViewerBIMElementHelper.openBIMInspector(
                    for: element,
                    readOnly: false,
                    bim: document.bim,
                    modals: &modalState
                )
            }
        case let .focusElement(target):
            if let bounds = document.bim.bounds(for: target) {
                verifyState.pendingCameraCommand = CameraCommand(kind: .focusBounds(bounds))
            }
        case let .flipNormal(groupID):
            document.bim.flipGroupNormal(id: groupID)
        case let .detectOpenings(groupID):
            document.bim.detectAndSaveOpenings(forWallGroupID: groupID)
        case let .deleteElement(target):
            modelState.pendingDeleteTitle = "Remove selected IFC object?"
            modelState.pendingDeleteTargets = [target]
        case .homeFit:
            sendHomeFitCommand()
        case .toggleOrthographic:
            toggleOrthographicProjection()
        case .toggleQuickRuler:
            toggleQuickRuler()
        case .toggleCropBox:
            toggleCropBoxFromQuickAction()
        }
    }

    private func handleEscapeKey() {
        if modalState.isPickingControlPoint {
            modalState.isPickingControlPoint = false
        } else if verifyState.isShowingPencilPalette {
            verifyState.isShowingPencilPalette = false
        } else if verifyState.isQuickRulerActive {
            verifyState.isQuickRulerActive = false
            verifyState.pendingMeasureStart = nil
        } else if !modelState.planarSeedPicks.isEmpty || modelState.planarSelection != nil {
            modelState.clearPlanarDraft()
        } else if document.bim.selectedBIMTarget != nil {
            document.bim.selectedBIMTarget = nil
        }
    }

    private var iPadKeyboardShortcuts: some View {
        let modalOpen = modalState.hasAnyModalPresented
        return Group {
            Button("") { selectedTool = .hygiene }.keyboardShortcut("1", modifiers: .command)
            Button("") { selectedTool = .datum }.keyboardShortcut("2", modifiers: .command)
            Button("") { selectedTool = .model }.keyboardShortcut("3", modifiers: .command)
            Button("") { selectedTool = .verify }.keyboardShortcut("4", modifiers: .command)
            Button("") { selectedTool = .deliver }.keyboardShortcut("5", modifiers: .command)
            Button("") { sendHomeFitCommand() }.keyboardShortcut("f", modifiers: .command)
            Button("") { modalState.isShowingTemplatesSheet = true }.keyboardShortcut("t", modifiers: .command)
            Button("") { document.undo() }
                .keyboardShortcut("z", modifiers: .command)
                .disabled(!document.undoController.canUndo)
            Button("") { document.redo() }
                .keyboardShortcut("z", modifiers: [.command, .shift])
                .disabled(!document.undoController.canRedo)

            // Unmodified CAD shortcuts guarded so they never fire while editing text inside modal sheets
            Button("") { sendHomeFitCommand() }
                .keyboardShortcut("h", modifiers: [])
                .disabled(modalOpen)
            Button("") { toggleOrthographicProjection() }
                .keyboardShortcut("o", modifiers: [])
                .disabled(modalOpen)
            Button("") { toggleQuickRuler() }
                .keyboardShortcut(.space, modifiers: [])
                .disabled(modalOpen)
            Button("") { handleEscapeKey() }
                .keyboardShortcut(.escape, modifiers: [])
                .disabled(modalOpen)
            Button("") {
                if let target = document.bim.selectedBIMTarget {
                    modelState.pendingDeleteTitle = "Remove selected IFC object?"
                    modelState.pendingDeleteTargets = [target]
                }
            }
            .keyboardShortcut(.delete, modifiers: [])
            .disabled(modalOpen || document.bim.selectedBIMTarget == nil)
            Button("") {
                verifyState.pendingCameraCommand = CameraCommand(kind: .preset(.top, autoOrtho: true))
            }
            .keyboardShortcut("1", modifiers: [])
            .disabled(modalOpen)
            Button("") {
                verifyState.pendingCameraCommand = CameraCommand(kind: .preset(.front, autoOrtho: true))
            }
            .keyboardShortcut("2", modifiers: [])
            .disabled(modalOpen)
            Button("") {
                verifyState.pendingCameraCommand = CameraCommand(kind: .preset(.right, autoOrtho: true))
            }
            .keyboardShortcut("3", modifiers: [])
            .disabled(modalOpen)
            Button("") {
                verifyState.pendingCameraCommand = CameraCommand(kind: .preset(.homeIso, autoOrtho: false))
            }
            .keyboardShortcut("7", modifiers: [])
            .disabled(modalOpen)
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
