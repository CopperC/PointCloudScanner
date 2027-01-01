import SwiftUI

struct HygieneTabInspectorView: View {
    @Bindable var viewModel: ScanLibraryViewModel
    let scan: ScanMetadata
    @Binding var state: HygieneTabState
    let onResumeCapture: () -> Void
    let onViewMeshInVerify: () -> Void
    let onPresentReport: (ActivityReport) -> Void

    var body: some View {
        let b = scan.bounds
        let xSpan = max(b.maxX - b.minX, 0.5)
        let ySpan = max(b.maxY - b.minY, 0.5)
        let zSpan = max(b.maxZ - b.minZ, 0.5)

        VStack(alignment: .leading, spacing: 12) {
            captureQualityCard
            meshConditioningCard

            VStack(alignment: .leading, spacing: 8) {
                Label("Integrity Auto-Cleanup (Raw XYZ Preserved)", systemImage: "wand.and.stars")
                    .font(.caption.bold())
                    .foregroundStyle(.tint)

                Toggle("Strip Low-Confidence Ghosts", isOn: $state.autoCleanupConfig.stripLowConfidenceGhosts)
                    .font(.caption)
                Toggle("Preserve Thin Pipes / Conduits / Edges", isOn: $state.autoCleanupConfig.preserveThinLinearStructures)
                    .font(.caption)
                Toggle("Protect Classified Groups", isOn: $state.autoCleanupConfig.protectClassifiedPoints)
                    .font(.caption)

                HStack(spacing: 8) {
                    Button("Preview") {
                        state.autoCleanupPreview = viewModel.hygiene.previewIntegrityAutoCleanup(config: state.autoCleanupConfig)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)

                    Button {
                        if let report = viewModel.hygiene.runIntegrityAutoCleanup(config: state.autoCleanupConfig) {
                            state.autoCleanupPreview = report
                            let removed = report.removedGhostCount + report.removedIsolatedCount
                            onPresentReport(ActivityReport(
                                title: "Integrity Auto-Cleanup",
                                subtitle: "Survey-fidelity noise pass (0 raw XYZ coordinates altered)",
                                icon: "sparkles",
                                outcome: removed > 0 ? .completed : .noChange,
                                metrics: [
                                    ActivityReportMetric(label: "Points Kept", value: report.keptIndices.count.formatted()),
                                    ActivityReportMetric(label: "Noise Removed", value: "-\(removed.formatted())"),
                                    ActivityReportMetric(label: "Ghosts Stripped", value: "\(report.removedGhostCount.formatted())"),
                                    ActivityReportMetric(label: "Linear MEP Saved", value: "\(report.preservedLinearCount.formatted())"),
                                ],
                                details: [
                                    "Removed \(report.removedGhostCount.formatted()) low-confidence ghost points and \(report.removedIsolatedCount.formatted()) isolated speckles.",
                                    "Protected \(report.preservedLinearCount.formatted()) thin pipe/conduit/edge points and \(report.preservedClassifiedCount.formatted()) classified points.",
                                    "Immutable raw_points.bin preserved; tap Reset Raw anytime to revert.",
                                ],
                                nextStep: "Move to Tab 2 (Datum) to align CRS/Reference IFC, or Tab 3 (Model) to run Auto-Classify."
                            ))
                        }
                    } label: {
                        Label("Run Auto-Cleanup", systemImage: "sparkles")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                }

                if let report = state.autoCleanupPreview {
                    Text(
                        "Strips \(report.removedGhostCount) ghosts + \(report.removedIsolatedCount) speckle • Preserves \(report.preservedLinearCount) thin linear & \(report.preservedClassifiedCount) classified pts • 0 raw XYZ altered"
                    )
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                }
            }
            .padding(10)
            .background(Color(.tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 10))

            Divider()

            Toggle("Enable 3D Crop Box", isOn: $state.cropEnabled)
                .font(.subheadline.weight(.semibold))

            if state.cropEnabled {
                Group {
                    ViewerAxisSlider(label: "X Min", value: $state.cropMinX, range: (b.minX - 0.1) ... (b.minX + xSpan))
                    ViewerAxisSlider(label: "X Max", value: $state.cropMaxX, range: b.minX ... (b.maxX + 0.1))
                    ViewerAxisSlider(label: "Y Min (Height)", value: $state.cropMinY, range: (b.minY - 0.1) ... (b.minY + ySpan))
                    ViewerAxisSlider(label: "Y Max (Height)", value: $state.cropMaxY, range: b.minY ... (b.maxY + 0.1))
                    ViewerAxisSlider(label: "Z Min", value: $state.cropMinZ, range: (b.minZ - 0.1) ... (b.minZ + zSpan))
                    ViewerAxisSlider(label: "Z Max", value: $state.cropMaxZ, range: b.minZ ... (b.maxZ + 0.1))
                }
            }

            Divider()

            Text("Minimum LiDAR Confidence")
                .font(.caption.bold())
                .foregroundStyle(.secondary)
            Picker("Min Confidence", selection: $state.filterConfidence) {
                ForEach(ConfidenceLevel.allCases) { level in
                    Text(level.title).tag(level)
                }
            }
            .pickerStyle(.segmented)

            Toggle("Statistical Outlier Noise Removal", isOn: $state.enableOutlierRemoval)
                .font(.subheadline)

            if state.enableOutlierRemoval {
                Stepper("Min Neighbors: \(state.outlierMinNeighbors)", value: $state.outlierMinNeighbors, in: 2 ... 12)
                    .font(.subheadline)
            }

            HStack(spacing: 10) {
                Button {
                    let opts = ProcessingOptions(
                        minimumConfidence: state.filterConfidence,
                        cropBox: state.cropBox,
                        enableOutlierRemoval: state.enableOutlierRemoval,
                        outlierVoxelSize: max(0.08, scan.voxelSizeMeters * 2.5),
                        outlierMinNeighbors: state.outlierMinNeighbors
                    )
                    viewModel.hygiene.applyProcessing(options: opts)
                    state.cropEnabled = false
                } label: {
                    Label("Apply Edits", systemImage: "checkmark.circle.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)

                Button(role: .destructive) {
                    viewModel.hygiene.resetActiveScanToRaw()
                    state.cropEnabled = false
                } label: {
                    Text("Reset Raw")
                }
                .buttonStyle(.bordered)
                .disabled(scan.editedPointCount == scan.rawPointCount && viewModel.bim.activeGroups.isEmpty)
            }

            if let msg = viewModel.statusMessage {
                Text(msg)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder
    private var captureQualityCard: some View {
        let quality = (viewModel.selectedScan ?? scan).captureQuality
        if quality != nil || viewModel.hygiene.hasSavedWorldMap {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Label("Capture Quality Scorecard", systemImage: "waveform.path.ecg")
                        .font(.caption.bold())
                        .foregroundStyle(.secondary)
                    Spacer()
                    if viewModel.hygiene.hasSavedWorldMap {
                        Button(action: onResumeCapture) {
                            Label("Resume", systemImage: "arrow.triangle.2.circlepath.camera")
                                .font(.caption2.bold())
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.mini)
                    }
                }

                if let q = quality {
                    HStack(spacing: 8) {
                        Text(q.captureProfileName)
                            .font(.caption2.bold())
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.accentColor.opacity(0.18), in: Capsule())
                        Text(q.isTexturedMeshEligible ? "RGB Optimal" : "Low-Light RGB")
                            .font(.caption2.bold())
                            .foregroundStyle(q.isTexturedMeshEligible ? .green : .orange)
                        Spacer()
                        Text("\(q.flyingPixelsRejectedCount.formatted()) edge filtered")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    HStack(spacing: 10) {
                        if let carved = q.rayCarvedVoxelCount, carved > 0 {
                            Text("Ray-carved: \(carved.formatted())")
                        }
                        if let loops = q.loopClosureUpdatesCount, loops > 0 {
                            Text("Loop-closures: \(loops)")
                        }
                        if let before = q.submapStitchBeforeRMSmm, let after = q.submapStitchAfterRMSmm {
                            Text(String(format: "Stitch RMS: %.1f→%.1f mm", before, after))
                                .foregroundStyle(.green)
                        }
                        Spacer()
                    }
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
                }

                Button {
                    let report = viewModel.hygiene.runSubmapLoopClosureStitch()
                    if let r = report {
                        viewModel.statusMessage = r.didImprove
                            ? String(format: "Stitched %d submaps: %.1f → %.1f mm RMS", r.submapCount, r.beforeWallRMSmm, r.afterWallRMSmm)
                            : String(format: "Already tight: %.1f mm wall RMS", r.beforeWallRMSmm)
                        onPresentReport(ActivityReport(
                            title: "Submap Loop-Closure Stitch",
                            subtitle: "Point-to-Plane ICP + eigen-quaternion pose averaging",
                            icon: "point.3.connected.trianglepath.dotted",
                            outcome: r.didImprove ? .completed : .noChange,
                            metrics: [
                                ActivityReportMetric(label: "Submaps", value: "\(r.alignedPairCount) / \(r.submapCount)"),
                                ActivityReportMetric(label: "Wall RMS", value: String(format: "%.1f → %.1f mm", r.beforeWallRMSmm, r.afterWallRMSmm)),
                                ActivityReportMetric(label: "Elapsed", value: String(format: "%.2f s", r.elapsedSeconds)),
                                ActivityReportMetric(label: "Raw Backup", value: "Immutable"),
                            ],
                            details: [
                                r.didImprove
                                    ? String(format: "Reduced wall plane RMS drift from %.1f mm to %.1f mm across %d aligned submaps.", r.beforeWallRMSmm, r.afterWallRMSmm, r.alignedPairCount)
                                    : String(format: "Submaps were already tightly aligned at %.1f mm wall RMS; no pose shift needed.", r.beforeWallRMSmm),
                                "Saved stitched cloud to edited_points.bin while keeping raw_points.bin untouched.",
                            ],
                            nextStep: "Run Integrity Auto-Cleanup or advance to Tab 3 (Model) → Auto-Classify."
                        ))
                    }
                } label: {
                    Label("Run Submap Loop-Closure Stitch", systemImage: "point.3.connected.trianglepath.dotted")
                        .font(.caption.bold())
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(viewModel.hygiene.activePoints.count < 60000)
            }
            .padding(10)
            .background(Color(.tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 10))
        }
    }

    private var meshConditioningCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("Mesh & Visual Conditioning", systemImage: "cube.fill")
                    .font(.caption.bold())
                    .foregroundStyle(.secondary)
                Spacer()
                if let mesh = viewModel.hygiene.activeMesh {
                    Text("\(mesh.triangleCount.formatted()) tris")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }

            HStack(spacing: 8) {
                Button {
                    viewModel.hygiene.ensureMeshAvailable()
                    onViewMeshInVerify()
                } label: {
                    Label("View Mesh", systemImage: "cube.transparent")
                        .font(.caption.bold())
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button {
                    viewModel.hygiene.bakeActiveMeshTexture()
                } label: {
                    Label(
                        viewModel.hygiene.isBakingTexture ? "Baking…" : "Bake UV",
                        systemImage: "photo.artframe"
                    )
                    .font(.caption.bold())
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .disabled(viewModel.hygiene.isBakingTexture || viewModel.activeKeyframes.isEmpty)

                Button {
                    viewModel.hygiene.runVisionPriorEnrichment()
                } label: {
                    Label(
                        viewModel.hygiene.isRunningVisionPriors ? "Tagging…" : "Vision Tags",
                        systemImage: "sparkles"
                    )
                    .font(.caption.bold())
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(viewModel.hygiene.isRunningVisionPriors || viewModel.activeKeyframes.isEmpty)
            }
        }
        .padding(10)
        .background(Color(.tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 10))
    }
}
