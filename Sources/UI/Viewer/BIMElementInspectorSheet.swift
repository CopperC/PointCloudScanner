import RealityGeometryIFC
import SwiftUI
import UIKit

public struct BIMInspectorConfiguration: Sendable {
    public let unitSystem: MeasurementUnitSystem
    public let isReadOnly: Bool
    public let qaCounts: (openings: Int, penetrations: Int, edges: Int)
    public let floorElevationY: Float?
    public let jobsite: JobsiteMetadata

    public init(
        unitSystem: MeasurementUnitSystem,
        isReadOnly: Bool = false,
        qaCounts: (openings: Int, penetrations: Int, edges: Int) = (0, 0, 0),
        floorElevationY: Float? = nil,
        jobsite: JobsiteMetadata = JobsiteMetadata()
    ) {
        self.unitSystem = unitSystem
        self.isReadOnly = isReadOnly
        self.qaCounts = qaCounts
        self.floorElevationY = floorElevationY
        self.jobsite = jobsite
    }
}

/// Unified Autodesk IFC4 / Revit / APS Automation Readiness inspector for Walls, Floors, Ceilings,
/// Doors, Windows, Pipes, Conduits, Ducts, and Penetrations.
public struct BIMElementInspectorSheet: View {
    @Environment(\.dismiss) private var dismiss

    @State private var draftElement: BIMEditableElement
    @State private var draftName: String
    @State private var draftClass: SemanticClass
    @State private var draftProfile: IFCBIMProfile
    @State private var copiedGlobalID = false

    /// APS Infill field composer
    @State private var newInfillField = ""

    let config: BIMInspectorConfiguration
    let activeTemplate: IFCSchemaTemplate?
    let onSave: (BIMEditableElement, IFCBIMProfile, SemanticClass?) -> Void
    let onSwitchToEdit: (() -> Void)?

    public init(
        element: BIMEditableElement,
        profile: IFCBIMProfile,
        config: BIMInspectorConfiguration,
        activeTemplate: IFCSchemaTemplate? = nil,
        onSave: @escaping (BIMEditableElement, IFCBIMProfile, SemanticClass?) -> Void,
        onSwitchToEdit: (() -> Void)? = nil
    ) {
        _draftElement = State(initialValue: element)
        _draftName = State(initialValue: element.displayName)
        _draftClass = State(initialValue: element.semanticClass)
        _draftProfile = State(initialValue: profile)
        self.config = config
        self.activeTemplate = activeTemplate
        self.onSave = onSave
        self.onSwitchToEdit = onSwitchToEdit
    }

    private var valueContext: IFCValueContext {
        IFCValueContext(
            schemaTarget: draftProfile.schemaTarget,
            ifcEntity: draftProfile.ifcEntity,
            semanticClass: draftClass,
            unitSystem: config.unitSystem,
            activeTemplate: activeTemplate
        )
    }

    private var isWall: Bool { draftClass == .wall }
    private var isGroup: Bool {
        if case .group = draftElement { return true }
        return false
    }

