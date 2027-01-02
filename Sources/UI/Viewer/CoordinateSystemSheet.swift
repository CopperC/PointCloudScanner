import SwiftUI
import UIKit

/// Field & BIM coordinator sheet for editing a scan's first-class OGC WKT2 (`ISO 19162:2019`) CRS,
/// IFC4 `IfcMapConversion`, Revit Shared Coordinates, Control Points, and Forma LMV 4×4 transform matrix.
public struct CoordinateSystemSheet: View {
    @Environment(\.dismiss) private var dismiss

    @State private var draft: SpatialReferenceSystem
    @State private var copiedWKT2 = false
    @State private var solveSummary: String?
    @State private var solveError: String?

    let onSave: (SpatialReferenceSystem) -> Void
    let onRequestPickControlPoint: (SpatialReferenceSystem) -> Void

    public init(
        spatialReference: SpatialReferenceSystem,
        onSave: @escaping (SpatialReferenceSystem) -> Void,
        onRequestPickControlPoint: @escaping (SpatialReferenceSystem) -> Void
    ) {
        _draft = State(initialValue: spatialReference)
        self.onSave = onSave
        self.onRequestPickControlPoint = onRequestPickControlPoint
    }

    private var validation: WKT2ValidationResult {
        WKT2Validator.validate(draft.wkt2)
    }

