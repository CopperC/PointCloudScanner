import SwiftUI
import UniformTypeIdentifiers

public struct RootNavigationView: View {
    @AppStorage(AppAppearanceTheme.storageKey) private var themeRaw = AppAppearanceTheme.systemAuto.rawValue
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.colorScheme) private var colorScheme
    @Bindable var viewModel: ScanLibraryViewModel
    @State private var isShowingCapture = false
    @State private var isShowingImporter = false
    @State private var isShowingIFCTemplateImporter = false
    @State private var isShowingTemplatesSheet = false
    @State private var isShowingUploadQueue = false
    @State private var compactNavigationPath: [UUID] = []

    public init(viewModel: ScanLibraryViewModel) {
        self.viewModel = viewModel
    }

    private var activeTheme: AppAppearanceTheme {
        AppAppearanceTheme(rawValue: themeRaw) ?? .systemAuto
    }

    private var tokens: SonosThemeTokens {
        activeTheme.tokens(for: colorScheme)
    }

    public var body: some View {
        navigationShell
            .background(tokens.pageBackground)
            .onChange(of: viewModel.selectedScanID) { _, newID in
                syncCompactNavigation(for: newID)
            }
            .fullScreenCover(isPresented: $isShowingCapture) {
                LiveCaptureView(
                    onSave: { payload in
                        Task { await viewModel.saveCapturedScanAsync(payload: payload) }
                    },
                    onSaveAsync: { payload in
                        await viewModel.saveCapturedScanAsync(payload: payload)
                    },
                    onAppendMEPAsync: { payload in
                        await viewModel.activeDocument?.appendRelocalizedLiDARPass(payload: payload)
                    }
                )
            }
            .sheet(isPresented: $isShowingUploadQueue) {
                UploadQueueSheetView(uploadQueue: viewModel.uploadQueue)
            }
            .sheet(isPresented: $isShowingTemplatesSheet) {
                IFCSchemaTemplateSheet(
                    templateCatalog: viewModel.templateCatalog,
                    onApplyToActiveScan: viewModel.activeDocument == nil ? nil : { updated, overwrite in
                        viewModel.activeDocument?.bim.applyIFCTemplate(updated, overwriteExisting: overwrite)
                    }
                )
            }
            .fileImporter(
                isPresented: $isShowingImporter,
                allowedContentTypes: Self.pointCloudContentTypes,
                allowsMultipleSelection: false,
                onCompletion: handlePointCloudImport
            )
            .fileImporter(
                isPresented: $isShowingIFCTemplateImporter,
                allowedContentTypes: Self.ifcTemplateContentTypes,
                allowsMultipleSelection: false,
                onCompletion: handleIFCTemplateImport
            )
            .alert("Error", isPresented: errorAlertBinding) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(viewModel.errorMessage ?? "")
            }
        #if DEBUG
            .onAppear {
                applyDebugDocRouteIfPresent()
            }
        #endif
    }

    private static let pointCloudContentTypes: [UTType] = [
        .plainText,
        .commaSeparatedText,
        .data,
        UTType(filenameExtension: "las") ?? .data,
        UTType(filenameExtension: "e57") ?? .data,
        UTType(filenameExtension: "pts") ?? .plainText,
        UTType(filenameExtension: "rcp") ?? .data,
        UTType(filenameExtension: "rcs") ?? .data,
        UTType(filenameExtension: "ply") ?? .data,
        UTType(filenameExtension: "xyz") ?? .plainText,
    ]

    private static let ifcTemplateContentTypes: [UTType] = [
        UTType(filenameExtension: "ifc") ?? .data,
        .data,
    ]

    private var errorAlertBinding: Binding<Bool> {
        Binding(
            get: { viewModel.errorMessage != nil },
            set: { if !$0 { viewModel.errorMessage = nil } }
        )
    }

    @ViewBuilder
    private var navigationShell: some View {
        if horizontalSizeClass == .regular {
            regularSplitLayout
        } else {
            compactStackLayout
        }
    }

    private func syncCompactNavigation(for newID: UUID?) {
        guard horizontalSizeClass != .regular else { return }
        if let newID {
            if compactNavigationPath.last != newID {
                compactNavigationPath = [newID]
            }
        } else if !compactNavigationPath.isEmpty {
            compactNavigationPath.removeAll()
        }
    }

    private func handlePointCloudImport(_ result: Result<[URL], Error>) {
        if case let .success(urls) = result, let url = urls.first {
            viewModel.importExternalFile(from: url)
        }
    }

    private func handleIFCTemplateImport(_ result: Result<[URL], Error>) {
        if case let .success(urls) = result,
           let url = urls.first,
           viewModel.templateCatalog.importTemplate(from: url) != nil {
            isShowingTemplatesSheet = true
        }
    }

    private var regularSplitLayout: some View {
        NavigationSplitView {
            workbenchScrollContent(isCompact: false)
                .toolbar { workbenchToolbarItems }
                .toolbarBackground(tokens.pageBackground, for: .navigationBar)
                .navigationBarTitleDisplayMode(.inline)
        } detail: {
            if let doc = viewModel.activeDocument {
                viewerView(for: doc)
            } else {
                emptyDetailView
            }
        }
    }

    private var compactStackLayout: some View {
        NavigationStack(path: $compactNavigationPath) {
            workbenchScrollContent(isCompact: true)
                .toolbar { workbenchToolbarItems }
                .toolbarBackground(tokens.pageBackground, for: .navigationBar)
                .navigationBarTitleDisplayMode(.inline)
                .navigationDestination(for: UUID.self) { scanID in
                    if let doc = viewModel.activeDocument, doc.id == scanID {
                        viewerView(for: doc)
                    } else {
                        ZStack {
                            tokens.pageBackground.ignoresSafeArea()
                            ProgressView()
                                .tint(tokens.accent)
                        }
                        .onAppear {
                            viewModel.selectScan(id: scanID)
                        }
                    }
                }
        }
    }

    private func viewerView(for doc: ScanDocumentSession) -> some View {
        ScanViewerView(
            document: doc,
            uploadQueue: viewModel.uploadQueue,
            unitSystem: $viewModel.unitSystem,
            onSaveResumedCapture: { payload in
                Task { await viewModel.saveCapturedScanAsync(payload: payload) }
            },
            onOpenUploadQueue: { isShowingUploadQueue = true }
        )
    }

    private var emptyDetailView: some View {
        ZStack {
            tokens.pageBackground.ignoresSafeArea()
            VStack(spacing: 14) {
                Image(systemName: "cube.transparent")
                    .font(.system(size: 40, weight: .ultraLight))
                    .foregroundStyle(tokens.secondaryInk)
                Text("Select a Capture")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(tokens.primaryInk)
                Text("Choose a saved capture from the Workbench or start a new LiDAR · RoomPlan scan.")
                    .font(.system(size: 14))
                    .foregroundStyle(tokens.secondaryInk)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 320)
            }
            .padding(24)
        }
    }

    private func workbenchScrollContent(isCompact: Bool) -> some View {
        let activeBarScan = viewModel.scans.first(where: { $0.id == viewModel.selectedScanID }) ?? viewModel.scans.first
        return ScrollView {
            LazyVStack(alignment: .leading, spacing: 20) {
                Text("Workbench")
                    .font(.system(size: 32, weight: .bold))
                    .tracking(-0.6)
                    .foregroundStyle(tokens.primaryInk)
                    .padding(.top, 4)

                LazyVGrid(
                    columns: [
                        GridItem(.flexible(), spacing: 12),
                        GridItem(.flexible(), spacing: 12),
                    ],
                    spacing: 12
                ) {
                    SonosActionTileCard(
                        icon: "viewfinder",
                        title: "Scan Space",
                        subtitle: "LiDAR · RoomPlan",
                        tokens: tokens
                    ) {
                        isShowingCapture = true
                    }

                    SonosActionTileCard(
                        icon: "cube.transparent",
                        title: "Import Cloud",
                        subtitle: "LAS, E57, RCP, PLY",
                        tokens: tokens
                    ) {
                        isShowingImporter = true
                    }
                }

                SonosKeyValueRow(
                    label: "IFC Schema Templates",
                    value: viewModel.templateCatalog.activeTemplate?.name ?? "\(viewModel.templateCatalog.templates.count) Saved",
                    showChevron: true,
                    tokens: tokens
                ) {
                    isShowingTemplatesSheet = true
                }
                .sonosCard(tokens: tokens, padding: 14, cornerRadius: 14)

                VStack(alignment: .leading, spacing: 10) {
                    SonosSectionHeader(
                        title: "Saved Captures",
                        count: viewModel.scans.count,
                        tokens: tokens
                    )

                    if viewModel.scans.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("No captures yet")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(tokens.primaryInk)
                            Text("Scan a room with LiDAR or import a LAS, E57, RCP, or PLY file to start authoring IFC data.")
                                .font(.system(size: 13))
                                .foregroundStyle(tokens.secondaryInk)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .sonosCard(tokens: tokens, padding: 16, cornerRadius: 14)
                    } else {
                        VStack(spacing: 0) {
                            ForEach(Array(viewModel.scans.enumerated()), id: \.element.id) { index, scan in
                                let isSelected = !isCompact && viewModel.selectedScanID == scan.id
                                Button {
                                    viewModel.selectScan(id: scan.id)
                                    if isCompact {
                                        compactNavigationPath = [scan.id]
                                    }
                                } label: {
                                    ScanRowView(
                                        scan: scan,
                                        unitSystem: viewModel.unitSystem,
                                        thumbnail: viewModel.thumbnailImage(for: scan.id),
                                        isSelected: isSelected,
                                        tokens: tokens
                                    )
                                }
                                .buttonStyle(.plain)
                                .hoverEffect(.highlight)
                                .contextMenu {
                                    Button(role: .destructive) {
                                        viewModel.deleteScan(id: scan.id)
                                    } label: {
                                        Label("Delete Capture", systemImage: "trash")
                                    }
                                }

                                if index < viewModel.scans.count - 1 {
                                    Rectangle()
                                        .fill(tokens.hairline)
                                        .frame(height: 1)
                                        .padding(.leading, 72)
                                }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, activeBarScan == nil ? 24 : 92)
        }
        .background(tokens.pageBackground)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if let barScan = activeBarScan {
                let stage = CapturePipelineStage.classify(metadata: barScan)
                let dotColor: Color = barScan.spatialReference.isAligned
                    ? FieldPalette.laserEmerald
                    : (barScan.captureQuality?.isTexturedMeshEligible == false ? FieldPalette.safetyVermilion : tokens.accent)
                SonosFloatingActiveBar(
                    title: barScan.name,
                    metric: "\(stage.shortBadge) · \(barScan.editedPointCount.formatted()) pts",
                    statusColor: dotColor,
                    tokens: tokens
                ) {
                    viewModel.selectScan(id: barScan.id)
                    if isCompact {
                        compactNavigationPath = [barScan.id]
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 10)
            }
        }
    }

    @ToolbarContentBuilder
    private var workbenchToolbarItems: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Button {
                isShowingUploadQueue = true
            } label: {
                ZStack(alignment: .topTrailing) {
                    if viewModel.isSavingCapture || viewModel.uploadQueue.activeCount > 0 {
                        ProgressView()
                            .scaleEffect(0.72)
                    } else {
                        Image(systemName: "icloud.and.arrow.up")
                            .font(.system(size: 16, weight: .regular))
                            .foregroundStyle(tokens.primaryInk)
                    }
                    if !viewModel.uploadQueue.jobs.isEmpty {
                        Circle()
                            .fill(tokens.accent)
                            .frame(width: 7, height: 7)
                            .offset(x: 4, y: -3)
                    }
                }
                .frame(minWidth: 36, minHeight: 36)
            }
            .accessibilityLabel("Upload Queue")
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
                        viewModel.unitSystem = .imperial
                    } label: {
                        Label("Imperial (ft / in)", systemImage: viewModel.unitSystem == .imperial ? "checkmark" : "ruler")
                    }
                    Button {
                        viewModel.unitSystem = .metric
                    } label: {
                        Label("Metric (m / mm)", systemImage: viewModel.unitSystem == .metric ? "checkmark" : "ruler")
                    }
                }
            } label: {
                Image(systemName: activeTheme.systemImage)
                    .font(.system(size: 16, weight: .regular))
                    .foregroundStyle(tokens.primaryInk)
                    .frame(minWidth: 36, minHeight: 36)
            }
            .accessibilityLabel("Appearance and Units")
        }

        ToolbarItem(placement: .primaryAction) {
            Menu {
                Button {
                    isShowingCapture = true
                } label: {
                    Label("New Live Scan", systemImage: "viewfinder")
                }
                Button {
                    isShowingImporter = true
                } label: {
                    Label("Import Point Cloud (LAS / E57 / PTS / RCP / PLY)", systemImage: "square.and.arrow.down")
                }
                Button {
                    isShowingIFCTemplateImporter = true
                } label: {
                    Label("Import Revit IFC Schema Template (.ifc)", systemImage: "doc.badge.plus")
                }
                Button {
                    isShowingTemplatesSheet = true
                } label: {
                    Label("Manage IFC Templates (\(viewModel.templateCatalog.templates.count))", systemImage: "square.stack.3d.down.right")
                }
                Divider()
                ForEach(SyntheticRoomPreset.allCases) { preset in
                    Button {
                        viewModel.createDemoScan(preset: preset)
                    } label: {
                        Label("Generate \(preset.rawValue)", systemImage: "cube.transparent")
                    }
                }
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 18, weight: .regular))
                    .foregroundStyle(tokens.primaryInk)
                    .frame(minWidth: 36, minHeight: 36)
            }
            .accessibilityLabel("Add Capture")
        }
    }

    #if DEBUG
        private func applyDebugDocRouteIfPresent() {
            let args = ProcessInfo.processInfo.arguments
            guard let idx = args.firstIndex(of: "-docRoute"), idx + 1 < args.count else { return }
            let route = args[idx + 1]
            if route == "library" {
                viewModel.selectScan(id: nil)
                return
            }
            if viewModel.selectedScanID == nil, let first = viewModel.scans.first {
                viewModel.selectScan(id: first.id)
            }
            switch route {
            case "capture":
                isShowingCapture = true
            case "sheet_templates":
                isShowingTemplatesSheet = true
            case "sheet_upload":
                isShowingUploadQueue = true
            default:
                break
            }
        }
    #endif
}

