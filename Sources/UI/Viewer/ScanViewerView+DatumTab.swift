import SwiftUI

struct DatumTabInspectorView: View {
    @Bindable var datum: DatumAlignmentSession
    let onOpenCRSSheet: () -> Void
    let onStartPickControlPoint: () -> Void
    let onOpenReferenceIFCImporter: () -> Void
    let onOpenTemplatesSheet: () -> Void
    let onPresentReport: (ActivityReport) -> Void

    var body: some View {
        let crs = datum.activeSpatialReference
        let validation = WKT2Validator.validate(crs.wkt2)
        let mc = crs.mapConversion

        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label("Coordinate Reference System", systemImage: "globe.americas.fill")
                        .font(.caption.bold())
                        .foregroundStyle(.tint)
                    Spacer()
                    Text(crs.isAligned ? "Aligned" : "Local")
                        .font(.caption2.bold())
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background((crs.isAligned ? FieldPalette.laserEmerald : FieldPalette.safetyVermilion).opacity(0.2), in: Capsule())
                        .foregroundStyle(crs.isAligned ? FieldPalette.laserEmerald : FieldPalette.safetyVermilion)
                }

                Text(crs.name)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(2)

                HStack(spacing: 8) {
                    Text(crs.shortBadge)
                        .font(.caption2.bold().monospaced())
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.accentColor.opacity(0.16), in: Capsule())
                    Text(crs.loGeoRefLevel.shortCode)
                        .font(.caption2.bold().monospaced())
                        .foregroundStyle(.secondary)
                    Spacer()
                    Label(validation.isValid ? "WKT2 Valid" : "WKT2 Issue", systemImage: validation.isValid ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                        .font(.caption2.bold())
                        .foregroundStyle(validation.isValid ? .green : .red)
                }

                Divider()

                VStack(alignment: .leading, spacing: 4) {
                    datumMetricRow(label: "True North Azimuth", value: String(format: "%.2f°", mc.trueNorthAzimuthDegrees))
                    datumMetricRow(label: "Eastings (E)", value: String(format: "%.3f %@", mc.eastings, crs.linearUnit.symbol))
                    datumMetricRow(label: "Northings (N)", value: String(format: "%.3f %@", mc.northings, crs.linearUnit.symbol))
                    datumMetricRow(label: "Orthogonal Height", value: String(format: "%.3f %@", mc.orthogonalHeight, crs.linearUnit.symbol))
                    datumMetricRow(label: "Scale", value: String(format: "%.6f", mc.scale))
                }

                Button(action: onOpenCRSSheet) {
                    Label("Configure CRS & Datum", systemImage: "slider.horizontal.3")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
            }
            .padding(10)
            .background(Color(.tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 10))

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label("Survey Control Points", systemImage: "scope")
                        .font(.caption.bold())
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("\(crs.controlPoints.count) pts")
                        .font(.caption2.bold().monospacedDigit())
                        .foregroundStyle(.secondary)
                }

                if let rms = crs.registrationRMSMeters {
                    Text(String(format: "Last Helmert 3D RMS Residual: %.1f mm", rms * 1000.0))
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.green)
                } else {
                    Text("Pick benchmark corners or grid intersections in 3D to solve a rigid Helmert transform onto project coordinates.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }

                Button(action: onStartPickControlPoint) {
                    Label("Pick Control Point in 3D", systemImage: "plus.viewfinder")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
            .padding(10)
            .background(Color(.tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 10))

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label("3D Reference IFC & Auto-Alignment", systemImage: "cube.transparent.fill")
                        .font(.caption.bold())
                        .foregroundStyle(.tint)
                    Spacer()
                    if let ref = datum.activeReferenceBIM {
                        Text("\(ref.elements.count) elems")
                            .font(.caption2.bold().monospacedDigit())
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.green.opacity(0.2), in: Capsule())
                            .foregroundStyle(.green)
                    }
                }

                if let ref = datum.activeReferenceBIM {
                    Text("\(ref.sourceFilename) • \(ref.totalTriangleCount.formatted()) tris • \(ref.schemaTarget.rawValue)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)

                    if let align = datum.lastAlignmentResult {
                        Text(
                            align.didImprove
                                ? String(format: "Aligned: %.1f → %.1f mm RMS • yaw %.1f° • shift %.2f m", align.beforeRMSmm, align.afterRMSmm, align.yawDeltaDegrees, align.translationDeltaMeters)
                                : String(format: "Already aligned: %.1f mm RMS (%.0f%% inliers)", align.beforeRMSmm, align.inlierRatio * 100.0)
                        )
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(align.didImprove ? .green : .secondary)
                    }

                    Button {
                        Task {
                            if let align = await datum.runScanToBIMAutoAlignmentAsync() {
                                onPresentReport(ActivityReport(
                                    title: "Scan-to-IFC Auto-Alignment",
                                    subtitle: "Coarse PCA + fine Point-to-Plane ICP against \(ref.sourceFilename)",
                                    icon: "arrow.triangle.2.circlepath",
                                    outcome: align.didImprove ? .completed : .noChange,
                                    metrics: [
                                        ActivityReportMetric(label: "RMS Before → After", value: String(format: "%.1f → %.1f mm", align.beforeRMSmm, align.afterRMSmm)),
                                        ActivityReportMetric(label: "Yaw / Shift", value: String(format: "%.1f° · %.2f m", align.yawDeltaDegrees, align.translationDeltaMeters)),
                                        ActivityReportMetric(label: "Inliers", value: String(format: "%.0f%%", align.inlierRatio * 100.0)),
                                        ActivityReportMetric(label: "Elapsed", value: String(format: "%.2f s", align.elapsedSeconds)),
                                    ],
                                    details: [
                                        align.didImprove
                                            ? String(format: "Aligned scan to %@ (RMS improved %.1f → %.1f mm).", ref.sourceFilename, align.beforeRMSmm, align.afterRMSmm)
                                            : String(format: "Scan was already aligned within %.1f mm RMS; preserved existing placement.", align.beforeRMSmm),
                                        "Matched \(Int((align.inlierRatio * 100.0).rounded()))% of scan points against \(ref.elements.count) reference IFC elements.",
                                    ],
                                    nextStep: "Open Tab 4 (Verify → QA / LOA) to grade USIBD LOA 10–50 and inspect the 3D Deviation Heatmap."
                                ))
                            }
                        }
                    } label: {
                        Label(datum.isAligning ? "Aligning…" : "Auto-Align Scan to IFC (ICP)", systemImage: "arrow.triangle.2.circlepath")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    .disabled(datum.isAligning)
                } else {
                    Text("Import one .ifc file to load both its Contracted Schema Template (Model) and 3D Reference BIM Geometry for PCA + Point-to-Plane ICP alignment.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }

                HStack(spacing: 8) {
                    Button(action: onOpenReferenceIFCImporter) {
                        Label(datum.activeReferenceBIM == nil ? "Attach Reference IFC" : "Replace IFC", systemImage: "doc.badge.plus")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)

                    Button(action: onOpenTemplatesSheet) {
                        Label("Templates", systemImage: "doc.badge.gearshape")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }
            .padding(10)
            .background(Color(.tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 10))
        }
    }

    private func datumMetricRow(label: String, value: String) -> some View {
        HStack {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.caption2.monospacedDigit().weight(.medium))
        }
    }
}