    public var body: some View {
        NavigationStack {
            Form {
                if config.isReadOnly {
                    Section {
                        HStack(spacing: 8) {
                            Image(systemName: "eye.fill")
                                .foregroundStyle(.tint)
                            Text("Export Preview (Read-Only). Switch to Relate to edit IFC or APS infill fields.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                apsReadinessSection
                    .disabled(config.isReadOnly)

                identitySection
                    .disabled(config.isReadOnly)

                disciplineSection
                    .disabled(config.isReadOnly)

                customParametersSection
                    .disabled(config.isReadOnly)
            }
            .navigationTitle(config.isReadOnly ? "IFC Export Data" : "Edit IFC & APS Data")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(config.isReadOnly ? "Done" : "Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if config.isReadOnly {
                        if let onSwitchToEdit {
                            Button("Edit in Relate") {
                                dismiss()
                                onSwitchToEdit()
                            }
                            .bold()
                        }
                    } else {
                        Button("Save") {
                            saveDraft()
                        }
                        .bold()
                    }
                }
            }
        }
    }

    private var apsReadinessSection: some View {
        let hints = draftProfile.missingDataHints(for: draftClass)
        let allRequiredFilled = draftProfile.hasAllRequiredFieldsFilled(for: draftClass)

        return Section("BIM Data Readiness (Forma / APS)") {
            Picker("Authoring Intent", selection: $draftProfile.apsReadiness.authoringIntent) {
                ForEach(APSAuthoringIntent.allCases) { intent in
                    Text(intent.rawValue).tag(intent)
                }
            }

            Picker("BIM Data Status", selection: $draftProfile.apsReadiness.infillStatus) {
                ForEach(APSInfillStatus.allCases) { status in
                    Text(status.displayTitle).tag(status)
                }
            }

            if allRequiredFilled,
               draftProfile.apsReadiness.infillStatus != .fieldVerifiedReady,
               !config.isReadOnly {
                Button {
                    draftProfile.apsReadiness.infillStatus = .fieldVerifiedReady
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.seal.fill")
                            .foregroundStyle(.green)
                        Text("All required fields filled — Mark BIM Data Ready")
                            .font(.caption.bold())
                            .foregroundStyle(.green)
                        Spacer()
                    }
                    .padding(8)
                    .background(FieldPalette.laserEmerald.opacity(0.14), in: RoundedRectangle(cornerRadius: 8))
                }
                .buttonStyle(.plain)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(hints.isEmpty ? "All Required BIM Data Complete" : "Missing BIM Data Hints (\(hints.count))")
                    .font(.caption.bold())
                    .foregroundStyle(hints.isEmpty ? FieldPalette.laserEmerald : FieldPalette.safetyVermilion)

                if !hints.isEmpty {
                    ForEach(hints) { hint in
                        HStack(spacing: 8) {
                            Image(systemName: hint.isCustomNote ? "pin.fill" : "exclamationmark.triangle.fill")
                                .font(.caption2)
                                .foregroundStyle(hint.isCustomNote ? FieldPalette.laserCyan : FieldPalette.safetyVermilion)
                            Text("\(hint.category): \(hint.fieldName)")
                                .font(.caption)
                                .foregroundStyle(.primary)
                            Spacer()
                            if hint.isCustomNote, !config.isReadOnly {
                                Button(role: .destructive) {
                                    draftProfile.apsReadiness.fieldsNeedingInfill.removeAll { $0 == hint.fieldName }
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }

                if !config.isReadOnly {
                    HStack(spacing: 8) {
                        TextField("Add custom missing-data reminder…", text: $newInfillField)
                            .font(.caption)
                        Button("Add") {
                            let trimmed = newInfillField.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard !trimmed.isEmpty else { return }
                            if !draftProfile.apsReadiness.fieldsNeedingInfill.contains(trimmed) {
                                draftProfile.apsReadiness.fieldsNeedingInfill.append(trimmed)
                            }
                            newInfillField = ""
                        }
                        .font(.caption.bold())
                        .disabled(newInfillField.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                    .padding(.top, 2)
                }
            }

            TextField("Automation / Coordinator Notes", text: $draftProfile.apsReadiness.automationNotes, axis: .vertical)
                .lineLimit(2 ... 4)
        }
    }

    private var identitySection: some View {
        Section("IFC Identity & Spatial Hierarchy") {
            TextField("Element Name", text: $draftName)
                .font(.subheadline.weight(.medium))

            if !config.isReadOnly {
                Button {
                    draftName = IFCBIMProfile.defaultGroupName(
                        semanticClass: draftClass,
                        predefinedType: draftProfile.predefinedType,
                        mark: draftProfile.tag
                    )
                } label: {
                    Label("Apply Standard IFC Name", systemImage: "wand.and.stars")
                        .font(.caption)
                }
            }

            if isGroup, !config.isReadOnly {
                HStack {
                    Text("IFC Classification")
                    Spacer()
                    Menu {
                        ForEach(SemanticClass.allCases.filter { $0 != .unclassified }) { cls in
                            Button {
                                draftClass = cls
                            } label: {
                                Text(cls.title)
                                Text(cls.ifcEntity)
                                Image(systemName: draftClass == cls ? "checkmark" : cls.systemImage)
                            }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Text(draftClass.title)
                                .lineLimit(1)
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.caption2)
                        }
                        .foregroundStyle(.tint)
                    }
                }
                .onChange(of: draftClass) { _, newClass in
                    if case let .group(g) = draftElement {
                        draftProfile.reclassify(
                            to: newClass,
                            planeSummary: g.planeSummary,
                            jobsite: config.jobsite,
                            floorElevationY: config.floorElevationY
                        )
                    }
                }
            } else {
                LabeledContent("IFC Classification", value: draftClass.ifcDisplayTitle)
            }

            HStack {
                Text("IFC GlobalId")
                    .foregroundStyle(.secondary)
                Spacer()
                Text(draftProfile.globalId)
                    .font(.caption.monospaced())
                    .lineLimit(1)
                Button {
                    UIPasteboard.general.string = draftProfile.globalId
                    copiedGlobalID = true
                } label: {
                    Image(systemName: copiedGlobalID ? "checkmark" : "doc.on.doc")
                        .font(.caption)
                }
                .buttonStyle(.borderless)
            }

            Picker("Schema Target", selection: $draftProfile.schemaTarget) {
                ForEach(IFCSchemaTarget.allCases) { target in
                    Text(target.displayTitle).tag(target)
                }
            }

            LabeledContent("Primary Entity", value: draftProfile.ifcEntity)
            if let fallback = draftProfile.ifc2x3FallbackEntity {
                LabeledContent("IFC2x3 Fallback", value: fallback)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            StandardizedFieldPickerRow(
                label: "PredefinedType",
                value: $draftProfile.predefinedType,
                picklist: IFCStandardValueRegistry.picklist(for: .predefinedType, context: valueContext),
                isReadOnly: config.isReadOnly,
                allowEmpty: false,
                placeholder: "NOTDEFINED"
            )

            HStack {
                Text("Tag / Mark")
                Spacer()
                TextField("W-01", text: $draftProfile.tag)
                    .multilineTextAlignment(.trailing)
                    .onChange(of: draftProfile.tag) { _, newTag in
                        if var revit = draftProfile.revitWall {
                            revit.mark = newTag
                            draftProfile.revitWall = revit
                        }
                    }
            }

            StandardizedFieldPickerRow(
                label: "ObjectType",
                value: $draftProfile.objectType,
                picklist: IFCStandardValueRegistry.picklist(for: .objectType, context: valueContext),
                isReadOnly: config.isReadOnly,
                placeholder: "Family:Type"
            )
            StandardizedFieldPickerRow(
                label: "IfcBuilding",
                value: $draftProfile.spatialContainerBuilding,
                picklist: IFCStandardValueRegistry.picklist(for: .building, context: valueContext),
                isReadOnly: config.isReadOnly
            )
            StandardizedFieldPickerRow(
                label: "IfcBuildingStorey",
                value: $draftProfile.spatialContainerStorey,
                picklist: IFCStandardValueRegistry.picklist(for: .storey, context: valueContext),
                isReadOnly: config.isReadOnly
            )
            StandardizedFieldPickerRow(
                label: "Zone / Room",
                value: $draftProfile.spatialContainerZone,
                picklist: IFCStandardValueRegistry.picklist(for: .zone, context: valueContext),
                isReadOnly: config.isReadOnly
            )
        }
    }

    @ViewBuilder
    private var disciplineSection: some View {
        switch draftElement {
        case let .group(group):
            if group.planeSummary != nil {
                normalOrientationSection
            }
            if draftClass == .wall {
                revitWallSection(group)
                psetWallCommonSection
                wallQuantitiesSection(group)
            } else if draftClass == .floor || draftClass == .ceiling {
                slabCoveringSection(group)
            } else {
                genericGroupQASection(group)
            }
        case .opening, .penetration:
            openingSection
        case .mepRun:
            mepSection
        }
    }

    private var normalOrientationSection: some View {
        Section("Surface Normal & Extrusion Direction") {
            if case let .group(group) = draftElement, let summary = group.planeSummary {
                LabeledContent(
                    "Normal (+Z Solid Dir)",
                    value: String(format: "(%.2f, %.2f, %.2f)", summary.normalX, summary.normalY, summary.normalZ)
                )
                .font(.caption.monospacedDigit())
                Button {
                    var mutable = group
                    if var s = mutable.planeSummary {
                        s.flipNormal()
                        mutable.planeSummary = s
                        draftElement = .group(mutable)
                    }
                } label: {
                    Label("Flip Surface Normal & Extrusion", systemImage: "arrow.left.arrow.right")
                }
            }
        }
    }

    private func revitWallSection(_ group: PointGroup) -> some View {
        let revitBinding = Binding<RevitWallParameters>(
            get: { draftProfile.revitWall ?? RevitWallParameters(mark: draftProfile.tag) },
            set: { updated in
                draftProfile.revitWall = updated
                draftProfile.objectType = updated.revitObjectType
                draftProfile.tag = updated.mark
                if var common = draftProfile.wallCommon {
                    common.reference = updated.revitObjectType
                    draftProfile.wallCommon = common
                }
            }
        )

        return Section("Revit Wall Assembly & Constraints") {
            if !config.isReadOnly {
                Menu {
                    ForEach(RevitWallAssemblyPreset.allCases) { preset in
                        Button {
                            draftProfile.applyAssemblyPreset(preset)
                        } label: {
                            Text("\(preset.rawValue) (\(thicknessLabel(preset.nominalThicknessMeters)))")
                        }
                    }
                } label: {
                    Label("Apply Revit Wall Assembly Preset…", systemImage: "square.stack.3d.up")
                }
            }

            StandardizedFieldPickerRow(
                label: "Family Name",
                value: revitBinding.familyName,
                picklist: IFCStandardValueRegistry.picklist(for: .familyName, context: valueContext),
                isReadOnly: config.isReadOnly
            )
            StandardizedFieldPickerRow(
                label: "Type Name",
                value: revitBinding.typeName,
                picklist: IFCStandardValueRegistry.picklist(for: .typeName, context: valueContext),
                isReadOnly: config.isReadOnly
            )
            Picker("Location Line", selection: revitBinding.locationLine) {
                ForEach(RevitWallLocationLine.allCases) { loc in
                    Text(loc.rawValue).tag(loc)
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Nominal Thickness")
                    Spacer()
                    Text(thicknessLabel(revitBinding.wrappedValue.nominalThicknessMeters))
                        .font(.subheadline.bold().monospacedDigit())
                        .foregroundStyle(.tint)
                }
                Slider(value: revitBinding.nominalThicknessMeters, in: 0.05 ... 0.60, step: 0.005)
                if let measured = group.planeSummary?.depthThicknessMeters {
                    Text("Measured LiDAR slab depth: \(thicknessLabel(measured))")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }

            StandardizedFieldPickerRow(
                label: "Base Constraint",
                value: revitBinding.baseConstraintLevel,
                picklist: IFCStandardValueRegistry.picklist(for: .wallBaseConstraint, context: valueContext),
                isReadOnly: config.isReadOnly
            )
            StandardizedFieldPickerRow(
                label: "Top Constraint",
                value: revitBinding.topConstraint,
                picklist: IFCStandardValueRegistry.picklist(for: .wallTopConstraint, context: valueContext),
                isReadOnly: config.isReadOnly
            )
            LabeledContent("Unconnected Height", value: AECUnitFormatter.length(revitBinding.wrappedValue.unconnectedHeightMeters, system: config.unitSystem))
            TextField("Phase Created", text: revitBinding.phaseCreated)
            Toggle("Room Bounding", isOn: revitBinding.roomBounding)
            StandardizedFieldPickerRow(
                label: "Structural Material",
                value: revitBinding.structuralMaterial,
                picklist: IFCStandardValueRegistry.picklist(for: .wallMaterial, context: valueContext),
                isReadOnly: config.isReadOnly
            )
            TextField("Comments", text: revitBinding.comments, axis: .vertical)
                .lineLimit(2 ... 4)
        }
    }

    private var psetWallCommonSection: some View {
        let commonBinding = Binding<PsetWallCommon>(
            get: { draftProfile.wallCommon ?? PsetWallCommon(reference: draftProfile.objectType) },
            set: { updated in
                draftProfile.wallCommon = updated
                if var revit = draftProfile.revitWall {
                    revit.phaseCreated = updated.status.revitPhaseDefault
                    draftProfile.revitWall = revit
                }
            }
        )

        return Section("Pset_WallCommon (IFC4 Standard)") {
            TextField("Reference", text: commonBinding.reference)
            Picker("Status", selection: commonBinding.status) {
                ForEach(IFCElementStatus.allCases) { status in
                    Text(status.rawValue).tag(status)
                }
            }
            Toggle("IsExternal", isOn: commonBinding.isExternal)
            Toggle("LoadBearing", isOn: commonBinding.loadBearing)
            StandardizedFieldPickerRow(
                label: "FireRating",
                value: commonBinding.fireRating,
                picklist: IFCStandardValueRegistry.picklist(for: .fireRating, context: valueContext),
                isReadOnly: config.isReadOnly
            )
            StandardizedFieldPickerRow(
                label: "AcousticRating",
                value: commonBinding.acousticRating,
                picklist: IFCStandardValueRegistry.picklist(for: .acousticRating, context: valueContext),
                isReadOnly: config.isReadOnly
            )
            Toggle("Compartmentation", isOn: commonBinding.compartmentation)
            Toggle("ExtendToStructure", isOn: commonBinding.extendToStructure)
        }
    }

    private func wallQuantitiesSection(_ group: PointGroup) -> some View {
        let lengthM = group.planeSummary?.widthMeters ?? 0
        let heightM = group.planeSummary?.heightMeters ?? 0
        let thicknessM = draftProfile.revitWall?.nominalThicknessMeters ?? 0.1524
        let grossArea = lengthM * heightM
        let existingNetArea = draftProfile.wallQuantities?.netSideAreaSqM ?? grossArea
        let deducted = max(0, (draftProfile.wallQuantities?.grossSideAreaSqM ?? grossArea) - existingNetArea)
        let qto = QtoWallBaseQuantities.compute(
            lengthMeters: lengthM,
            heightMeters: heightM,
            widthMeters: thicknessM,
            scannedSlabDepthMeters: group.planeSummary?.depthThicknessMeters ?? 0,
            deductedOpeningAreaSqM: deducted
        )

        return Section("Qto_WallBaseQuantities & Scan QA") {
            LabeledContent("Length", value: AECUnitFormatter.length(qto.lengthMeters, system: config.unitSystem))
            LabeledContent("Height", value: AECUnitFormatter.length(qto.heightMeters, system: config.unitSystem))
            LabeledContent("Width (Thickness)", value: thicknessLabel(qto.widthMeters))
            LabeledContent("Gross Side Area", value: AECUnitFormatter.area(qto.grossSideAreaSqM, system: config.unitSystem))
            LabeledContent("Net Side Area", value: AECUnitFormatter.area(qto.netSideAreaSqM, system: config.unitSystem))
            LabeledContent("Gross / Net Volume", value: String(format: "%.2f / %.2f m³", qto.grossVolumeCubicM, qto.netVolumeCubicM))
            LabeledContent("Points", value: group.pointCount.formatted())
            if let rms = draftProfile.scanFlatnessRMSMeters {
                LabeledContent("Flatness RMS", value: String(format: "%.1f mm", rms * 1000))
            }
            if let plumb = draftProfile.scanPlumbDeviationDegrees {
                LabeledContent("Plumb Deviation", value: String(format: "%.2f°", plumb))
            }
            LabeledContent("Hosted Openings / Penetrations", value: "\(config.qaCounts.openings) / \(config.qaCounts.penetrations)")
            LabeledContent("Connected Edges", value: "\(config.qaCounts.edges)")
        }
    }

    private func slabCoveringSection(_ group: PointGroup) -> some View {
        let binding = Binding<IFCSlabCoveringParameters>(
            get: {
                draftProfile.slabCovering ?? IFCSlabCoveringParameters(
                    familyName: draftClass == .floor ? "Floor" : "Compound Ceiling",
                    typeName: draftClass == .floor ? "Generic 6\" Concrete" : "2'×4' ACT System",
                    nominalThicknessMeters: draftClass == .floor ? 0.1524 : 0.038,
                    areaSquareMeters: group.planeSummary?.areaSquareMeters ?? 0
                )
            },
            set: {
                draftProfile.slabCovering = $0
                draftProfile.objectType = $0.revitObjectType
            }
        )

        return Section(draftClass == .floor ? "IfcSlab / Revit Floor Parameters" : "IfcCovering / Revit Ceiling Parameters") {
            StandardizedFieldPickerRow(
                label: "Family Name",
                value: binding.familyName,
                picklist: IFCStandardValueRegistry.picklist(for: .familyName, context: valueContext),
                isReadOnly: config.isReadOnly
            )
            StandardizedFieldPickerRow(
                label: "Type Name",
                value: binding.typeName,
                picklist: IFCStandardValueRegistry.picklist(for: .typeName, context: valueContext),
                isReadOnly: config.isReadOnly
            )
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Nominal Thickness")
                    Spacer()
                    Text(thicknessLabel(binding.wrappedValue.nominalThicknessMeters))
                        .font(.subheadline.bold().monospacedDigit())
                }
                Slider(value: binding.nominalThicknessMeters, in: 0.01 ... 0.60, step: 0.005)
            }
            Picker("Status", selection: binding.status) {
                ForEach(IFCElementStatus.allCases) { s in Text(s.rawValue).tag(s) }
            }
            Toggle("IsExternal", isOn: binding.isExternal)
            Toggle("LoadBearing", isOn: binding.loadBearing)
            StandardizedFieldPickerRow(
                label: "Finish Material",
                value: binding.finishMaterial,
                picklist: IFCStandardValueRegistry.picklist(for: .slabFinishMaterial, context: valueContext),
                isReadOnly: config.isReadOnly
            )
            LabeledContent("Area", value: AECUnitFormatter.area(binding.wrappedValue.areaSquareMeters, system: config.unitSystem))
            if let aff = binding.wrappedValue.elevationAFFMeters {
                LabeledContent("Elevation AFF", value: AECUnitFormatter.length(aff, system: config.unitSystem))
            }
        }
    }

    private func genericGroupQASection(_ group: PointGroup) -> some View {
        Section("Geometry & Scan QA") {
            LabeledContent("Point Count", value: group.pointCount.formatted())
            if let summary = group.planeSummary {
                LabeledContent("Dimensions", value: "\(AECUnitFormatter.length(summary.widthMeters, system: config.unitSystem)) × \(AECUnitFormatter.length(summary.heightMeters, system: config.unitSystem))")
                LabeledContent("Area", value: AECUnitFormatter.area(summary.areaSquareMeters, system: config.unitSystem))
            }
        }
    }

    private var openingSection: some View {
        let binding = Binding<IFCOpeningParameters>(
            get: { draftProfile.opening ?? IFCOpeningParameters(familyName: "Opening", typeName: "Generic", hostWallName: "", widthMeters: 0, heightMeters: 0) },
            set: {
                draftProfile.opening = $0
                draftProfile.objectType = $0.revitObjectType
            }
        )

        return Section(binding.wrappedValue.isPenetration ? "IfcOpeningElement / Penetration Parameters" : "\(draftProfile.ifcEntity) Parameters") {
            StandardizedFieldPickerRow(
                label: "Family Name",
                value: binding.familyName,
                picklist: IFCStandardValueRegistry.picklist(for: .familyName, context: valueContext),
                isReadOnly: config.isReadOnly
            )
            StandardizedFieldPickerRow(
                label: "Type Name",
                value: binding.typeName,
                picklist: IFCStandardValueRegistry.picklist(for: .typeName, context: valueContext),
                isReadOnly: config.isReadOnly
            )
            LabeledContent("Host Wall", value: binding.wrappedValue.hostWallName)
            LabeledContent("Size (W × H)", value: "\(AECUnitFormatter.smallDimension(binding.wrappedValue.widthMeters, system: config.unitSystem)) × \(AECUnitFormatter.smallDimension(binding.wrappedValue.heightMeters, system: config.unitSystem))")
            if let sill = binding.wrappedValue.sillHeightAFFMeters {
                LabeledContent("Sill AFF", value: AECUnitFormatter.length(sill, system: config.unitSystem))
            }
            if let header = binding.wrappedValue.headerHeightAFFMeters {
                LabeledContent("Header AFF", value: AECUnitFormatter.length(header, system: config.unitSystem))
            }
            if let corner = binding.wrappedValue.nearestCornerOffsetMeters {
                LabeledContent("Nearest Corner", value: AECUnitFormatter.length(corner, system: config.unitSystem))
            }
            Picker("Status", selection: binding.status) {
                ForEach(IFCElementStatus.allCases) { s in Text(s.rawValue).tag(s) }
            }
            StandardizedFieldPickerRow(
                label: "Fire Rating",
                value: binding.fireRating,
                picklist: IFCStandardValueRegistry.picklist(for: .fireRating, context: valueContext),
                isReadOnly: config.isReadOnly
            )
            if binding.wrappedValue.isPenetration {
                StandardizedFieldPickerRow(
                    label: "Sleeve / Firestop",
                    value: binding.sleeveSpec,
                    picklist: IFCStandardValueRegistry.picklist(for: .penetrationFirestop, context: valueContext),
                    isReadOnly: config.isReadOnly
                )
            } else {
                StandardizedFieldPickerRow(
                    label: "Hardware / Glazing",
                    value: binding.specNotes,
                    picklist: IFCStandardValueRegistry.picklist(for: .openingHardwareGlazing, context: valueContext),
                    isReadOnly: config.isReadOnly
                )
            }
        }
    }

    private var mepSection: some View {
        let binding = Binding<IFCMEPParameters>(
            get: { draftProfile.mep ?? IFCMEPParameters(systemClassification: "MEP", familyName: "MEP Segment", typeName: "", nominalSizeLabel: "", outerDiameterOrWidthMeters: 0, heightMeters: 0, lengthMeters: 0) },
            set: {
                draftProfile.mep = $0
                draftProfile.objectType = $0.revitObjectType
            }
        )

        return Section("\(draftProfile.ifcEntity) / Revit MEP Parameters") {
            StandardizedFieldPickerRow(
                label: "System Class",
                value: binding.systemClassification,
                picklist: IFCStandardValueRegistry.picklist(for: .mepSystemClassification, context: valueContext),
                isReadOnly: config.isReadOnly
            )
            StandardizedFieldPickerRow(
                label: "Family Name",
                value: binding.familyName,
                picklist: IFCStandardValueRegistry.picklist(for: .familyName, context: valueContext),
                isReadOnly: config.isReadOnly
            )
            StandardizedFieldPickerRow(
                label: "Type / Schedule",
                value: binding.typeName,
                picklist: IFCStandardValueRegistry.picklist(for: .mepTypeSchedule, context: valueContext),
                isReadOnly: config.isReadOnly
            )
            LabeledContent("Nominal Size", value: binding.wrappedValue.nominalSizeLabel)
            LabeledContent("Run Length", value: AECUnitFormatter.length(binding.wrappedValue.lengthMeters, system: config.unitSystem))
            if let cl = binding.wrappedValue.centerlineAFFMeters {
                LabeledContent("Centerline AFF", value: AECUnitFormatter.length(cl, system: config.unitSystem))
            }
            if let bod = binding.wrappedValue.bottomElevationAFFMeters {
                LabeledContent("BOP / BOD AFF", value: AECUnitFormatter.length(bod, system: config.unitSystem))
            }
            Picker("Status", selection: binding.status) {
                ForEach(IFCElementStatus.allCases) { s in Text(s.rawValue).tag(s) }
            }
            StandardizedFieldPickerRow(
                label: "Material",
                value: binding.material,
                picklist: IFCStandardValueRegistry.picklist(for: .mepMaterial, context: valueContext),
                isReadOnly: config.isReadOnly
            )
            HStack {
                Text("Insulation Thickness")
                Spacer()
                Text(thicknessLabel(binding.wrappedValue.insulationThicknessMeters))
                    .font(.caption.monospacedDigit())
            }
            Slider(value: binding.insulationThicknessMeters, in: 0 ... 0.15, step: 0.005)
        }
    }

    private var customParametersSection: some View {
        Section("Custom & Revit Shared Parameters") {
            ForEach(draftProfile.customParameters) { param in
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(param.name)
                            .font(.subheadline.weight(.medium))
                        Text("\(param.propertySetName) • \(param.dataType.rawValue)")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text(param.value)
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(.tint)
                }
            }
            .onDelete { offsets in
                draftProfile.customParameters.remove(atOffsets: offsets)
            }

            if !config.isReadOnly {
                StandardIFCPropertyComposerView(
                    context: valueContext,
                    actionTitle: "Add IFC Property",
                    onCommit: { param in
                        draftProfile.customParameters.append(param)
                    }
                )
                .padding(.vertical, 4)
            }
        }
    }

    private func saveDraft() {
        switch draftElement {
        case var .group(g):
            let changedClass = draftClass != g.semanticClass ? draftClass : nil
            g.name = draftName
            g.semanticClass = draftClass
            g.bimProfile = draftProfile
            onSave(.group(g), draftProfile, changedClass)
        case var .opening(o):
            o.name = draftName
            o.bimProfile = draftProfile
            onSave(.opening(o), draftProfile, nil)
        case var .mepRun(r):
            r.name = draftName
            r.bimProfile = draftProfile
            onSave(.mepRun(r), draftProfile, nil)
        case var .penetration(p):
            p.bimProfile = draftProfile
            onSave(.penetration(p), draftProfile, nil)
        }
        dismiss()
    }

    private func thicknessLabel(_ meters: Float) -> String {
        switch config.unitSystem {
        case .imperial:
            String(format: "%.2f in (%.0f mm)", meters * 39.3701, meters * 1000)
        case .metric:
            String(format: "%.0f mm (%.2f in)", meters * 1000, meters * 39.3701)
        }
    }
}
