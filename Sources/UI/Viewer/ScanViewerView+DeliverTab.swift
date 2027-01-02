import SwiftUI

struct DeliverTabInspectorView: View {
    @Bindable var document: ScanDocumentSession
    let uploadQueue: UploadQueueManager
    @Binding var state: DeliverTabState
    let onOpenUploadQueue: () -> Void
    let onPresentReport: (ActivityReport) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Select Formats for Export & Next-Stage Upload")
                .font(.caption.bold())
                .foregroundStyle(.secondary)

            ForEach(ExportFormat.allCases) { format in
                let isSelected = state.selectedFormats.contains(format)
                HStack(spacing: 10) {
                    Button {
                        if isSelected {
                            if state.selectedFormats.count > 1 {
                                state.selectedFormats.remove(format)
                            }
                        } else {
                            state.selectedFormats.insert(format)
                        }
                    } label: {
                        Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(isSelected ? Color.accentColor : .secondary)
                    }
                    .buttonStyle(.plain)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(format.displayName)
                            .font(.subheadline.weight(.medium))
                        Text(format.shortDescription)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Button(state.isExporting ? "…" : "Export") {
                        exportSingle(format: format)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(state.isExporting)
                }
                .padding(.vertical, 2)
            }

            if let result = state.lastExportResult {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Image(systemName: "doc.fill")
                            .foregroundStyle(.green)
                        Text("\(result.fileURL.lastPathComponent) (\(result.formattedSize))")
                            .font(.caption.bold())
                            .lineLimit(1)
                    }
                    Text("SHA-256: \(result.sha256Hex.prefix(16))…")
                        .font(.caption2.monospaced())
                        .foregroundStyle(.secondary)
                    ShareLink(item: result.fileURL) {
                        Label("Share / Save to Files", systemImage: "square.and.arrow.up")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                }
                .padding(10)
                .background(Color(.tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 10))
            }

            if let exportError = state.exportError {
                Text(exportError)
                    .font(.caption)
                    .foregroundStyle(.red)
            }