private struct ScanRowView: View {
    let scan: ScanMetadata
    let unitSystem: MeasurementUnitSystem
    let thumbnail: UIImage?
    let isSelected: Bool
    let tokens: SonosThemeTokens

    var body: some View {
        let stage = CapturePipelineStage.classify(metadata: scan)
        let statusNote = rowStatusSummary(stage: stage)

        HStack(spacing: 14) {
            Group {
                if let thumbnail {
                    Image(uiImage: thumbnail)
                        .resizable()
                        .scaledToFill()
                } else {
                    ZStack {
                        Color(red: 0.094, green: 0.102, blue: 0.118)
                        Image(systemName: "cube.transparent")
                            .font(.system(size: 20, weight: .light))
                            .foregroundStyle(.white.opacity(0.65))
                    }
                }
            }
            .frame(width: 56, height: 56)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(isSelected ? tokens.accent : tokens.hairline, lineWidth: isSelected ? 1.5 : 1)
            )

            VStack(alignment: .leading, spacing: 3) {
                Text(scan.name)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(tokens.primaryInk)
                    .lineLimit(1)

                Text("\(scan.dimensionsSummary(unitSystem: unitSystem)) · \(formatPointCount(scan.editedPointCount)) pts")
                    .font(.system(size: 12.5, weight: .regular).monospacedDigit())
                    .foregroundStyle(tokens.secondaryInk)
                    .lineLimit(1)

                HStack(spacing: 5) {
                    if let dotColor = statusDotColor {
                        Circle()
                            .fill(dotColor)
                            .frame(width: 6, height: 6)
                    }
                    Text(statusNote)
                        .font(.system(size: 12, weight: .regular))
                        .foregroundStyle(tokens.secondaryInk)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 8)

            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(tokens.tertiaryInk)
        }
        .padding(.vertical, 12)
        .padding(.horizontal, isSelected ? 10 : 2)
        .background(
            isSelected ? tokens.cardBackground : Color.clear,
            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
        )
        .contentShape(Rectangle())
    }

    private var statusDotColor: Color? {
        if scan.captureQuality?.isTexturedMeshEligible == false {
            return FieldPalette.safetyVermilion
        }
        if scan.spatialReference.isAligned {
            return FieldPalette.laserEmerald
        }
        return nil
    }

    private func rowStatusSummary(stage: CapturePipelineStage) -> String {
        var parts: [String] = [stage.shortBadge]
        if scan.spatialReference.isAligned {
            parts.append("Aligned")
        }
        if scan.captureQuality?.isTexturedMeshEligible == false {
            parts.append("No Mesh RGB")
        } else {
            parts.append(scan.jobsite.trade.shortBadge)
        }
        return parts.joined(separator: " · ")
    }

    private func formatPointCount(_ count: Int) -> String {
        if count >= 1_000_000 {
            return String(format: "%.1fM", Double(count) / 1_000_000.0)
        } else if count >= 1000 {
            return String(format: "%.0fK", Double(count) / 1000.0)
        }
        return "\(count)"
    }
}
