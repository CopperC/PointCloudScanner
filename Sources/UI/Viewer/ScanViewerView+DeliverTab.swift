import SwiftUI

extension ScanViewerView {
    var deliverTabControls: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Select Formats for Export & Next-Stage Upload")
                .font(.caption.bold())
                .foregroundStyle(.secondary)

            ForEach(ExportFormat.allCases) { format in
                let isSelected = selectedFormats.contains(format)
                HStack(spacing: 10) {
                    Button {
                        if isSelected {
                            if selectedFormats.count > 1 {
                                selectedFormats.remove(format)
                            }
                        } else {
                            selectedFormats.insert(format)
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

                    Button("Export") {
                        exportSingle(format: format)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
                .padding(.vertical, 2)
            }

            if let result = lastExportResult {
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

            if let exportError {
                Text(exportError)
                    .font(.caption)
                    .foregroundStyle(.red)
            }

            // Phase D: True-Scale 2D Metric Orthophotos (Floor Plan & Wall Elevation)
            VStack(alignment: .leading, spacing: 8) {
                Label("True-Scale 2D Metric Orthophotos", systemImage: "map.fill")
                    .font(.caption.bold())
                    .foregroundStyle(.tint)

                HStack {
                    Picker("GSD", selection: $orthoGSDmm) {
                        Text("5 mm/px").tag(Float(5.0))
                        Text("10 mm/px").tag(Float(10.0))
                        Text("20 mm/px").tag(Float(20.0))
                    }
                    .pickerStyle(.segmented)
                }

                Toggle("Project IFC Wall Linework", isOn: $orthoIncludeLinework)
                    .font(.caption2)

                HStack(spacing: 8) {
                    Button {
                        generateFloorPlanOrtho()
                    } label: {
                        Label("Floor Plan", systemImage: "square.grid.2x2")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)

                    Button {
                        generateSelectedWallOrtho()
                    } label: {
                        Label("Wall Elev.", systemImage: "rectangle.portrait")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(selectedWallGroupForOrtho == nil)
                }

                if let summary = lastOrthoSummary {
                    Text(summary)
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                }

                if let pngURL = lastOrthoPNGURL {
                    HStack(spacing: 8) {
                        ShareLink(item: pngURL) {
                            Label("Share PNG", systemImage: "photo")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)

                        if let pgwURL = lastOrthoPGWURL {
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
                let orderedFormats = ExportFormat.allCases.filter { selectedFormats.contains($0) }
                viewModel.uploadQueue.enqueueUpload(
                    input: ScanUploadPackage.PackageInput(
                        scanMetadata: viewModel.selectedScan ?? scan,
                        points: viewModel.activePoints,
                        labels: viewModel.activeLabels,
                        measurements: viewModel.activeMeasurements,
                        groups: viewModel.activeGroups,
                        wallOpenings: viewModel.activeOpenings,
                        mepRuns: viewModel.activeMEPRuns,
                        keyframes: viewModel.activeKeyframes,
                        keyframeDirectoryURL: viewModel.store.keyframesDirectoryURL(for: scan.id),
                        topologyGraph: viewModel.activeTopology,
                        mesh: viewModel.activeMesh,
                        meshTextureJPEG: viewModel.activeMeshTextureJPEG,
                        roomPlanPriors: viewModel.activeRoomPlanPriors,
                        formats: orderedFormats
                    )
                )
                onOpenUploadQueue()
            } label: {
                Label("Package & Upload to Next Stage (\(selectedFormats.count))", systemImage: "icloud.and.arrow.up.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
        }
    }

    // MARK: - Phase D Orthophoto Helpers

    private var selectedWallGroupForOrtho: PointGroup? {
        guard case let .group(groupID) = viewModel.selectedBIMTarget else { return nil }
        return viewModel.activeGroups.first { $0.id == groupID && $0.planeSummary != nil }
    }

    private func generateFloorPlanOrtho() {
        let config = MetricOrthophotoConfig(
            gsdMetersPerPixel: orthoGSDmm / 1000.0,
            includeIFCLinework: orthoIncludeLinework
        )
        let srs = (viewModel.selectedScan ?? scan).spatialReference
        guard let result = MetricOrthophotoEngine.generateFloorPlan(
            points: viewModel.activePoints,
            groups: viewModel.activeGroups,
            spatialReference: srs,
            config: config
        ) else {
            lastOrthoSummary = "Not enough points to generate a floor plan orthophoto."
            return
        }
        writeOrthoArtifacts(result: result, prefix: "floorplan_ortho")
    }

    private func generateSelectedWallOrtho() {
        guard let group = selectedWallGroupForOrtho else { return }
        let config = MetricOrthophotoConfig(
            gsdMetersPerPixel: orthoGSDmm / 1000.0,
            includeIFCLinework: orthoIncludeLinework
        )
        let srs = (viewModel.selectedScan ?? scan).spatialReference
        guard let result = MetricOrthophotoEngine.generateWallElevation(
            points: viewModel.activePoints,
            wallGroup: group,
            spatialReference: srs,
            config: config
        ) else {
            lastOrthoSummary = "Could not generate elevation orthophoto for \(group.name)."
            return
        }
        let safeName = group.name.replacingOccurrences(of: " ", with: "_")
        writeOrthoArtifacts(result: result, prefix: "wall_\(safeName)_ortho")
    }

    private func writeOrthoArtifacts(result: MetricOrthophotoResult, prefix: String) {
        let tmp = FileManager.default.temporaryDirectory
        let pngURL = tmp.appendingPathComponent("\(prefix).png")
        let pgwURL = tmp.appendingPathComponent("\(prefix).pgw")
        let wktURL = tmp.appendingPathComponent("\(prefix).wkt2")
        do {
            try result.pngData.write(to: pngURL, options: .atomic)
            try result.worldFileText.write(to: pgwURL, atomically: true, encoding: .utf8)
            try result.wkt2Text.write(to: wktURL, atomically: true, encoding: .utf8)
            lastOrthoPNGURL = pngURL
            lastOrthoPGWURL = pgwURL
            let gsdMM = Int((result.effectiveGSDMeters * 1000.0).rounded())
            lastOrthoSummary = "\(result.widthPixels)×\(result.heightPixels) px · \(gsdMM) mm/px · \(result.renderedPointCount) pts"
            exportError = nil
            activeActivityReport = ActivityReport(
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
                    "Rendered true-scale metric orthophoto with 1 m grid" + (orthoIncludeLinework ? " and cyan projected IFC wall linework." : "."),
                    "Wrote georeferenced 6-line .pgw world file and .wkt2 CRS sidecar for Revit / AutoCAD / Civil 3D.",
                ],
                nextStep: "Tap Share PNG and Share .pgw below to export both files into the same CAD underlay folder."
            )
        } catch {
            exportError = "Orthophoto export failed: \(error.localizedDescription)"
        }
    }
}
