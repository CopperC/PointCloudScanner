import SwiftUI

enum ViewerToolTab: String, CaseIterable, Identifiable {
    case hygiene = "Hygiene"
    case datum = "Datum"
    case model = "Model"
    case verify = "Verify"
    case deliver = "Deliver"

    var id: String { rawValue }

    var systemImage: String {
        switch self {
        case .hygiene: "wand.and.stars"
        case .datum: "globe.americas"
        case .model: "square.3.layers.3d"
        case .verify: "checkmark.shield"
        case .deliver: "square.and.arrow.up"
        }
    }
}

enum VerifySubMode: String, CaseIterable, Identifiable {
    case preview = "Preview"
    case measure = "Measure"
    case qaLOA = "QA / LOA"

    var id: String { rawValue }
}

enum RelatePrimitiveMode: String, CaseIterable, Identifiable {
    case plane = "Plane"
    case cylinder = "Pipe / Conduit"
    case duct = "Duct"

    var id: String { rawValue }
}

enum InspectViewMode: String, CaseIterable, Identifiable {
    case overlay = "IFC + Cloud"
    case ifcPreview = "IFC Preview"
    case mesh = "Mesh"
    case pointCloudOnly = "Cloud"

    var id: String { rawValue }
}

enum RelateInteractionMode: String, CaseIterable, Identifiable {
    case selectEdit = "Select / Edit"
    case createNew = "Create New"
    case autoClassify = "Auto-Classify"

    var id: String { rawValue }
}

public struct ScanViewerView: View {
    @Bindable var viewModel: ScanLibraryViewModel
    let scan: ScanMetadata
    let onOpenUploadQueue: () -> Void

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @State var selectedTool: ViewerToolTab = .hygiene
    @State var verifySubMode: VerifySubMode = .preview
    @State var isQuickRulerActive = false
    @State var didSelectInitialTab = false
    @State var inspectViewMode: InspectViewMode = .overlay
    @State var relateInteractionMode: RelateInteractionMode = .selectEdit
    @State var colorMode: PointColorMode = .rgb
    @State var pointDeviations: [UInt8] = []
    @State var acceptedConstraintIDs: Set<UUID> = []
    @State var pointSize: Float = 5.5
    @State var previewMinConfidence: ConfidenceLevel = .low
    @State var showFloorGrid = true
    @State var showTopologyOverlay = false
    @State var meshDisplayMode: MeshDisplayMode = .shaded
    @State var isShowingResumeCapture = false
    @State var fitTrigger = 0

    // Measure state
    @State var pendingMeasureStart: SIMD3<Float>?
    @State var projectedLabels: [UUID: CGPoint] = [:]

    // Spatial Relationship Selection & Classification state
    @State var relatePrimitiveMode: RelatePrimitiveMode = .plane
    @State var mepCylinderClass: SemanticClass = .conduit
    @State var mepNameInput = ""
    @State var isShowingKeyframeGallery = false
    @State var isShowingCRSSheet = false
    @State var isPickingControlPoint = false
    @State var inspectingBIMElement: BIMEditableElement?
    @State var inspectingIsReadOnly = false
    @State var planarPickMode: PlanarPickMode = .fivePoint
    @State var planarSeedPicks: [SIMD3<Float>] = []
    @State var planarSelection: PlanarSelectionModel?
    @State var planeVisibility = PlaneLayerVisibility()
    @State var useSeededBounds = true
    @State var selectedParentScopeGroupID: UUID?
    @State var selectedSemanticClass: SemanticClass = .wall
    @State var selectedWallPreset: RevitWallAssemblyPreset = .cmu8
    @State var latestCameraEye: SIMD3<Float>?
    @State var groupNameInput = ""
    @State var planarError: String?
    @State var autoClassifyConfig = AutoClassifyConfig()
    @State var autoClassifyProposal: AutoClassifyProposal?
    @State var stagedCandidates: [AutoClassifyCandidate] = []
    @State var isRunningAutoClassify = false
    @State var previewingCandidateID: UUID?
    @State var isMultiSelectMode = false
    @State var multiSelectedTargets: Set<SelectableBIMTarget> = []
    @State var isShowingBulkInspector = false
    @State var isShowingTemplatesSheet = false
    @State var isShowingIFCCatalogSheet = false
    @State var isShowingRefIFCImporter = false
    @State var isShowingHelpSheet = false
    @State var activeActivityReport: ActivityReport?
    @State var customQAToleranceMM: Float?
    @State var exportedLOACSVURL: URL?
    @State var orthoGSDmm: Float = 10.0
    @State var orthoIncludeLinework = true
    @State var lastOrthoPNGURL: URL?
    @State var lastOrthoPGWURL: URL?
    @State var lastOrthoSummary: String?
    @State var isInspectorSidebarVisible = true
    @State var bimFilterCriteria = BIMFilterCriteria()
    @State var isShowingAttributeFilters = false
    @State var pendingDeleteTargets: [SelectableBIMTarget]?
    @State var pendingDeleteTitle = ""

    // Integrity Auto-Cleanup + Crop state
    @State var autoCleanupConfig = AutoCleanupConfig()
    @State var autoCleanupPreview: AutoCleanupReport?
    @State var cropEnabled = false
    @State var cropMinX: Float = -3
    @State var cropMaxX: Float = 3
    @State var cropMinY: Float = -1
    @State var cropMaxY: Float = 3
    @State var cropMinZ: Float = -3
    @State var cropMaxZ: Float = 3
    @State var enableOutlierRemoval = true
    @State var outlierMinNeighbors = 4
    @State var filterConfidence: ConfidenceLevel = .medium

