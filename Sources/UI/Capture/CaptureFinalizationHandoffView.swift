import SwiftUI

/// Unified HPS-styled live step-by-step capture processing readout and Stage 1 -> Stage 2
/// directional MEP handoff screen for `RoomPlan Pass`, `LiDAR Cloud`, and `Object Capture`.
struct CaptureFinalizationHandoffView: View {
    let phase: CaptureFinalizationPhase
    let isAppendingMEP: Bool
    let isCommitting: Bool
    let didAutoPauseForBudget: Bool
    @Binding var scanName: String
    @Binding var jobsite: JobsiteMetadata
    let onSkipBeautify: () -> Void
    let onSaveAndStartMEP: () -> Void
    let onSaveAndOpenViewer: () -> Void
    let onDiscardAndRescan: () -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    switch phase {
                    case .idle:
                        EmptyView()
                    case let .processing(mode, startedAt, steps, canSkipBeautify):
                        processingContent(
                            mode: mode,
                            startedAt: startedAt,
                            steps: steps,
                            canSkipBeautify: canSkipBeautify
                        )
                    case let .readyForHandoff(summary, steps):
                        handoffContent(summary: summary, steps: steps)
                    case let .failed(mode, message):
                        failedContent(mode: mode, message: message)
                    }
                }
                .padding(16)
            }
            .navigationTitle(navigationTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(isProcessing ? "Cancel" : "Discard & Rescan", role: .destructive) {
                        onDiscardAndRescan()
                    }
                    .disabled(isCommitting)
                }
            }
        }
        .interactiveDismissDisabled(isProcessing || isCommitting)
        .presentationDetents([.medium, .large])
    }

    private var isProcessing: Bool {
        if case .processing = phase { return true }
        return false
    }

    private var navigationTitle: String {
        switch phase {
        case .idle:
            "Capture"
        case let .processing(mode, _, _, _):
            "Finalizing \(mode.rawValue)"
        case let .readyForHandoff(summary, _):
            if isAppendingMEP {
                "Merge LiDAR MEP Pass"
            } else if summary.mode == .roomPlanPass {
                "Stage 1 Envelope Ready"
            } else {
                "Save Field Capture"
            }
        case let .failed(mode, _):
            "\(mode.rawValue) Incomplete"
        }
    }

    private func processingContent(
        mode: CaptureSessionMode,
        startedAt: Date,
        steps: [CaptureFinalizationStep],
        canSkipBeautify: Bool
    ) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                ProgressView()
                    .tint(FieldPalette.sodiumAmber)
                    .scaleEffect(1.15)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Finalizing \(mode.rawValue)…")
                        .font(.headline)
                    TimelineView(.periodic(from: startedAt, by: 0.2)) { ctx in
                        let elapsed = max(0, ctx.date.timeIntervalSince(startedAt))
                        Text(String(format: "Elapsed %.1f s · Usually completes in 2–5 s", elapsed))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
            }
            .padding(12)
            .background(Color(.tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 12))

            stepsChecklistCard(steps: steps)

            if canSkipBeautify {
                Button(action: onSkipBeautify) {
                    Label("Use Live Room Draft Now", systemImage: "forward.fill")
                        .font(.subheadline.bold())
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.borderedProminent)
                .tint(FieldPalette.sodiumAmber)
                .foregroundStyle(.black)
                Text("Apple's Neural RoomBuilder is taking longer than expected. Tap above to finalize immediately with your live captured walls and openings.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func failedContent(mode: CaptureSessionMode, message: String) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.title2)
                    .foregroundStyle(FieldPalette.safetyVermilion)
                VStack(alignment: .leading, spacing: 4) {
                    Text("No \(mode.rawValue) Geometry Saved")
                        .font(.headline)
                    Text(message)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(FieldPalette.safetyVermilion.opacity(0.14), in: RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(FieldPalette.safetyVermilion.opacity(0.5), lineWidth: 1)
            )

            Button(action: onDiscardAndRescan) {
                Label("Return to Camera & Rescan", systemImage: "camera.rotate.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 46)
            }
            .buttonStyle(.borderedProminent)
            .tint(FieldPalette.sodiumAmber)
            .foregroundStyle(.black)
        }
    }

    private func handoffContent(summary: CaptureFinalizationSummary, steps: [CaptureFinalizationStep]) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            if didAutoPauseForBudget {
                Label("Capture auto-paused at the device's safe point budget to protect your scan.", systemImage: "checkmark.shield.fill")
                    .font(.caption.bold())
                    .foregroundStyle(FieldPalette.safetyVermilion)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(FieldPalette.safetyVermilion.opacity(0.14), in: RoundedRectangle(cornerRadius: 10))
            }

            scorecardGrid(summary: summary)

            VStack(alignment: .leading, spacing: 8) {
                Text(isAppendingMEP ? "Stage 2 MEP Merge Target" : "Capture Details")
                    .font(.caption.bold())
                    .foregroundStyle(.secondary)

                if !isAppendingMEP {
                    TextField("Capture Name (e.g. Mech Room 2B)", text: $scanName)
                        .textFieldStyle(.roundedBorder)
                    TextField("Project Name", text: $jobsite.projectName)
                        .textFieldStyle(.roundedBorder)
                    HStack(spacing: 8) {
                        TextField("Building / Level", text: $jobsite.buildingLevel)
                            .textFieldStyle(.roundedBorder)
                        TextField("Room / Zone", text: $jobsite.roomZone)
                            .textFieldStyle(.roundedBorder)
                    }
                    HStack {
                        Text("Primary Trade")
                            .font(.subheadline)
                        Spacer()
                        Picker("Primary Trade", selection: $jobsite.trade) {
                            ForEach(AECTrade.allCases) { trade in
                                Text(trade.rawValue).tag(trade)
                            }
                        }
                        .labelsHidden()
                    }
                }
                TextField("Field / Punch-List Notes", text: $jobsite.fieldNotes, axis: .vertical)
                    .lineLimit(2 ... 3)
                    .textFieldStyle(.roundedBorder)
            }
            .padding(12)
            .background(Color(.tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 12))

            directionalActionButtons(summary: summary)

            DisclosureGroup("Processing Breakdown (\(String(format: "%.1f s", summary.elapsedSeconds)))") {
                stepsChecklistCard(steps: steps)
                    .padding(.top, 6)
            }
            .font(.caption.bold())
            .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private func scorecardGrid(summary: CaptureFinalizationSummary) -> some View {
        let cols = [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)]
        LazyVGrid(columns: cols, spacing: 8) {
            if summary.mode == .roomPlanPass {
                statTile(label: "Walls & Slabs", value: "\(summary.wallCount)", accent: .primary)
                statTile(label: "Doors & Windows", value: "\(summary.openingCount)", accent: FieldPalette.laserCyan)
                statTile(label: "Fixtures / Casework", value: "\(summary.fixtureCount)", accent: .primary)
                let mapMB = Double(summary.worldMapBytes) / 1_048_576.0
                statTile(
                    label: "ARWorldMap Anchor",
                    value: summary.hasWorldMap ? String(format: "Ready (%.1f MB)", mapMB) : "Local Only",
                    accent: summary.hasWorldMap ? FieldPalette.laserEmerald : FieldPalette.safetyVermilion
                )
            } else if summary.mode == .objectCapture {
                statTile(label: "Shots Captured", value: "\(summary.keyframeCount)", accent: .primary)
                statTile(
                    label: "Deliverable",
                    value: summary.usdzURL != nil ? "USDZ Ready" : "Over-Capture Saved",
                    accent: FieldPalette.laserEmerald
                )
            } else {
                statTile(label: "Metric Points", value: summary.pointCount.formatted(), accent: FieldPalette.laserCyan)
                statTile(label: "Posed Photos", value: "\(summary.keyframeCount)", accent: .primary)
                statTile(label: "Mesh Triangles", value: summary.meshTriangleCount.formatted(), accent: .primary)
                statTile(
                    label: "RGB / Lighting",
                    value: summary.isTexturedMeshEligible ? "Optimal" : "Low-Light",
                    accent: summary.isTexturedMeshEligible ? FieldPalette.laserEmerald : FieldPalette.safetyVermilion
                )
            }
        }
    }

    private func statTile(label: String, value: String, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(.caption2.weight(.medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Text(value)
                .font(.subheadline.bold().monospacedDigit())
                .foregroundStyle(accent)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(Color(.tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 10))
    }

    private func directionalActionButtons(summary: CaptureFinalizationSummary) -> some View {
        VStack(spacing: 10) {
            if summary.mode == .roomPlanPass, !isAppendingMEP {
                Button(action: onSaveAndStartMEP) {
                    VStack(spacing: 2) {
                        HStack(spacing: 6) {
                            if isCommitting {
                                ProgressView().tint(.black)
                            } else {
                                Image(systemName: "point.3.connected.trianglepath.dotted")
                            }
                            Text(isCommitting ? "Saving Stage 1…" : "Save & Start Stage 2 MEP LiDAR (1cm)")
                                .font(.subheadline.bold())
                        }
                        Text(summary.hasWorldMap ? "Stays in room · Relocalizes into saved ARWorldMap" : "Starts high-density MEP LiDAR scan in this session")
                            .font(.caption2)
                            .opacity(0.82)
                    }
                    .frame(maxWidth: .infinity, minHeight: 50)
                }
                .buttonStyle(.borderedProminent)
                .tint(FieldPalette.sodiumAmber)
                .foregroundStyle(.black)
                .disabled(isCommitting)

                Button(action: onSaveAndOpenViewer) {
                    Label("Save & Open in 3D IFC Viewer", systemImage: "cube.transparent.fill")
                        .font(.subheadline.bold())
                        .frame(maxWidth: .infinity, minHeight: 46)
                }
                .buttonStyle(.bordered)
                .disabled(isCommitting)
            } else if isAppendingMEP {
                Button(action: onSaveAndOpenViewer) {
                    Label(
                        isCommitting ? "Merging MEP Pass…" : "Merge MEP Pass & Open in 3D Viewer",
                        systemImage: "arrow.triangle.merge"
                    )
                    .font(.subheadline.bold())
                    .frame(maxWidth: .infinity, minHeight: 48)
                }
                .buttonStyle(.borderedProminent)
                .tint(FieldPalette.sodiumAmber)
                .foregroundStyle(.black)
                .disabled(isCommitting)
            } else {
                if let usdz = summary.usdzURL {
                    ShareLink(item: usdz) {
                        Label("Share Equipment USDZ", systemImage: "square.and.arrow.up")
                            .font(.subheadline.bold())
                            .frame(maxWidth: .infinity, minHeight: 46)
                    }
                    .buttonStyle(.bordered)
                }
                Button(action: onSaveAndOpenViewer) {
                    Label(
                        isCommitting ? "Saving…" : "Save & Open in 3D IFC Viewer",
                        systemImage: "checkmark.circle.fill"
                    )
                    .font(.subheadline.bold())
                    .frame(maxWidth: .infinity, minHeight: 48)
                }
                .buttonStyle(.borderedProminent)
                .tint(FieldPalette.sodiumAmber)
                .foregroundStyle(.black)
                .disabled(isCommitting || summary.pointCount == 0)
            }
        }
    }

    private func stepsChecklistCard(steps: [CaptureFinalizationStep]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(steps) { step in
                HStack(alignment: .top, spacing: 10) {
                    stepIcon(for: step.status)
                        .frame(width: 20, height: 20)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(step.title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(step.status == .pending ? .secondary : .primary)
                        if !step.detail.isEmpty {
                            Text(step.detail)
                                .font(.caption)
                                .foregroundStyle(step.status == .warning ? FieldPalette.safetyVermilion : .secondary)
                        }
                    }
                    Spacer()
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
    }

    @ViewBuilder
    private func stepIcon(for status: CaptureStepStatus) -> some View {
        switch status {
        case .pending:
            Circle()
                .fill(Color.secondary.opacity(0.35))
                .frame(width: 10, height: 10)
        case .active:
            ProgressView()
                .scaleEffect(0.75)
                .tint(FieldPalette.laserCyan)
        case .completed:
            Image(systemName: "checkmark.circle.fill")
                .font(.subheadline)
                .foregroundStyle(FieldPalette.laserEmerald)
        case .warning:
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.subheadline)
                .foregroundStyle(FieldPalette.safetyVermilion)
        }
    }
}
