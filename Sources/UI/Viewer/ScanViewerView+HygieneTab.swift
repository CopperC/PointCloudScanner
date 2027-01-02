import SwiftUI

struct HygieneTabInspectorView: View {
    @Bindable var hygiene: HygieneConditioningSession
    let metadata: ScanMetadata
    let hasClassifiedGroups: Bool
    let hasKeyframes: Bool
    let statusMessage: String?
    @Binding var state: HygieneTabState
    let onResumeCapture: () -> Void
    let onViewMeshInVerify: () -> Void
    let onPresentReport: (ActivityReport) -> Void

    var body: some View {
        let b = metadata.bounds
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
                        state.autoCleanupPreview = hygiene.previewIntegrityAutoCleanup(config: state.autoCleanupConfig)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)

                    Button {
                        let cfg = state.autoCleanupConfig
                        Task {
                            if let report = await hygiene.runIntegrityAutoCleanupAsync(config: cfg) {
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
                        }
                    } label: {
                        Label(hygiene.isProcessing ? "Cleaning…" : "Run Auto-Cleanup", systemImage: "sparkles")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    .disabled(hygiene.isProcessing)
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
                Text("Drag the 6 colored 3D handles directly on the cloud with finger or Apple Pencil, or fine-tune below.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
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

            if hasClassifiedGroups {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Authored IFC Element Bounds on Crop")
                        .font(.caption.bold())
                        .foregroundStyle(.secondary)
                    Picker("IFC Bounds Policy", selection: $state.postCropBoundsPolicy) {
                        ForEach(PostCropBIMBoundsPolicy.allCases) { policy in
                            Text(policy.shortTitle).tag(policy)
                        }
                    }
                    .pickerStyle(.segmented)
                    Text(
                        state.postCropBoundsPolicy == .lockAuthoredIntent
                            ? "Preserves engineered/snapped wall extents when interior points are cropped."
                            : "Tightens surviving planar IFC bounds & quantities to remaining inlier points."
                    )
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                }
            }

            HStack(spacing: 10) {
                Button {
                    let opts = ProcessingOptions(
                        minimumConfidence: state.filterConfidence,
                        cropBox: state.cropBox,
                        enableOutlierRemoval: state.enableOutlierRemoval,
                        outlierVoxelSize: max(0.08, metadata.voxelSizeMeters * 2.5),
                        outlierMinNeighbors: state.outlierMinNeighbors
                    )
                    let policy = state.postCropBoundsPolicy
                    Task {
                        await hygiene.applyProcessingAsync(options: opts, boundsPolicy: policy)
                        state.cropEnabled = false
                    }
                } label: {
                    Label(hygiene.isProcessing ? "Applying…" : "Apply Edits", systemImage: "checkmark.circle.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .disabled(hygiene.isProcessing)

                Button(role: .destructive) {
                    hygiene.resetActiveScanToRaw()
                    state.cropEnabled = false
                } label: {
                    Text("Reset Raw")
                }
                .buttonStyle(.bordered)
                .disabled(metadata.editedPointCount == metadata.rawPointCount && !hasClassifiedGroups)
            }

            if let statusMessage {
                Text(statusMessage)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder
    private var captureQualityCard: some View {
        let quality = metadata.captureQuality
        if quality != nil || hygiene.hasSavedWorldMap {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Label("Capture Quality Scorecard", systemImage: "waveform.path.ecg")
                        .font(.caption.bold())
                        .foregroundStyle(.secondary)
                    Spacer()
                    if hygiene.hasSavedWorldMap {
                        let isEnvelope = metadata.captureQuality?.isRoomPlanEnvelopeOnly == true
                        Button(action: onResumeCapture) {
                            Label(
                                isEnvelope ? "Add MEP LiDAR" : "Resume",
                                systemImage: isEnvelope ? "point.3.connected.trianglepath.dotted" : "arrow.triangle.2.circlepath.camera"
                            )
                            .font(.caption2.bold())
                        }
                        .buttonStyle(.borderedProminent)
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
                            .foregroundStyle(q.isTexturedMeshEligible ? FieldPalette.laserEmerald : FieldPalette.safetyVermilion)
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
                    Task {
                        if let r = await hygiene.runSubmapLoopClosureStitchAsync() {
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
                    }
                } label: {
                    Label(hygiene.isProcessing ? "Stitching…" : "Run Submap Loop-Closure Stitch", systemImage: "point.3.connected.trianglepath.dotted")
                        .font(.caption.bold())
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(hygiene.activePoints.count < 60000 || hygiene.isProcessing)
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
                if let mesh = hygiene.activeMesh {
                    Text("\(mesh.triangleCount.formatted()) tris")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }

            HStack(spacing: 8) {
                Button {
                    hygiene.ensureMeshAvailable()
                    onViewMeshInVerify()
                } label: {
                    Label("View Mesh", systemImage: "cube.transparent")
                        .font(.caption.bold())
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button {
                    hygiene.bakeActiveMeshTexture()
                } label: {
                    Label(
                        hygiene.isBakingTexture ? "Baking…" : "Bake UV",
                        systemImage: "photo.artframe"
                    )
                    .font(.caption.bold())
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .disabled(hygiene.isBakingTexture || !hasKeyframes)

                Button {
                    hygiene.runVisionPriorEnrichment()
                } label: {
                    Label(
                        hygiene.isRunningVisionPriors ? "Tagging…" : "Vision Tags",
                        systemImage: "sparkles"
                    )
                    .font(.caption.bold())
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(hygiene.isRunningVisionPriors || !hasKeyframes)
            }
        }
        .padding(10)
        .background(Color(.tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 10))
    }
}