    // Export & Upload state
    @State var selectedFormats: Set<ExportFormat> = [.plyBinary, .las, .ifc, .usdz]
    @State var lastExportResult: ExportResult?
    @State var exportError: String?

    var activeCropBox: BoundingBox3D? {
        guard selectedTool == .hygiene, cropEnabled else { return nil }
        return BoundingBox3D(
            min: SIMD3<Float>(min(cropMinX, cropMaxX - 0.1), min(cropMinY, cropMaxY - 0.1), min(cropMinZ, cropMaxZ - 0.1)),
            max: SIMD3<Float>(max(cropMaxX, cropMinX + 0.1), max(cropMaxY, cropMinY + 0.1), max(cropMaxZ, cropMinZ + 0.1))
        )
    }

    private var isPickingPoint: Bool {
        isPickingControlPoint ||
            isQuickRulerActive ||
            (selectedTool == .verify && verifySubMode == .measure) ||
            (selectedTool == .model && relateInteractionMode == .createNew && (relatePrimitiveMode != .plane || planarSelection == nil))
    }

    private var viewportShowPointCloud: Bool {
        !(selectedTool == .verify && (inspectViewMode == .ifcPreview || inspectViewMode == .mesh))
    }

    private var viewportShowBIMObjects: Bool {
        !(selectedTool == .verify && inspectViewMode == .pointCloudOnly)
    }

    private var viewportMeshDisplayMode: MeshDisplayMode {
        (selectedTool == .verify && inspectViewMode == .mesh) ? meshDisplayMode : .hidden
    }

