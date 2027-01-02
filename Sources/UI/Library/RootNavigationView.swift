import SwiftUI
import UniformTypeIdentifiers

public struct RootNavigationView: View {
    @AppStorage(AppAppearanceTheme.storageKey) private var themeRaw = AppAppearanceTheme.hpsDark.rawValue
    @Bindable var viewModel: ScanLibraryViewModel
    @State private var isShowingCapture = false
    @State private var isShowingImporter = false
    @State private var isShowingIFCTemplateImporter = false
    @State private var isShowingTemplatesSheet = false
    @State private var isShowingUploadQueue = false

    public init(viewModel: ScanLibraryViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        NavigationSplitView {
            List(selection: Binding(
                get: { viewModel.selectedScanID },
                set: { viewModel.selectScan(id: $0) }
            )) {
                Section {
                    Button {
                        isShowingCapture = true
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "camera.metering.matrix")
                                .font(.title2)
                                .foregroundStyle(.white)
                                .frame(width: 44, height: 44)
                                .background(Color.accentColor.gradient, in: RoundedRectangle(cornerRadius: 10))
                            VStack(alignment: .leading, spacing: 2) {
                                Text("New Field Capture")
                                    .font(.headline)
                                Text("Dual Camera + LiDAR • Existing Conditions & Punch Lists")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    .buttonStyle(.plain)

                    // Zero-menu quick access tailored for iPad mini 6/7 & non-LiDAR iPads doing IFC authoring + 3rd-party import
                    HStack(spacing: 8) {
                        Button {
                            isShowingImporter = true
                        } label: {
                            Label("Import Cloud", systemImage: "square.and.arrow.down")
                                .font(.caption.bold())
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)

                        Button {
                            isShowingTemplatesSheet = true
                        } label: {
                            Label(
                                viewModel.templateCatalog.activeTemplate == nil ? "IFC Templates" : "Template On",
                                systemImage: "doc.badge.gearshape"
                            )
                            .font(.caption.bold())
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .tint(viewModel.templateCatalog.activeTemplate == nil ? .accentColor : .green)
                    }
                    .padding(.vertical, 2)
                }

                Section("Jobsite Captures (\(viewModel.scans.count))") {
                    if viewModel.scans.isEmpty {
                        Text("No captures yet. Start a field scan or import a PLY/XYZ file.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(viewModel.scans) { scan in
                            NavigationLink(value: scan.id) {
                                ScanRowView(
                                    scan: scan,
                                    unitSystem: viewModel.unitSystem,
                                    thumbnail: viewModel.thumbnailImage(for: scan.id)
                                )
                            }
                            .swipeActions(edge: .trailing) {
                                Button(role: .destructive) {
                                    viewModel.deleteScan(id: scan.id)
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Field Reality Capture")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        isShowingUploadQueue = true
                    } label: {
                        HStack(spacing: 4) {
                            if viewModel.isSavingCapture || viewModel.uploadQueue.activeCount > 0 {
                                ProgressView()
                                    .scaleEffect(0.7)
                            } else {
                                Image(systemName: "icloud.and.arrow.up")
                            }
                            if !viewModel.uploadQueue.jobs.isEmpty {
                                Text("\(viewModel.uploadQueue.jobs.count)")
                                    .font(.caption2.bold())
                            }
                        }
                    }
                }

                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        isShowingTemplatesSheet = true
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "doc.badge.gearshape")
                            if viewModel.templateCatalog.activeTemplate != nil {
                                Circle()
                                    .fill(FieldPalette.laserEmerald)
                                    .frame(width: 6, height: 6)
                            }
                        }
                    }
                    .accessibilityLabel("IFC Schema Templates")
                }

                ToolbarItem(placement: .topBarTrailing) {
                    let activeTheme = AppAppearanceTheme(rawValue: themeRaw) ?? .hpsDark
                    Button {
                        themeRaw = activeTheme.nextTheme.rawValue
                    } label: {
                        Image(systemName: activeTheme.systemImage)
                            .font(.caption.bold())
                    }
                    .hoverEffect(.highlight)
                    .accessibilityLabel("Switch Appearance Theme: \(activeTheme.displayName)")
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        viewModel.unitSystem = viewModel.unitSystem == .imperial ? .metric : .imperial
                    } label: {
                        Text(viewModel.unitSystem == .imperial ? "ft/in" : "m")
                            .font(.caption.bold().monospaced())
                    }
                    .hoverEffect(.highlight)
                    .accessibilityLabel("Toggle measurement units")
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
                        Label("Add", systemImage: "plus")
                    }
                }
            }
        } detail: {
            if let doc = viewModel.activeDocument {
                ScanViewerView(
                    document: doc,
                    uploadQueue: viewModel.uploadQueue,
                    unitSystem: $viewModel.unitSystem,
                    onSaveResumedCapture: { payload in
                        Task { await viewModel.saveCapturedScanAsync(payload: payload) }
                    },
                    onOpenUploadQueue: { isShowingUploadQueue = true }
                )
            } else {
                ContentUnavailableView(
                    "Select a Field Capture",
                    systemImage: "cube.transparent",
                    description: Text("Choose a saved capture from the library or start a new Dual Camera + LiDAR scan.")
                )
            }
        }
        .fullScreenCover(isPresented: $isShowingCapture) {
            LiveCaptureView { payload in
                Task { await viewModel.saveCapturedScanAsync(payload: payload) }
            }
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
            allowedContentTypes: [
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
            ],
            allowsMultipleSelection: false
        ) { result in
            if case let .success(urls) = result, let url = urls.first {
                viewModel.importExternalFile(from: url)
            }
        }
        .fileImporter(
            isPresented: $isShowingIFCTemplateImporter,
            allowedContentTypes: [
                UTType(filenameExtension: "ifc") ?? .data,
                .data,
            ],
            allowsMultipleSelection: false
        ) { result in
            if case let .success(urls) = result, let url = urls.first {
                if viewModel.templateCatalog.importTemplate(from: url) != nil {
                    isShowingTemplatesSheet = true
                }
            }
        }
        .alert("Error", isPresented: Binding(
            get: { viewModel.errorMessage != nil },
            set: { if !$0 { viewModel.errorMessage = nil } }
        )) {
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

    var body: some View {
        HStack(spacing: 12) {
            Group {
                if let thumbnail {
                    Image(uiImage: thumbnail)
                        .resizable()
                        .scaledToFill()
                } else {
                    ZStack {
                        Color(red: 0.06, green: 0.08, blue: 0.12)
                        Image(systemName: "cube.transparent")
                            .foregroundStyle(.cyan.opacity(0.75))
                    }
                }
            }
            .frame(width: 68, height: 48)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(.primary.opacity(0.1), lineWidth: 1)
            )

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(scan.name)
                        .font(.headline)
                        .lineLimit(1)
                    Spacer()
                    Text(scan.jobsite.trade.shortBadge)
                        .font(.system(size: 9, weight: .bold))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(Color.accentColor.opacity(0.14), in: Capsule())
                        .foregroundStyle(Color.accentColor)
                    let stage = CapturePipelineStage.classify(metadata: scan)
                    let stageBadgeColor: Color = switch stage {
                    case .envelopeOnly: .purple
                    case .envelopePlusMEP: .teal
                    case .lidarCloud: .green
                    case .imported: .indigo
                    case .demo: .blue
                    }
                    Text(stage.shortBadge)
                        .font(.system(size: 9, weight: .bold))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(stageBadgeColor.opacity(0.16), in: Capsule())
                        .foregroundStyle(stageBadgeColor)
                    if scan.spatialReference.isAligned {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 9))
                            .foregroundStyle(FieldPalette.laserEmerald)
                    }
                    if scan.captureQuality?.isTexturedMeshEligible == false {
                        Text("No Mesh RGB")
                            .font(.system(size: 8, weight: .bold))
                            .padding(.horizontal, 4)
                            .padding(.vertical, 2)
                            .background(FieldPalette.safetyVermilion.opacity(0.18), in: Capsule())
                            .foregroundStyle(FieldPalette.safetyVermilion)
                    }
                }

                if !scan.jobsite.locationSummary.isEmpty {
                    Text(scan.jobsite.locationSummary)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                HStack(spacing: 8) {
                    Label("\(scan.editedPointCount.formatted()) pts", systemImage: "circle.grid.3x3.fill")
                    Text("•")
                    Text(scan.dimensionsSummary(unitSystem: unitSystem))
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 3)
    }
}