    public var body: some View {
        NavigationStack {
            Form {
                crsDefinitionSection
                mapConversionSection
                controlPointsSection
                lmvMatrixSection
            }
            .navigationTitle("CRS & Datum Alignment")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        onSave(draft)
                        dismiss()
                    }
                    .bold()
                    .disabled(!validation.isValid)
                }
            }
        }
    }

    private var crsDefinitionSection: some View {
        Section("OGC WKT2 Coordinate Reference System") {
            Picker("Preset", selection: Binding(
                get: { draft.preset },
                set: { newPreset in
                    draft.applyPreset(newPreset)
                }
            )) {
                ForEach(CRSPreset.allCases) { preset in
                    Text(preset.displayName).tag(preset)
                }
            }

            TextField("CRS Name", text: $draft.name)
            HStack {
                Text("EPSG Code")
                Spacer()
                TextField("Local (none)", text: Binding(
                    get: { draft.epsgCode ?? "" },
                    set: { draft.epsgCode = $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : $0 }
                ))
                .multilineTextAlignment(.trailing)
                .font(.subheadline.monospaced())
            }
            TextField("Vertical Datum", text: $draft.verticalDatum)
            Picker("Linear Unit", selection: $draft.linearUnit) {
                ForEach(CRSLinearUnit.allCases) { unit in
                    Text(unit.displayName).tag(unit)
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Image(systemName: validation.isValid ? "checkmark.seal.fill" : "exclamationmark.triangle.fill")
                        .foregroundStyle(validation.isValid ? FieldPalette.laserEmerald : FieldPalette.safetyVermilion)
                    Text(validation.message)
                        .font(.caption.bold())
                        .foregroundStyle(validation.isValid ? FieldPalette.laserEmerald : FieldPalette.safetyVermilion)
                    Spacer()
                    Button {
                        UIPasteboard.general.string = draft.wkt2
                        copiedWKT2 = true
                    } label: {
                        Label(copiedWKT2 ? "Copied" : "Copy WKT2", systemImage: copiedWKT2 ? "checkmark" : "doc.on.doc")
                            .font(.caption2.bold())
                    }
                    .buttonStyle(.borderless)
                }

                TextEditor(text: $draft.wkt2)
                    .font(.caption2.monospaced())
                    .frame(minHeight: 110)
                    .padding(6)
                    .background(Color(.tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 8))
            }

            LabeledContent("Source Frame", value: "ARKit Y-Up (m)")
                .font(.caption)
                .foregroundStyle(.secondary)
            LabeledContent("BIM / CAD Frame", value: "Z-Up Right-Handed (\(draft.linearUnit.symbol))")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var mapConversionSection: some View {
        let unitSym = draft.linearUnit.symbol
        return Section("IFC4 IfcMapConversion & True North") {
            Picker("LoGeoRef Level", selection: $draft.loGeoRefLevel) {
                ForEach(LoGeoRefLevel.allCases) { level in
                    Text(level.shortCode).tag(level)
                }
            }

            numericRow(label: "Eastings (E₀)", value: $draft.mapConversion.eastings, suffix: unitSym)
            numericRow(label: "Northings (N₀)", value: $draft.mapConversion.northings, suffix: unitSym)
            numericRow(label: "Orthogonal Height (H₀)", value: $draft.mapConversion.orthogonalHeight, suffix: unitSym)

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Angle to True North")
                    Spacer()
                    Text(String(format: "%.2f°", draft.mapConversion.trueNorthAzimuthDegrees))
                        .font(.subheadline.bold().monospacedDigit())
                        .foregroundStyle(.tint)
                }
                Slider(
                    value: Binding(
                        get: { draft.mapConversion.trueNorthAzimuthDegrees },
                        set: { deg in
                            draft.mapConversion.trueNorthAzimuthDegrees = deg
                            if draft.loGeoRefLevel == .loGeoRef10 {
                                draft.loGeoRefLevel = .loGeoRef30
                            }
                        }
                    ),
                    in: 0 ... 360,
                    step: 0.25
                )
                HStack {
                    Text(String(format: "XAxisAbscissa: %.5f", draft.mapConversion.xAxisAbscissa))
                    Spacer()
                    Text(String(format: "XAxisOrdinate: %.5f", draft.mapConversion.xAxisOrdinate))
                }
                .font(.caption2.monospacedDigit())
                .foregroundStyle(.secondary)
            }

            numericRow(label: "Scale", value: $draft.mapConversion.scale, suffix: "×", precision: 6)

            TextField("Alignment / Survey Notes", text: $draft.notes, axis: .vertical)
                .lineLimit(2 ... 3)
        }
    }

    private var controlPointsSection: some View {
        let unitSym = draft.linearUnit.symbol
        return Section("Control Point Registration (\(draft.controlPoints.count))") {
            Button {
                let copy = draft
                dismiss()
                onRequestPickControlPoint(copy)
            } label: {
                Label("Pick Control Point in 3D", systemImage: "scope")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)

            ForEach($draft.controlPoints) { $cp in
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Toggle(isOn: $cp.isEnabled) {
                            TextField("Label", text: $cp.label)
                                .font(.subheadline.bold())
                        }
                        if let res = cp.residualMeters {
                            Text(String(format: "%.1f mm", res * 1000))
                                .font(.caption2.bold().monospacedDigit())
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background((res < 0.01 ? FieldPalette.laserEmerald : FieldPalette.safetyVermilion).opacity(0.2), in: Capsule())
                                .foregroundStyle(res < 0.01 ? FieldPalette.laserEmerald : FieldPalette.safetyVermilion)
                        }
                    }

                    let zUp = cp.localZUpMeters
                    Text(String(format: "Local Z-Up: (%.3f, %.3f, %.3f) m", zUp.x, zUp.y, zUp.z))
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)

                    numericRow(label: "Target E", value: $cp.targetEasting, suffix: unitSym)
                    numericRow(label: "Target N", value: $cp.targetNorthing, suffix: unitSym)
                    numericRow(label: "Target Elev", value: $cp.targetElevation, suffix: unitSym)
                }
                .padding(.vertical, 4)
            }
            .onDelete { offsets in
                draft.controlPoints.remove(atOffsets: offsets)
            }

            HStack(spacing: 10) {
                Button {
                    runRegistrationSolve()
                } label: {
                    Label("Solve Rigid Transform", systemImage: "function")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .disabled(draft.controlPoints.filter(\.isEnabled).isEmpty)

                Button("Reset Local", role: .destructive) {
                    draft.mapConversion = IFCMapConversion()
                    draft.registrationRMSMeters = nil
                    draft.loGeoRefLevel = .loGeoRef10
                    for i in 0 ..< draft.controlPoints.count {
                        draft.controlPoints[i].residualMeters = nil
                    }
                    solveSummary = "Reset to local identity transform (LoGeoRef10)."
                    solveError = nil
                }
                .buttonStyle(.bordered)
            }

            if let solveSummary {
                Text(solveSummary)
                    .font(.caption)
                    .foregroundStyle(.green)
            }
            if let solveError {
                Text(solveError)
                    .font(.caption)
                    .foregroundStyle(.red)
            }
        }
    }

    private var lmvMatrixSection: some View {
        let m = draft.zUpToTargetMatrix4x4()
        return Section("Forma LMV / APS 4×4 Transform") {
            DisclosureGroup("Column-Major refPointTransform (Float64)") {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(0 ..< 4, id: \.self) { row in
                        Text(
                            String(
                                format: "[%10.4f, %10.4f, %10.4f, %12.3f]",
                                m[row],
                                m[4 + row],
                                m[8 + row],
                                m[12 + row]
                            )
                        )
                        .font(.caption2.monospaced())
                    }
                }
                .padding(.top, 4)
            }
            .font(.caption.bold())
            if let rms = draft.registrationRMSMeters {
                LabeledContent("Registered 3D RMS", value: String(format: "%.2f mm", rms * 1000))
                    .font(.caption)
            }
        }
    }

    private func numericRow(
        label: String,
        value: Binding<Double>,
        suffix: String,
        precision: Int = 3
    ) -> some View {
        HStack {
            Text(label)
                .font(.subheadline)
            Spacer()
            TextField("0", value: value, format: .number.precision(.fractionLength(precision)))
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .font(.subheadline.monospacedDigit())
                .frame(maxWidth: 150)
            Text(suffix)
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(width: 30, alignment: .leading)
        }
    }

    private func runRegistrationSolve() {
        do {
            let result = try ControlPointRegistrationSolver.solve(
                controlPoints: draft.controlPoints,
                linearUnit: draft.linearUnit,
                fallbackAzimuthDegrees: draft.mapConversion.trueNorthAzimuthDegrees
            )
            draft.mapConversion = result.conversion
            draft.registrationRMSMeters = result.rms3DMeters
            let activeCount = draft.controlPoints.filter(\.isEnabled).count
            draft.loGeoRefLevel = activeCount >= 2 ? .loGeoRef50 : .loGeoRef30
            for i in 0 ..< draft.controlPoints.count {
                let id = draft.controlPoints[i].id
                draft.controlPoints[i].residualMeters = result.perPointResidualsMeters[id]
            }
            solveSummary = String(
                format: "Solved (%d pts): H-RMS %.2f mm • V-RMS %.2f mm • Azimuth %.2f°",
                activeCount,
                result.horizontalRMSMeters * 1000,
                result.verticalRMSMeters * 1000,
                result.conversion.trueNorthAzimuthDegrees
            )
            solveError = nil
        } catch {
            solveError = error.localizedDescription
            solveSummary = nil
        }
    }
}