    public var body: some View {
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
                    isShowingHelpSheet = true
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
            syncCropBounds(from: scan.bounds)
            applyContextAwareLandingTabIfNeeded()
            #if DEBUG
                applyDebugViewerRouteIfPresent()
            #endif
        }
        .onChange(of: scan.id) { _, _ in
            didSelectInitialTab = false
            isQuickRulerActive = false
            applyContextAwareLandingTabIfNeeded()
        }
        .onChange(of: viewModel.activeScanRevision) { _, _ in
            syncCropBounds(from: viewModel.selectedScan?.bounds ?? scan.bounds)
            pendingMeasureStart = nil
            planarSeedPicks = []
            planarSelection = nil
            lastExportResult = nil
        }
        .sheet(isPresented: $isShowingHelpSheet) {
            FieldHelpSheetView(initialTabFilter: selectedTool.rawValue.lowercased())
        }
        .sheet(isPresented: $isShowingIFCCatalogSheet) {
            IFCStandardCatalogBrowserSheet()
        }
        .sheet(item: $activeActivityReport) { report in
            ActivityReportSheet(report: report)
        }
        .sheet(isPresented: $isShowingKeyframeGallery) {
            PosedKeyframeGallerySheet(
                scanID: scan.id,
                keyframes: viewModel.activeKeyframes,
                loadImage: { filename in viewModel.keyframeImage(for: scan.id, filename: filename) }
            )
        }
        .sheet(isPresented: $isShowingCRSSheet) {
            CoordinateSystemSheet(
                spatialReference: viewModel.activeSpatialReference,
                onSave: { updatedCRS in
                    viewModel.updateSpatialReference(updatedCRS)
                },
                onRequestPickControlPoint: { draftCRS in
                    viewModel.updateSpatialReference(draftCRS)
                    isPickingControlPoint = true
                }
            )
        }
        .sheet(item: $inspectingBIMElement) { element in
            let floorY = StructuralIntersectionEngine.finishedFloorElevation(from: viewModel.activeGroups, fallbackMinY: scan.bounds.minY)
            let resolvedProfile = resolveBIMProfile(for: element)
            let qaCounts = resolveQACounts(for: element)
            let config = BIMInspectorConfiguration(
                unitSystem: viewModel.unitSystem,
                isReadOnly: inspectingIsReadOnly,
                qaCounts: qaCounts,
                floorElevationY: floorY,
                jobsite: scan.jobsite
            )
            BIMElementInspectorSheet(
                element: element,
                profile: resolvedProfile,
                config: config,
                onSave: { updatedElement, _, newClass in
                    saveBIMElement(updatedElement, reclassifiedTo: newClass)
                },
                onSwitchToEdit: inspectingIsReadOnly ? {
                    selectedTool = .model
                    relateInteractionMode = .selectEdit
                } : nil
            )
        }
        .sheet(isPresented: $isShowingBulkInspector) {
            BulkBIMElementInspectorSheet(
                items: resolveBulkEditableItems(),
                unitSystem: viewModel.unitSystem,
                activeTemplate: viewModel.activeIFCTemplate,
                onApply: { targets, patch in
                    viewModel.applyBulkBIMPatch(patch, to: targets)
                }
            )
        }
        .sheet(isPresented: $isShowingTemplatesSheet) {
            IFCSchemaTemplateSheet(
                viewModel: viewModel,
                canApplyToCurrentScan: true
            )
        }
        .fileImporter(
            isPresented: $isShowingRefIFCImporter,
            allowedContentTypes: [.data, .item],
            allowsMultipleSelection: false
        ) { result in
            if case let .success(urls) = result, let first = urls.first {
                viewModel.importUnifiedReferenceIFC(from: first)
            }
        }
        .fullScreenCover(isPresented: $isShowingResumeCapture) {
            LiveCaptureView(
                resumeWorldMapData: viewModel.store.loadWorldMapData(for: scan.id),
                onSave: { payload in
                    viewModel.saveCapturedScan(payload: payload)
                }
            )
        }
        .alert(
            pendingDeleteTitle,
            isPresented: Binding(
                get: { pendingDeleteTargets != nil },
                set: { if !$0 { pendingDeleteTargets = nil } }
            )
        ) {
            Button("Remove IFC Objects", role: .destructive) {
                if let toDelete = pendingDeleteTargets {
                    let removeSet = Set(toDelete)
                    viewModel.deleteBIMTargets(toDelete)
                    multiSelectedTargets.subtract(removeSet)
                }
                pendingDeleteTargets = nil
            }
            Button("Cancel", role: .cancel) {
                pendingDeleteTargets = nil
            }
        } message: {
            Text("All \(viewModel.activePoints.count.formatted()) raw scan points will remain intact; only the selected IFC elements and their labels will be removed.")
        }
    }

    private var viewportCanvas: some View {
        ZStack(alignment: .top) {
            MetalPointCloudView(
                points: viewModel.activePoints,
                pointLabels: viewModel.activeLabels,
                pointDeviations: pointDeviations,
                scanRevision: viewModel.activeScanRevision,
                colorMode: colorMode,
                pointSize: pointSize,
                minConfidence: selectedTool == .hygiene ? filterConfidence : previewMinConfidence,
                showFloorGrid: showFloorGrid,
                showPointCloud: viewportShowPointCloud,
                showBIMObjects: viewportShowBIMObjects,
                cropPreviewBox: activeCropBox,
                measurements: viewModel.activeMeasurements,
                pendingMeasurementStart: pendingMeasureStart,
                planarSelection: selectedTool == .model && relateInteractionMode == .createNew ? planarSelection : nil,
                planarSeedPicks: selectedTool == .model && relateInteractionMode == .createNew ? planarSeedPicks : [],
                planeVisibility: planeVisibility,
                previewExtrusionThicknessMeters: selectedSemanticClass == .wall
                    ? selectedWallPreset.nominalThicknessMeters
                    : selectedSemanticClass.defaultExtrusionThicknessMeters,
                previewSemanticClass: selectedSemanticClass,
                previewLocationLine: .finishFaceInterior,
                previewHighlightIndices: activeAutoClassifyPreviewIndices,
                structuralEdges: viewModel.activeEdges,
                structuralCorners: viewModel.activeCorners,
                wallOpenings: viewModel.activeOpenings,
                mepRuns: viewModel.activeMEPRuns,
                penetrations: viewModel.activePenetrations,
                keyframes: viewModel.activeKeyframes,
                controlPoints: viewModel.activeSpatialReference.controlPoints,
                trueNorthAzimuthDegrees: viewModel.activeSpatialReference.mapConversion.trueNorthAzimuthDegrees,
                sceneTopology: viewModel.activeTopology,
                showTopologyOverlay: showTopologyOverlay,
                reconstructedMesh: viewModel.activeMesh,
                meshTextureJPEG: viewModel.activeMeshTextureJPEG,
                meshRevision: viewModel.meshRevision,
                meshDisplayMode: viewportMeshDisplayMode,
                classifiedGroups: viewModel.activeGroups,
                groupIndices: viewModel.activeGroupIndices,
                selectedBIMTarget: viewModel.selectedBIMTarget,
                multiSelectedBIMTargets: selectedTool == .model && relateInteractionMode == .selectEdit && isMultiSelectMode ? multiSelectedTargets : [],
                isPickingPoint: isPickingPoint,
                fitTrigger: fitTrigger,
                onTapPoint: handleViewportTap(_:),
                onTapBIMTarget: { tapped in
                    if selectedTool == .model, relateInteractionMode == .selectEdit, isMultiSelectMode {
                        if let tapped {
                            if multiSelectedTargets.contains(tapped) {
                                multiSelectedTargets.remove(tapped)
                            } else {
                                multiSelectedTargets.insert(tapped)
                            }
                        }
                    } else {
                        viewModel.selectedBIMTarget = tapped
                    }
                },
                onProjectionUpdate: { projectedLabels = $0 },
                onCameraEyeChanged: { latestCameraEye = $0 }
            )

            // Floating 3D-projected measurement pills
            GeometryReader { geo in
                ForEach(viewModel.activeMeasurements) { m in
                    if let pos = projectedLabels[m.id],
                       pos.x >= 0, pos.x <= geo.size.width,
                       pos.y >= 0, pos.y <= geo.size.height {
                        Text(m.formattedDistance(unitSystem: viewModel.unitSystem))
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

            // Top HUD bar
            VStack(spacing: 8) {
                HStack(spacing: 6) {
                    HStack(spacing: 4) {
                        Label("\(viewModel.activePoints.count.formatted())", systemImage: "circle.grid.3x3.fill")
                        if horizontalSizeClass == .regular {
                            Text("•")
                            Text(scan.dimensionsSummary(unitSystem: viewModel.unitSystem))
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
                        isShowingCRSSheet = true
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "globe")
                            Text(viewModel.activeSpatialReference.shortBadge)
                                .lineLimit(1)
                                .minimumScaleFactor(0.75)
                        }
                        .font(.caption2.bold())
                        .padding(.horizontal, 9)
                        .padding(.vertical, 6)
                        .background(
                            viewModel.activeSpatialReference.isAligned
                                ? Color.green.opacity(0.28)
                                : Color(.systemBackground).opacity(0.2),
                            in: Capsule()
                        )
                        .background(.ultraThinMaterial, in: Capsule())
                        .foregroundStyle(viewModel.activeSpatialReference.isAligned ? .green : .primary)
                    }
                    .accessibilityLabel("Open Coordinate Reference System and Datum Alignment")

                    if !viewModel.activeKeyframes.isEmpty {
                        Button {
                            isShowingKeyframeGallery = true
                        } label: {
                            HStack(spacing: 3) {
                                Image(systemName: "camera.viewfinder")
                                Text("\(viewModel.activeKeyframes.count)")
                                    .font(.caption2.bold())
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 6)
                            .background(.ultraThinMaterial, in: Capsule())
                        }
                        .accessibilityLabel("Open posed field photos")
                    }

                    Button {
                        isQuickRulerActive.toggle()
                        if !isQuickRulerActive {
                            pendingMeasureStart = nil
                        }
                    } label: {
                        Image(systemName: "ruler")
                            .font(.caption)
                            .padding(7)
                            .background(isQuickRulerActive ? Color.yellow : Color.clear, in: Circle())
                            .background(.ultraThinMaterial, in: Circle())
                            .foregroundStyle(isQuickRulerActive ? .black : .primary)
                    }
                    .accessibilityLabel("Toggle Quick 3D Ruler")

                    Button {
                        fitTrigger += 1
                    } label: {
                        Image(systemName: "arrow.up.left.and.down.right.magnifyingglass")
                            .font(.caption)
                            .padding(7)
                            .background(.ultraThinMaterial, in: Circle())
                    }
                    .accessibilityLabel("Fit camera to scan")
                }

                if isPickingControlPoint {
                    HStack(spacing: 8) {
                        Label("Control Point: Tap benchmark / grid point in 3D", systemImage: "scope")
                            .font(.caption.bold())
                        Button("Cancel") {
                            isPickingControlPoint = false
                            isShowingCRSSheet = true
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
                } else if isQuickRulerActive || (selectedTool == .verify && verifySubMode == .measure) {
                    HStack(spacing: 8) {
                        Text(pendingMeasureStart == nil ? "Ruler: Tap 1st point" : "Ruler: Tap 2nd point")
                            .font(.caption.bold())
                        if isQuickRulerActive {
                            Button("Done") {
                                isQuickRulerActive = false
                                pendingMeasureStart = nil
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
                } else if selectedTool == .model, relateInteractionMode == .createNew, planarSelection == nil {
                    Text(
                        relatePrimitiveMode == .plane
                            ? "Plane (\(planarPickMode.shortTitle)): Tap point \(planarSeedPicks.count + 1) of \(planarPickMode.rawValue)"
                            : "\(relatePrimitiveMode.rawValue): Tap point \(planarSeedPicks.count + 1) (min 3)"
                    )
                    .font(.caption.bold())
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(.cyan.opacity(0.92), in: Capsule())
                    .foregroundStyle(.black)
                } else if let target = viewModel.selectedBIMTarget, let element = resolveSelectedElement(target) {
                    let profile = resolveBIMProfile(for: element)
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
                            openBIMInspector(for: element, readOnly: selectedTool == .verify)
                        } label: {
                            Text(selectedTool == .verify ? "IFC Data" : "Edit IFC")
                                .font(.caption2.bold())
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Color.accentColor, in: Capsule())
                                .foregroundStyle(.white)
                        }
                        Button {
                            viewModel.selectedBIMTarget = nil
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
            hygieneTabControls
        case .datum:
            datumTabControls
        case .model:
            planarSelectionControls
        case .verify:
            verifyTabControls
        case .deliver:
            deliverTabControls
        }
    }

    var activeAutoClassifyPreviewIndices: [Int] {
        guard selectedTool == .model,
              relateInteractionMode == .autoClassify,
              let id = previewingCandidateID,
              let cand = stagedCandidates.first(where: { $0.id == id }) else {
            return []
        }
        return cand.highlightPointIndices
    }

    func topologyLegendDot(color: Color, label: String) -> some View {
        HStack(spacing: 3) {
            Circle()
                .fill(color)
                .frame(width: 7, height: 7)
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }

    func axisSlider(label: String, value: Binding<Float>, range: ClosedRange<Float>) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(label)
                Spacer()
                Text(String(format: "%.2f m", value.wrappedValue))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            .font(.caption)
            Slider(value: value, in: range)
        }
    }

    private func syncCropBounds(from b: BoundingBox3D) {
        cropMinX = b.minX
        cropMaxX = b.maxX
        cropMinY = b.minY
        cropMaxY = b.maxY
        cropMinZ = b.minZ
        cropMaxZ = b.maxZ
    }

    private func handleViewportTap(_ point: SIMD3<Float>) {
        if isPickingControlPoint {
            viewModel.appendControlPoint(at: point)
            isPickingControlPoint = false
            isShowingCRSSheet = true
            return
        }
        if isQuickRulerActive || (selectedTool == .verify && verifySubMode == .measure) {
            if let start = pendingMeasureStart {
                viewModel.addMeasurement(start: start, end: point)
                pendingMeasureStart = nil
            } else {
                pendingMeasureStart = point
            }
        } else if selectedTool == .model {
            if relatePrimitiveMode == .plane, planarSelection == nil {
                planarError = nil
                planarSeedPicks.append(point)
                if planarSeedPicks.count == planarPickMode.rawValue {
                    fitPlanarSelection(from: planarSeedPicks)
                }
            } else if relatePrimitiveMode != .plane {
                planarError = nil
                planarSeedPicks.append(point)
            }
        }
    }

    func fitActiveMEPRun() {
        let floorY = StructuralIntersectionEngine.finishedFloorElevation(from: viewModel.activeGroups, fallbackMinY: scan.bounds.minY)
        do {
            let run: MEPRunPrimitive3D = if relatePrimitiveMode == .cylinder {
                try MEPPrimitiveEngine.fitCylinder(
                    pickedPoints: planarSeedPicks,
                    in: viewModel.activePoints,
                    semanticClass: mepCylinderClass,
                    name: mepNameInput,
                    floorElevationY: floorY
                )
            } else {
                try MEPPrimitiveEngine.fitRectangularDuct(
                    pickedPoints: planarSeedPicks,
                    in: viewModel.activePoints,
                    name: mepNameInput,
                    floorElevationY: floorY
                )
            }
            viewModel.saveMEPRun(run)
            mepNameInput = ""
            planarSeedPicks = []
            planarError = nil
        } catch {
            planarError = error.localizedDescription
        }
    }

    func fitPlanarSelection(from seeds: [SIMD3<Float>]) {
        do {
            var fitted = try SpatialRelationshipEngine.fitPlane(
                pickedPoints: seeds,
                mode: planarPickMode,
                in: viewModel.activePoints,
                useSeededBounds: useSeededBounds
            )
            SpatialRelationshipEngine.orientPlanarSelection(
                &fitted,
                in: viewModel.activePoints,
                viewerPosition: latestCameraEye
            )
            SpatialRelationshipEngine.applyTopologyContext(
                for: &fitted,
                topology: viewModel.activeTopology,
                in: viewModel.activePoints,
                snapBounds: useSeededBounds
            )
            fitted.parentScopeBounds = resolvedParentBounds()
            planarSelection = fitted
            selectedSemanticClass = fitted.suggestedClass
            planarError = nil
        } catch {
            planarError = error.localizedDescription
            planarSeedPicks = []
            planarSelection = nil
        }
    }

    func updatePlanar(recomputeBounds: Bool = false, mutate: (inout PlanarSelectionModel) -> Void) {
        guard var current = planarSelection else { return }
        mutate(&current)
        if recomputeBounds {
            SpatialRelationshipEngine.computeAutomaticPlanarLimits(for: &current, in: viewModel.activePoints)
        }
        SpatialRelationshipEngine.evaluateMembership(for: &current, in: viewModel.activePoints)
        planarSelection = current
    }

    func resolvedParentBounds() -> BoundingBox3D {
        if let groupID = selectedParentScopeGroupID,
           let group = viewModel.activeGroups.first(where: { $0.id == groupID }),
           let bounds = group.bounds {
            return bounds
        }
        return activeCropBox ?? scan.bounds
    }

    /// Convenience helper to immediately preview 3/5/7-pt wall selection on the back wall of the current room.
    func pickDemoWallSeeds() {
        let highConf = viewModel.activePoints.filter { $0.confidence >= 2 }
        let samplePool = highConf.isEmpty ? viewModel.activePoints : highConf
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
        let needed = Array(baseSeeds.prefix(planarPickMode.rawValue))
        planarSeedPicks = needed
        fitPlanarSelection(from: needed)
    }

    func resolveSelectedElement(_ target: SelectableBIMTarget) -> BIMEditableElement? {
        switch target {
        case let .group(id):
            viewModel.activeGroups.first { $0.id == id }.map { .group($0) }
        case let .opening(id):
            viewModel.activeOpenings.first { $0.id == id }.map { .opening($0) }
        case let .mepRun(id):
            viewModel.activeMEPRuns.first { $0.id == id }.map { .mepRun($0) }
        case let .penetration(id):
            viewModel.activePenetrations.first { $0.id == id }.map { .penetration($0) }
        }
    }

    func resolveBIMProfile(for element: BIMEditableElement) -> IFCBIMProfile {
        let floorY = StructuralIntersectionEngine.finishedFloorElevation(from: viewModel.activeGroups, fallbackMinY: scan.bounds.minY)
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

    func resolveQACounts(for element: BIMEditableElement) -> (openings: Int, penetrations: Int, edges: Int) {
        guard case let .group(group) = element else { return (0, 0, 0) }
        return (
            openings: viewModel.hostedOpenings(for: group).count,
            penetrations: viewModel.hostedPenetrations(for: group).count,
            edges: viewModel.activeEdges.filter { $0.groupAName == group.name || $0.groupBName == group.name }.count
        )
    }

    func openBIMInspector(for element: BIMEditableElement, readOnly: Bool) {
        inspectingIsReadOnly = readOnly
        if case let .group(g) = element, let hydrated = viewModel.ensureBIMProfile(for: g.id) {
            inspectingBIMElement = .group(hydrated)
        } else {
            inspectingBIMElement = element
        }
    }

    func saveBIMElement(_ element: BIMEditableElement, reclassifiedTo newClass: SemanticClass?) {
        switch element {
        case let .group(g):
            viewModel.updateGroup(g)
            if let newClass {
                viewModel.reclassifyGroup(id: g.id, to: newClass)
            }
        case let .opening(o):
            viewModel.updateOpening(o)
        case let .mepRun(r):
            viewModel.updateMEPRun(r)
        case let .penetration(p):
            viewModel.updatePenetration(p)
        }
    }

    @ViewBuilder
    func unifiedBIMObjectList(isReadOnly: Bool) -> some View {
        let total = viewModel.activeGroups.count + viewModel.activeOpenings.count + viewModel.activeMEPRuns.count + viewModel.activePenetrations.count
        if total == 0 {
            Text("No classified IFC objects yet. Switch to Relate → Create New to classify walls, floors, openings, or MEP runs.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.vertical, 4)
        } else {
            let allItems = allBulkEditableBIMItems()
            let facets = BIMFilterEngine.extractFacets(from: allItems)
            let filteredItems = isReadOnly ? allItems : BIMFilterEngine.filter(allItems, criteria: bimFilterCriteria)

            Divider()
            HStack {
                Text(isReadOnly ? "Exportable IFC Objects (\(total))" : "Showing \(filteredItems.count) of \(allItems.count) IFC Objects")
                    .font(.caption.bold())
                    .foregroundStyle(.secondary)
                Spacer()
                if !isReadOnly {
                    if bimFilterCriteria.isActive {
                        Button("Reset") {
                            bimFilterCriteria.reset()
                        }
                        .font(.caption2.bold())
                        .buttonStyle(.borderless)
                    }
                    Button {
                        isMultiSelectMode.toggle()
                        if !isMultiSelectMode {
                            multiSelectedTargets.removeAll()
                        } else if let current = viewModel.selectedBIMTarget {
                            multiSelectedTargets.insert(current)
                        }
                    } label: {
                        Label(isMultiSelectMode ? "Done" : "Select Multiple", systemImage: isMultiSelectMode ? "checkmark.circle.fill" : "checklist")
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
                        isReadOnly: isReadOnly,
                        onDelete: {
                            viewModel.deleteBIMTargets([item.target])
                            multiSelectedTargets.remove(item.target)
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
                TextField("Search name, type, level, fire rating, material…", text: $bimFilterCriteria.searchText)
                    .font(.caption)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                if !bimFilterCriteria.searchText.isEmpty {
                    Button {
                        bimFilterCriteria.searchText = ""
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

            // Multi-select IFC Object Type chips + Readiness quick chips
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(facets.presentClasses) { entry in
                        let cls = entry.value
                        let isOn = bimFilterCriteria.selectedClasses.contains(cls)
                        Button {
                            if isOn {
                                bimFilterCriteria.selectedClasses.remove(cls)
                            } else {
                                bimFilterCriteria.selectedClasses.insert(cls)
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
                        let isOn = bimFilterCriteria.readiness == mode
                        let chipColor: Color = mode == .missingData ? .orange : .green
                        Button {
                            bimFilterCriteria.readiness = isOn ? .all : mode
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

            DisclosureGroup(isExpanded: $isShowingAttributeFilters) {
                VStack(alignment: .leading, spacing: 6) {
                    enumFilterMenu(
                        label: "Creation Scope",
                        current: bimFilterCriteria.categoryScope.rawValue,
                        isActive: bimFilterCriteria.categoryScope != .all
                    ) {
                        ForEach(BIMElementCategoryScope.allCases) { scope in
                            Button(scope.rawValue) { bimFilterCriteria.categoryScope = scope }
                        }
                    }

                    enumFilterMenu(
                        label: "BIM Data Status",
                        current: bimFilterCriteria.readiness.rawValue,
                        isActive: bimFilterCriteria.readiness != .all
                    ) {
                        ForEach(BIMReadinessFilter.allCases) { status in
                            Button(status.rawValue) { bimFilterCriteria.readiness = status }
                        }
                    }

                    optionalFacetMenu(
                        label: "Authoring Intent",
                        selected: Binding(
                            get: { bimFilterCriteria.authoringIntent?.rawValue },
                            set: { val in bimFilterCriteria.authoringIntent = val.flatMap(APSAuthoringIntent.init(rawValue:)) }
                        ),
                        options: facets.intents.map { ($0.value.rawValue, $0.count) }
                    )

                    optionalFacetMenu(
                        label: "Lifecycle Status",
                        selected: Binding(
                            get: { bimFilterCriteria.lifecycleStatus?.rawValue },
                            set: { val in bimFilterCriteria.lifecycleStatus = val.flatMap(IFCElementStatus.init(rawValue:)) }
                        ),
                        options: facets.lifecycleStatuses.map { ($0.value.rawValue, $0.count) }
                    )

                    optionalFacetMenu(label: "Level / Storey", selected: $bimFilterCriteria.storey, options: facets.storeys.map { ($0.value, $0.count) })
                    optionalFacetMenu(label: "Zone / Room", selected: $bimFilterCriteria.zone, options: facets.zones.map { ($0.value, $0.count) })
                    optionalFacetMenu(label: "ObjectType", selected: $bimFilterCriteria.objectType, options: facets.objectTypes.map { ($0.value, $0.count) })
                    optionalFacetMenu(label: "Fire Rating", selected: $bimFilterCriteria.fireRating, options: facets.fireRatings.map { ($0.value, $0.count) })
                    optionalFacetMenu(label: "Material / System", selected: $bimFilterCriteria.materialOrSystem, options: facets.materialsAndSystems.map { ($0.value, $0.count) })
                    optionalFacetMenu(label: "Missing BIM Field", selected: $bimFilterCriteria.missingFieldName, options: facets.missingFields.map { ($0.value, $0.count) })
                }
                .padding(.top, 6)
            } label: {
                HStack(spacing: 6) {
                    Label("More Attribute Filters", systemImage: "line.3.horizontal.decrease.circle")
                        .font(.caption.bold())
                    if bimFilterCriteria.activeFilterCount > 0 {
                        Text("\(bimFilterCriteria.activeFilterCount)")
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
        let unselectedOthers = Array(allTargetsSet.subtracting(multiSelectedTargets))

        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Button {
                    isMultiSelectMode = true
                    multiSelectedTargets = Set(filteredTargets)
                } label: {
                    Label("Select All Shown (\(filteredItems.count))", systemImage: "checkmark.square")
                        .font(.caption2.bold())
                }
                .buttonStyle(.bordered)
                .controlSize(.mini)
                .disabled(filteredItems.isEmpty)

                Menu {
                    Button("Select All Shown (\(filteredItems.count))") {
                        isMultiSelectMode = true
                        multiSelectedTargets = Set(filteredTargets)
                    }
                    .disabled(filteredItems.isEmpty)

                    Button("Select Inverse (\(unselectedOthers.count))") {
                        isMultiSelectMode = true
                        multiSelectedTargets = Set(unselectedOthers)
                    }
                    .disabled(allItems.isEmpty)

                    if !multiSelectedTargets.isEmpty {
                        Divider()
                        Button("Bulk Edit Selected (\(multiSelectedTargets.count))") {
                            isShowingBulkInspector = true
                        }
                        Button("Delete Selected IFC Objects (\(multiSelectedTargets.count)) — Keep Points", role: .destructive) {
                            pendingDeleteTitle = "Delete \(multiSelectedTargets.count) IFC Object\(multiSelectedTargets.count == 1 ? "" : "s")?"
                            pendingDeleteTargets = Array(multiSelectedTargets)
                        }
                        if !unselectedOthers.isEmpty {
                            Button("Keep Only Selected (Delete \(unselectedOthers.count) Others) — Keep Points", role: .destructive) {
                                pendingDeleteTitle = "Keep Only Selected & Delete \(unselectedOthers.count) Other IFC Object\(unselectedOthers.count == 1 ? "" : "s")?"
                                pendingDeleteTargets = unselectedOthers
                            }
                        }
                    }

                    Divider()
                    Button("Clear All IFC Objects (\(allItems.count)) — Keep Points", role: .destructive) {
                        pendingDeleteTitle = "Clear All \(allItems.count) IFC Objects?"
                        pendingDeleteTargets = Array(allTargetsSet)
                    }
                    .disabled(allItems.isEmpty)
                } label: {
                    Label("Curate ▾", systemImage: "slider.horizontal.2.square.on.square")
                        .font(.caption2.bold())
                }
                .buttonStyle(.bordered)
                .controlSize(.mini)

                if !multiSelectedTargets.isEmpty {
                    Spacer()
                    Button("Clear") {
                        multiSelectedTargets.removeAll()
                    }
                    .font(.caption2.bold())
                    .buttonStyle(.borderless)
                }
            }

            if isMultiSelectMode, !multiSelectedTargets.isEmpty {
                HStack(spacing: 8) {
                    Button {
                        isShowingBulkInspector = true
                    } label: {
                        Label("Bulk Edit (\(multiSelectedTargets.count))", systemImage: "square.and.pencil")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)

                    Button(role: .destructive) {
                        pendingDeleteTitle = "Delete \(multiSelectedTargets.count) IFC Object\(multiSelectedTargets.count == 1 ? "" : "s")?"
                        pendingDeleteTargets = Array(multiSelectedTargets)
                    } label: {
                        Label("Delete (\(multiSelectedTargets.count))", systemImage: "trash")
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
        isReadOnly: Bool,
        onDelete: (() -> Void)?
    ) -> some View {
        let isMultiSelected = !isReadOnly && isMultiSelectMode && multiSelectedTargets.contains(target)
        let isSelected = isMultiSelected || (!isMultiSelectMode && viewModel.selectedBIMTarget == target)
        let profile = resolveBIMProfile(for: element)
        let isReady = profile.apsReadiness.infillStatus == .fieldVerifiedReady
        let missingHints = profile.missingDataHints(for: element.semanticClass)
        let hintSummary = missingHints.prefix(2).map(\.fieldName).joined(separator: ", ")

        return HStack(spacing: 8) {
            if !isReadOnly, isMultiSelectMode {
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
            if !isMultiSelectMode {
                Button {
                    viewModel.selectedBIMTarget = target
                    openBIMInspector(for: element, readOnly: isReadOnly)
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
                    Button(role: .destructive) {
                        onDelete()
                    } label: {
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
            if !isReadOnly, isMultiSelectMode {
                if multiSelectedTargets.contains(target) {
                    multiSelectedTargets.remove(target)
                } else {
                    multiSelectedTargets.insert(target)
                }
            } else {
                viewModel.selectedBIMTarget = isSelected ? nil : target
            }
        }
    }

    func allBulkEditableBIMItems() -> [BulkEditableBIMItem] {
        allEditableBIMTargets().map { target, element in
            BulkEditableBIMItem(target: target, element: element, profile: resolveBIMProfile(for: element))
        }
    }

    func allEditableBIMTargets() -> [(SelectableBIMTarget, BIMEditableElement)] {
        var list: [(SelectableBIMTarget, BIMEditableElement)] = []
        for g in viewModel.activeGroups { list.append((.group(g.id), .group(g))) }
        for o in viewModel.activeOpenings { list.append((.opening(o.id), .opening(o))) }
        for r in viewModel.activeMEPRuns { list.append((.mepRun(r.id), .mepRun(r))) }
        for p in viewModel.activePenetrations { list.append((.penetration(p.id), .penetration(p))) }
        return list
    }

    func resolveBulkEditableItems() -> [BulkEditableBIMItem] {
        allEditableBIMTargets().compactMap { target, element in
            guard multiSelectedTargets.contains(target) else { return nil }
            return BulkEditableBIMItem(target: target, element: element, profile: resolveBIMProfile(for: element))
        }
    }

    func selectedElementCard(_ element: BIMEditableElement, isReadOnly: Bool) -> some View {
        let profile = resolveBIMProfile(for: element)
        let isReady = profile.apsReadiness.infillStatus == .fieldVerifiedReady
        let missingHints = profile.missingDataHints(for: element.semanticClass)
        let hintCount = missingHints.count

        return VStack(alignment: .leading, spacing: 6) {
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
                    openBIMInspector(for: element, readOnly: isReadOnly)
                } label: {
                    Label(isReadOnly ? "Inspect Full IFC Data" : "Edit IFC & APS Data", systemImage: isReadOnly ? "doc.text.magnifyingglass" : "slider.horizontal.3")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)

                if isReadOnly {
                    Button("Edit") {
                        selectedTool = .model
                        relateInteractionMode = .selectEdit
                    }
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

    private var iPadKeyboardShortcuts: some View {
        Group {
            Button("") { selectedTool = .hygiene }.keyboardShortcut("1", modifiers: .command)
            Button("") { selectedTool = .datum }.keyboardShortcut("2", modifiers: .command)
            Button("") { selectedTool = .model }.keyboardShortcut("3", modifiers: .command)
            Button("") { selectedTool = .verify }.keyboardShortcut("4", modifiers: .command)
            Button("") { selectedTool = .deliver }.keyboardShortcut("5", modifiers: .command)
            Button("") { fitTrigger += 1 }.keyboardShortcut("f", modifiers: .command)
            Button("") { isShowingTemplatesSheet = true }.keyboardShortcut("t", modifiers: .command)
        }
        .frame(width: 0, height: 0)
        .opacity(0)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    func exportSingle(format: ExportFormat) {
        do {
            exportError = nil
            let meta = viewModel.selectedScan ?? scan
            if format == .ifc || format == .step {
                let context = BIMExportContext(
                    metadata: meta,
                    groups: viewModel.activeGroups,
                    openings: viewModel.activeOpenings,
                    mepRuns: viewModel.activeMEPRuns,
                    penetrations: viewModel.activePenetrations,
                    qaReport: viewModel.activeQAReport
                )
                lastExportResult = try PointCloudExportService.exportBIM(context: context, format: format)
            } else if format == .obj || format == .usdz, let mesh = viewModel.activeMesh, !mesh.isEmpty {
                lastExportResult = try PointCloudExportService.exportWithMesh(
                    points: viewModel.activePoints,
                    metadata: meta,
                    format: format,
                    meshPayload: MeshExportPayload(mesh: mesh, textureJPEGData: viewModel.activeMeshTextureJPEG)
                )
            } else {
                lastExportResult = try PointCloudExportService.export(
                    points: viewModel.activePoints,
                    labels: viewModel.activeLabels,
                    metadata: meta,
                    format: format
                )
            }
        } catch {
            exportError = error.localizedDescription
        }
    }

    func applyContextAwareLandingTabIfNeeded() {
        guard !didSelectInitialTab else { return }
        didSelectInitialTab = true
        let hasIFCObjects = !viewModel.activeGroups.isEmpty ||
            !viewModel.activeMEPRuns.isEmpty ||
            !viewModel.activeOpenings.isEmpty ||
            !viewModel.activePenetrations.isEmpty
        selectedTool = hasIFCObjects ? .verify : .hygiene
    }

    #if DEBUG
        func applyDebugViewerRouteIfPresent() {
            let args = ProcessInfo.processInfo.arguments
            guard let idx = args.firstIndex(of: "-docRoute"), idx + 1 < args.count else { return }
            switch args[idx + 1] {
            case "hygiene":
                selectedTool = .hygiene
            case "datum":
                selectedTool = .datum
            case "model":
                selectedTool = .model
                relateInteractionMode = .selectEdit
                let rep = viewModel.analyzeIFCConstraints()
                acceptedConstraintIDs = Set(rep.proposals.filter(\.defaultAccepted).map(\.id))
            case "model_create":
                selectedTool = .model
                relateInteractionMode = .createNew
            case "model_auto":
                selectedTool = .model
                relateInteractionMode = .autoClassify
            case "verify_preview":
                selectedTool = .verify
                verifySubMode = .preview
            case "verify_measure":
                selectedTool = .verify
                verifySubMode = .measure
            case "verify_qa":
                selectedTool = .verify
                verifySubMode = .qaLOA
            case "deliver":
                selectedTool = .deliver
            case "sheet_crs":
                selectedTool = .datum
                isShowingCRSSheet = true
            default:
                break
            }
        }
    #endif
}
