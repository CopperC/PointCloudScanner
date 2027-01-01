import SwiftUI

struct VerifyTabInspectorView: View {
    @Bindable var viewModel: ScanLibraryViewModel
    let scan: ScanMetadata
    @Binding var state: VerifyTabState
    @Binding var modelState: ModelTabState
    let onSelectTool: (ViewerToolTab) -> Void
    let onInspectElement: (BIMEditableElement, Bool) -> Void
    let onOpenBulkInspector: () -> Void
    let onPresentReport: (ActivityReport) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Picker("Verify Mode", selection: $state.subMode) {
                ForEach(VerifySubMode.allCases) { mode in
                    Text(mode.rawValue).tag(mode)
                }
            }
            .pickerStyle(.segmented)

            switch state.subMode {
            case .preview:
                previewControls
            case .measure:
                measureControls
            case .qaLOA:
                qaLOAControls
            }
        }
    }

    private var previewControls: some View {
        let summary = viewModel.bim.bimReadinessSummary
        return VStack(alignment: .leading, spacing: 12) {
            Text("Export Preview Mode")
                .font(.caption.bold())
                .foregroundStyle(.secondary)
            Picker("Preview", selection: $state.inspectViewMode) {
                ForEach(InspectViewMode.allCases) { mode in
                    Text(mode.rawValue).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .onChange(of: state.inspectViewMode) { _, newMode in
                if newMode == .mesh {
                    viewModel.hygiene.ensureMeshAvailable()
                    if viewModel.hygiene.activeMesh?.hasUVTexture == true, viewModel.hygiene.activeMeshTextureJPEG != nil {
                        state.meshDisplayMode = .textured
                    }
                }
            }

            if state.inspectViewMode == .mesh {
                VStack(alignment: .leading, spacing: 8) {
                    Picker("Mesh Shading", selection: $state.meshDisplayMode) {
                        ForEach([MeshDisplayMode.shaded, .textured, .wireframe]) { mode in
                            Text(mode.rawValue).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)

                    HStack(spacing: 8) {
                        if let mesh = viewModel.hygiene.activeMesh {
                            Text("\(mesh.triangleCount.formatted()) triangles")
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button("Bake / Tag in Hygiene") {
                            onSelectTool(.hygiene)
                        }
                        .font(.caption2.bold())
                        .buttonStyle(.borderless)
                    }
                }
                .padding(8)
                .background(Color(.tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 8))
            }

            if !viewModel.hygiene.activeRoomPlanPriors.isEmpty || (viewModel.hygiene.activeMesh?.classifiedTriangleCount ?? 0) > 0 {
                HStack(spacing: 8) {
                    if let meshCls = viewModel.hygiene.activeMesh?.classifiedTriangleCount, meshCls > 0 {
                        Label("AR Mesh Labels", systemImage: "cube.fill")
                            .font(.caption2.bold())
                            .foregroundStyle(.cyan)
                    }
                    if !viewModel.hygiene.activeRoomPlanPriors.isEmpty {
                        Label("\(viewModel.hygiene.activeRoomPlanPriors.count) RoomPlan", systemImage: "cabinet.fill")
                            .font(.caption2.bold())
                            .foregroundStyle(.purple)
                    }
                    Spacer()
                }
            }

            HStack(spacing: 10) {
                Label("\(summary.total) IFC", systemImage: "cube.transparent.fill")
                    .font(.caption.bold())
                Spacer()
                Label("\(summary.apsReady) Ready", systemImage: "checkmark.seal.fill")
                    .font(.caption2.bold())
                    .foregroundStyle(.green)
                Label("\(summary.needsInfill) Infill", systemImage: "exclamationmark.circle.fill")
                    .font(.caption2.bold())
                    .foregroundStyle(summary.needsInfill > 0 ? .orange : .secondary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(Color(.tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 8))

            if let target = viewModel.bim.selectedBIMTarget,
               let element = ViewerBIMElementHelper.resolveSelectedElement(target, in: viewModel) {
                SelectedBIMElementCardView(
                    viewModel: viewModel,
                    scan: scan,
                    element: element,
                    isReadOnly: true,
                    onInspect: onInspectElement,
                    onSwitchToEdit: {
                        modelState.interactionMode = .selectEdit
                        onSelectTool(.model)
                    }
                )
            }

            if state.inspectViewMode != .pointCloudOnly {
                UnifiedBIMObjectListView(
                    viewModel: viewModel,
                    scan: scan,
                    isReadOnly: true,
                    modelState: $modelState,
                    onInspectElement: onInspectElement,
                    onOpenBulkInspector: onOpenBulkInspector
                )
            }

            if state.inspectViewMode != .ifcPreview {
                DisclosureGroup("Point Cloud Display") {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("Point Shading")
                                .font(.subheadline)
                            Spacer()
                            Picker("Shading", selection: $state.colorMode) {
                                ForEach(PointColorMode.allCases) { mode in
                                    Text(mode.title).tag(mode)
                                }
                            }
                            .pickerStyle(.menu)
                            .controlSize(.small)
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text("Point Size")
                                Spacer()
                                Text(String(format: "%.1f", state.pointSize))
                                    .foregroundStyle(.secondary)
                                    .monospacedDigit()
                            }
                            .font(.subheadline)
                            Slider(value: $state.pointSize, in: 2.0 ... 12.0, step: 0.5)
                        }

                        Picker("Confidence", selection: $state.previewMinConfidence) {
                            ForEach(ConfidenceLevel.allCases) { level in
                                Text(level.title).tag(level)
                            }
                        }
                        .pickerStyle(.segmented)

                        Toggle("Show Floor Grid", isOn: $state.showFloorGrid)
                            .font(.subheadline)

                        Toggle("Show Holistic Topology Edges", isOn: $state.showTopologyOverlay)
                            .font(.subheadline)

                        if state.showTopologyOverlay {
                            HStack(spacing: 8) {
                                if let topo = viewModel.hygiene.activeTopology {
                                    Text("\(topo.patches.count) patches")
                                        .font(.caption2.bold().monospacedDigit())
                                        .foregroundStyle(.secondary)
                                    topologyLegendDot(color: Color(red: 0.25, green: 0.91, blue: 0.58), label: "Interior")
                                    topologyLegendDot(color: Color(red: 1.0, green: 0.66, blue: 0.19), label: "Exterior")
                                    topologyLegendDot(color: Color(red: 0.73, green: 0.53, blue: 1.0), label: "Free")
                                } else if viewModel.hygiene.isBuildingTopology {
                                    ProgressView()
                                        .scaleEffect(0.7)
                                    Text("Analyzing topology…")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Button {
                                    viewModel.hygiene.rebuildActiveTopology(force: true)
                                } label: {
                                    Image(systemName: "arrow.clockwise")
                                        .font(.caption2)
                                }
                                .buttonStyle(.borderless)
                                .disabled(viewModel.hygiene.isBuildingTopology)
                            }
                        }
                    }
                    .padding(.top, 8)
                }
                .font(.caption.bold())
            }

            Text("Gestures: 1-finger orbit • 2-finger pan • Pinch zoom • Double-tap reset")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }

    private var measureControls: some View {
        VStack(alignment: .leading, spacing: 12) {
            Picker("Units", selection: $viewModel.unitSystem) {
                ForEach(MeasurementUnitSystem.allCases) { unit in
                    Text(unit.title).tag(unit)
                }
            }
            .pickerStyle(.segmented)

            Text("Tap any two 3D points on the point cloud to snap a distance measurement. Tip: Use the HUD ruler icon to measure from any tab.")
                .font(.caption)
                .foregroundStyle(.secondary)

            if state.pendingMeasureStart != nil {
                Button("Cancel Pending Point", role: .destructive) {
                    state.pendingMeasureStart = nil
                }
                .font(.caption.bold())
            }

            if viewModel.activeMeasurements.isEmpty {
                Text("No measurements recorded yet.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.top, 4)
            } else {
                ForEach(viewModel.activeMeasurements) { m in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(m.label)
                                .font(.subheadline.weight(.medium))
                            Text(m.formattedDistance(unitSystem: viewModel.unitSystem))
                                .font(.headline.monospacedDigit())
                                .foregroundStyle(.tint)
                        }
                        Spacer()
                        Button(role: .destructive) {
                            viewModel.deleteMeasurement(id: m.id)
                        } label: {
                            Image(systemName: "trash")
                        }
                        .buttonStyle(.borderless)
                    }
                    .padding(10)
                    .background(Color(.tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 10))
                }
            }
        }
    }

    private var qaLOAControls: some View {
        let summary = viewModel.bim.bimReadinessSummary
        let groupCount = viewModel.bim.activeGroups.count
        let openingCount = viewModel.bim.activeOpenings.count
        let mepCount = viewModel.bim.activeMEPRuns.count
        let penCount = viewModel.bim.activePenetrations.count

        return VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Label("BIM & Scan QA Summary", systemImage: "checkmark.shield.fill")
                    .font(.caption.bold())
                    .foregroundStyle(.tint)

                qaMetricRow(label: "Classified IFC Objects", value: "\(summary.total)")
                qaMetricRow(label: "APS / BIM Data Ready", value: "\(summary.apsReady)", accent: .green)
                qaMetricRow(label: "Needs Office Infill", value: "\(summary.needsInfill)", accent: summary.needsInfill > 0 ? .orange : .secondary)
                Divider()
                qaMetricRow(label: "Planar / Architectural Groups", value: "\(groupCount)")
                qaMetricRow(label: "Hosted Doors & Windows", value: "\(openingCount)")
                qaMetricRow(label: "MEP Runs (Pipe / Conduit / Duct)", value: "\(mepCount)")
                qaMetricRow(label: "Wall / Slab Penetrations", value: "\(penCount)")
                qaMetricRow(label: "Active 3D Measurements", value: "\(viewModel.activeMeasurements.count)")
            }
            .padding(10)
            .background(Color(.tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 10))

            if let quality = (viewModel.selectedScan ?? scan).captureQuality {
                VStack(alignment: .leading, spacing: 6) {
                    Label("Capture Integrity Attestation", systemImage: "sensor.fill")
                        .font(.caption.bold())
                        .foregroundStyle(.secondary)
                    qaMetricRow(label: "Profile", value: quality.captureProfileName)
                    qaMetricRow(label: "RGB / Mesh Texture", value: quality.isTexturedMeshEligible ? "Eligible" : "Untextured Warning")
                    qaMetricRow(label: "True North (.gravityAndHeading)", value: quality.usedGravityAndHeading ? "Enabled" : "Local Only")
                    qaMetricRow(label: "Flying Pixels Rejected", value: quality.flyingPixelsRejectedCount.formatted())
                }
                .padding(10)
                .background(Color(.tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 10))
            }

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label("USIBD LOA 10–50 & Occlusion QA", systemImage: "chart.bar.xaxis")
                        .font(.caption.bold())
                        .foregroundStyle(.tint)
                    Spacer()
                    if let qa = viewModel.datum.activeQAReport {
                        Text(qa.overallLOA.rawValue)
                            .font(.caption2.bold())
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(Color.accentColor.opacity(0.2), in: Capsule())
                    }
                }

                if let ref = viewModel.datum.activeReferenceBIM, !ref.isEmpty {
                    Picker("Trade Tolerance", selection: $state.customQAToleranceMM) {
                        Text("USIBD").tag(Float?.none)
                        Text("±5 mm").tag(Float?(5.0))
                        Text("±1/2\"").tag(Float?(12.7))
                        Text("±15 mm").tag(Float?(15.0))
                    }
                    .pickerStyle(.segmented)

                    Button {
                        let tolMeters = state.customQAToleranceMM.map { $0 / 1000.0 }
                        if let report = viewModel.datum.runScanToBIMDeviationQA(customToleranceMeters: tolMeters) {
                            let url = FileManager.default.temporaryDirectory
                                .appendingPathComponent("LOA_Report_\(scan.id.uuidString.prefix(8)).csv")
                            try? Data(report.toCSV().utf8).write(to: url, options: .atomic)
                            state.exportedLOACSVURL = url
                            state.pointDeviations = DeviationLOAEngine.computePointDeviationBytes(
                                scanPoints: viewModel.hygiene.activePoints,
                                reference: ref
                            )
                            onPresentReport(ActivityReport(
                                title: "USIBD LOA & PoC QA Report",
                                subtitle: "Exact point-to-triangle evaluation vs. \(report.referenceFilename)",
                                icon: "chart.bar.xaxis",
                                outcome: report.outOfToleranceCount == 0 && report.missingCount == 0 ? .completed : .attention,
                                metrics: [
                                    ActivityReportMetric(label: "Overall LOA", value: report.overallLOA.rawValue),
                                    ActivityReportMetric(label: "RMS / P95", value: String(format: "%.1f / %.1f mm", report.globalRMSMeters * 1000.0, report.globalP95AbsMeters * 1000.0)),
                                    ActivityReportMetric(label: "Coverage (PoC)", value: String(format: "%.0f%%", report.overallCoveragePercentage * 100.0)),
                                    ActivityReportMetric(label: "Elements", value: "\(report.verifiedCount)V · \(report.outOfToleranceCount)O · \(report.occludedCount)Occ · \(report.missingCount)M"),
                                ],
                                details: [
                                    "Analyzed \(report.totalScanPointsAnalyzed.formatted()) scan points (\(report.totalMatchedPoints.formatted()) matched) in \(String(format: "%.2f s", report.elapsedSeconds)).",
                                    "Verified: \(report.verifiedCount) · Out-of-Tolerance: \(report.outOfToleranceCount) · Occluded (Unseen): \(report.occludedCount) · Missing: \(report.missingCount).",
                                    "Saved qa_report.json, generated CSV report, and prepared 3D Deviation Heatmap.",
                                ],
                                nextStep: "Tap Show Deviation Heatmap to inspect green/yellow/amber/red errors in 3D, or share the LOA CSV."
                            ))
                        }
                    } label: {
                        Label("Run Scan-vs-BIM LOA & PoC QA", systemImage: "play.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)

                    Button {
                        if state.pointDeviations.count != viewModel.hygiene.activePoints.count {
                            state.pointDeviations = DeviationLOAEngine.computePointDeviationBytes(
                                scanPoints: viewModel.hygiene.activePoints,
                                reference: ref
                            )
                        }
                        state.colorMode = state.colorMode == .deviation ? .rgb : .deviation
                    } label: {
                        Label(
                            state.colorMode == .deviation ? "Exit Deviation Heatmap" : "Show Deviation Heatmap",
                            systemImage: state.colorMode == .deviation ? "eye.slash" : "circle.hexagongrid.fill"
                        )
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)

                    if state.colorMode == .deviation {
                        HStack(spacing: 8) {
                            Text("≤15mm").foregroundStyle(.green)
                            Text("15–50").foregroundStyle(.yellow)
                            Text("50–100").foregroundStyle(.orange)
                            Text(">100mm").foregroundStyle(.red)
                        }
                        .font(.caption2.bold())
                    }

                    if let qa = viewModel.datum.activeQAReport {
                        Divider()
                        qaMetricRow(label: "Reference Model", value: qa.referenceFilename)
                        qaMetricRow(label: "Global RMS / P95", value: String(format: "%.1f / %.1f mm", qa.globalRMSMeters * 1000.0, qa.globalP95AbsMeters * 1000.0))
                        qaMetricRow(label: "Overall Coverage (PoC)", value: String(format: "%.0f%%", qa.overallCoveragePercentage * 100.0))
                        HStack(spacing: 8) {
                            Text("\(qa.verifiedCount) Verified").foregroundStyle(.green)
                            Text("\(qa.outOfToleranceCount) Out-of-Tol").foregroundStyle(.orange)
                            Text("\(qa.occludedCount) Occluded").foregroundStyle(.purple)
                            Text("\(qa.missingCount) Missing").foregroundStyle(.red)
                        }
                        .font(.caption2.bold())

                        ForEach(qa.elementResults.prefix(8)) { el in
                            HStack(spacing: 6) {
                                Text(el.name)
                                    .font(.caption2)
                                    .lineLimit(1)
                                Spacer()
                                Text(String(format: "%.1f mm", el.rmsDeviationMeters * 1000.0))
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(.secondary)
                                Text(el.status.rawValue)
                                    .font(.system(size: 9, weight: .bold))
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1)
                                    .background(statusColor(el.status).opacity(0.2), in: Capsule())
                                    .foregroundStyle(statusColor(el.status))
                            }
                        }

                        if let csvURL = state.exportedLOACSVURL {
                            ShareLink(item: csvURL) {
                                Label("Share LOA CSV Report", systemImage: "square.and.arrow.up")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }
                    }
                } else {
                    Text("Attach a 3D Reference IFC in Tab 2 (Datum) to run normal-weighted Scan-vs-BIM deviation, USIBD LOA 10–50 grading, occlusion-aware PoC, and automatic Pset_ScanToBIMAccuracy export.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Button("Go to Datum Tab") {
                        onSelectTool(.datum)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }
            .padding(10)
            .background(Color(.tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 10))
        }
    }

    private func topologyLegendDot(color: Color, label: String) -> some View {
        HStack(spacing: 3) {
            Circle()
                .fill(color)
                .frame(width: 7, height: 7)
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }

    private func statusColor(_ status: ElementCoverageStatus) -> Color {
        switch status {
        case .verified: .green
        case .outOfTolerance: .orange
        case .occluded: .purple
        case .missing: .red
        }
    }

    private func qaMetricRow(label: String, value: String, accent: Color = .primary) -> some View {
        HStack {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.caption2.bold().monospacedDigit())
                .foregroundStyle(accent)
        }
    }
}