            VStack(alignment: .leading, spacing: 8) {
                Label("True-Scale 2D Metric Orthophotos", systemImage: "map.fill")
                    .font(.caption.bold())
                    .foregroundStyle(.tint)

                HStack {
                    Picker("GSD", selection: $state.orthoGSDmm) {
                        Text("5 mm/px").tag(Float(5.0))
                        Text("10 mm/px").tag(Float(10.0))
                        Text("20 mm/px").tag(Float(20.0))
                    }
                    .pickerStyle(.segmented)
                }

                Toggle("Project IFC Wall Linework", isOn: $state.orthoIncludeLinework)
                    .font(.caption2)

                HStack(spacing: 8) {
                    Button {
                        generateFloorPlanOrtho()
                    } label: {
                        Label(state.isGeneratingOrtho ? "Rendering…" : "Floor Plan", systemImage: "square.grid.2x2")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    .disabled(state.isGeneratingOrtho)

                    Button {
                        generateSelectedWallOrtho()
                    } label: {
                        Label(state.isGeneratingOrtho ? "Rendering…" : "Wall Elev.", systemImage: "rectangle.portrait")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(selectedWallGroupForOrtho == nil || state.isGeneratingOrtho)
                }

                if let summary = state.lastOrthoSummary {
                    Text(summary)
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                }

                if let pngURL = state.lastOrthoPNGURL {
                    HStack(spacing: 8) {
                        ShareLink(item: pngURL) {
                            Label("Share PNG", systemImage: "photo")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)

                        if let pgwURL = state.lastOrthoPGWURL {
                            ShareLink(item: pgwURL) {
                                Label("Share .pgw", systemImage: "doc.text")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }
                    }
                }
            }
            .padding(10)
            .background(Color(.tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 10))

            Divider()

            Button {
                let orderedFormats = ExportFormat.allCases.filter { state.selectedFormats.contains($0) }
                uploadQueue.enqueueUpload(
                    input: ScanUploadPackage.PackageInput(
                        scanMetadata: document.metadata,
                        points: document.hygiene.activePoints,
                        labels: document.bim.activeLabels,
                        measurements: document.activeMeasurements,
                        groups: document.bim.activeGroups,
                        wallOpenings: document.bim.activeOpenings,
                        mepRuns: document.bim.activeMEPRuns,
                        keyframes: document.activeKeyframes,
                        keyframeDirectoryURL: document.store.keyframesDirectoryURL(for: document.id),
                        topologyGraph: document.hygiene.activeTopology,
                        mesh: document.hygiene.activeMesh,
                        meshTextureJPEG: document.hygiene.activeMeshTextureJPEG,
                        roomPlanPriors: document.hygiene.activeRoomPlanPriors,
                        formats: orderedFormats
                    )
                )
                onOpenUploadQueue()
            } label: {
                Label("Package & Upload to Next Stage (\(state.selectedFormats.count))", systemImage: "icloud.and.arrow.up.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
        }
    }

    private func exportSingle(format: ExportFormat) {
        guard !state.isExporting else { return }
        state.exportError = nil
        state.isExporting = true
        let meta = document.metadata
        let points = document.hygiene.activePoints
        let labels = document.bim.activeLabels
        let groups = document.bim.activeGroups
        let openings = document.bim.activeOpenings
        let mepRuns = document.bim.activeMEPRuns
        let penetrations = document.bim.activePenetrations
        let qaReport = document.datum.activeQAReport
        let mesh = document.hygiene.activeMesh
        let meshTexture = document.hygiene.activeMeshTextureJPEG

        Task {
            do {
                let result: ExportResult = try await Task.detached(priority: .userInitiated) {
                    if format == .ifc || format == .step {
                        let context = BIMExportContext(
                            metadata: meta,
                            groups: groups,
                            openings: openings,
                            mepRuns: mepRuns,
                            penetrations: penetrations,
                            qaReport: qaReport
                        )
                        return try PointCloudExportService.exportBIM(context: context, format: format)
                    } else if format == .obj || format == .usdz, let mesh, !mesh.isEmpty {
                        return try PointCloudExportService.exportWithMesh(
                            points: points,
                            metadata: meta,
                            format: format,
                            meshPayload: MeshExportPayload(mesh: mesh, textureJPEGData: meshTexture)
                        )
                    } else {
                        return try PointCloudExportService.export(
                            points: points,
                            labels: labels,
                            metadata: meta,
                            format: format
                        )
                    }
                }.value
                state.lastExportResult = result
            } catch {
                state.exportError = error.localizedDescription
            }
            state.isExporting = false
        }
    }

    private var selectedWallGroupForOrtho: PointGroup? {
        guard case let .group(groupID) = document.bim.selectedBIMTarget else { return nil }
        return document.bim.activeGroups.first { $0.id == groupID && $0.planeSummary != nil }
    }

    private func generateFloorPlanOrtho() {
        guard !state.isGeneratingOrtho else { return }
        state.isGeneratingOrtho = true
        let config = MetricOrthophotoConfig(
            gsdMetersPerPixel: state.orthoGSDmm / 1000.0,
            includeIFCLinework: state.orthoIncludeLinework
        )
        let srs = document.datum.activeSpatialReference
        let points = document.hygiene.activePoints
        let groups = document.bim.activeGroups
        Task {
            let result = await Task.detached(priority: .userInitiated) {
                MetricOrthophotoEngine.generateFloorPlan(
                    points: points,
                    groups: groups,
                    spatialReference: srs,
                    config: config
                )
            }.value
            guard let result else {
                state.lastOrthoSummary = "Not enough points to generate a floor plan orthophoto."
                state.isGeneratingOrtho = false
                return
            }
            await writeOrthoArtifacts(result: result, prefix: "floorplan_ortho")
            state.isGeneratingOrtho = false
        }
    }

    private func generateSelectedWallOrtho() {
        guard !state.isGeneratingOrtho, let group = selectedWallGroupForOrtho else { return }
        state.isGeneratingOrtho = true
        let config = MetricOrthophotoConfig(
            gsdMetersPerPixel: state.orthoGSDmm / 1000.0,
            includeIFCLinework: state.orthoIncludeLinework
        )
        let srs = document.datum.activeSpatialReference
        let points = document.hygiene.activePoints
        Task {
            let result = await Task.detached(priority: .userInitiated) {
                MetricOrthophotoEngine.generateWallElevation(
                    points: points,
                    wallGroup: group,
                    spatialReference: srs,
                    config: config
                )
            }.value
            guard let result else {
                state.lastOrthoSummary = "Could not generate elevation orthophoto for \(group.name)."
                state.isGeneratingOrtho = false
                return
            }
            let safeName = group.name.replacingOccurrences(of: " ", with: "_")
            await writeOrthoArtifacts(result: result, prefix: "wall_\(safeName)_ortho")
            state.isGeneratingOrtho = false
        }
    }

    private func writeOrthoArtifacts(result: MetricOrthophotoResult, prefix: String) async {
        let tmp = FileManager.default.temporaryDirectory
        let pngURL = tmp.appendingPathComponent("\(prefix).png")
        let pgwURL = tmp.appendingPathComponent("\(prefix).pgw")
        let wktURL = tmp.appendingPathComponent("\(prefix).wkt2")
        do {
            try await Task.detached(priority: .utility) {
                try result.pngData.write(to: pngURL, options: .atomic)
                try result.worldFileText.write(to: pgwURL, atomically: true, encoding: .utf8)
                try result.wkt2Text.write(to: wktURL, atomically: true, encoding: .utf8)
            }.value
            state.lastOrthoPNGURL = pngURL
            state.lastOrthoPGWURL = pgwURL
            let gsdMM = Int((result.effectiveGSDMeters * 1000.0).rounded())
            state.lastOrthoSummary = "\(result.widthPixels)×\(result.heightPixels) px · \(gsdMM) mm/px · \(result.renderedPointCount) pts"
            state.exportError = nil
            onPresentReport(ActivityReport(
                title: "Metric Orthophoto Generated",
                subtitle: "\(result.title) (true-scale CAD / Revit underlay)",
                icon: "map.fill",
                outcome: .completed,
                metrics: [
                    ActivityReportMetric(label: "Resolution", value: "\(result.widthPixels)×\(result.heightPixels) px"),
                    ActivityReportMetric(label: "Effective GSD", value: "\(gsdMM) mm/px"),
                    ActivityReportMetric(label: "Points Plotted", value: result.renderedPointCount.formatted()),
                    ActivityReportMetric(label: "Files Ready", value: ".png + .pgw + .wkt2"),
                ],
                details: [
                    "Rendered true-scale metric orthophoto with 1 m grid" + (state.orthoIncludeLinework ? " and cyan projected IFC wall linework." : "."),
                    "Wrote georeferenced 6-line .pgw world file and .wkt2 CRS sidecar for Revit / AutoCAD / Civil 3D.",
                ],
                nextStep: "Tap Share PNG and Share .pgw below to export both files into the same CAD underlay folder."
            ))
        } catch {
            state.exportError = "Orthophoto export failed: \(error.localizedDescription)"
        }
    }
}
