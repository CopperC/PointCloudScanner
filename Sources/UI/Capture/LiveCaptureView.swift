import SwiftUI
import UIKit

public struct CapturedScanPayload: Sendable {
    public let name: String
    public let points: [PointVertex]
    public let voxelSize: Float
    public let isSimulated: Bool
    public let jobsite: JobsiteMetadata
    public let keyframes: [(keyframe: PosedKeyframe, jpegData: Data)]
    public let captureQuality: CaptureQualitySummary
    public let mesh: ReconstructedMesh?
    public let roomPlanPriors: [RoomPlanPriorObject]
    public let worldMapData: Data?
    public let useAdaptiveWallCoarsening: Bool

    public init(
        name: String,
        points: [PointVertex],
        voxelSize: Float,
        isSimulated: Bool,
        jobsite: JobsiteMetadata,
        keyframes: [(keyframe: PosedKeyframe, jpegData: Data)],
        captureQuality: CaptureQualitySummary,
        mesh: ReconstructedMesh? = nil,
        roomPlanPriors: [RoomPlanPriorObject] = [],
        worldMapData: Data? = nil,
        useAdaptiveWallCoarsening: Bool = false
    ) {
        self.name = name
        self.points = points
        self.voxelSize = voxelSize
        self.isSimulated = isSimulated
        self.jobsite = jobsite
        self.keyframes = keyframes
        self.captureQuality = captureQuality
        self.mesh = mesh
        self.roomPlanPriors = roomPlanPriors
        self.worldMapData = worldMapData
        self.useAdaptiveWallCoarsening = useAdaptiveWallCoarsening
    }
}

public struct LiveCaptureView: View {
    public let resumeWorldMapData: Data?
    public let onSave: (CapturedScanPayload) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var captureManager = LiDARCaptureManager()
    @State private var showSettings = false
    @State private var showSaveSheet = false
    @State private var pendingPoints: [PointVertex] = []
    @State private var pendingQuality = CaptureQualitySummary()
    @State private var scanName = ""
    @State private var jobsite = JobsiteMetadata()
    @State private var colorMode: PointColorMode = .rgb
    @State private var use3DMapOverview = false

    public init(resumeWorldMapData: Data? = nil, onSave: @escaping (CapturedScanPayload) -> Void) {
        self.resumeWorldMapData = resumeWorldMapData
        self.onSave = onSave
    }

    private var isARLockedOverlay: Bool {
        captureManager.isLiDARSupported && !use3DMapOverview
    }

    public var body: some View {
        GeometryReader { geo in
            ZStack {
                if captureManager.isLiDARSupported {
                    ARCameraBackgroundView(
                        captureManager: captureManager,
                        showSceneMesh: captureManager.configuration.enableSceneMeshOverlay
                    )
                    .ignoresSafeArea()
                    .opacity(use3DMapOverview ? 0.0 : 1.0)
                }

                MetalPointCloudView(
                    points: captureManager.livePoints,
                    livePatchBatch: captureManager.livePatchBatch,
                    scanRevision: captureManager.liveRevision,
                    colorMode: colorMode,
                    pointSize: isARLockedOverlay ? 4.5 : 5.5,
                    minConfidence: captureManager.configuration.minimumConfidence,
                    showFloorGrid: !isARLockedOverlay,
                    cropPreviewBox: nil,
                    measurements: [],
                    pendingMeasurementStart: nil,
                    externalViewProjectionMatrix: isARLockedOverlay ? captureManager.liveARViewProjectionMatrix : nil,
                    transparentBackground: isARLockedOverlay,
                    isPickingPoint: false,
                    fitTrigger: 0,
                    onTapPoint: { _ in },
                    onProjectionUpdate: { _ in }
                )
                .allowsHitTesting(!isARLockedOverlay)
                .ignoresSafeArea()

                VStack(spacing: 8) {
                    topHUD(isCompactWidth: geo.size.width < 700)
                    alertBanners
                    Spacer()
                    bottomControls
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .frame(width: geo.size.width, height: geo.size.height)
            }
            .onAppear {
                captureManager.resumeWorldMapData = resumeWorldMapData
                syncViewport(size: geo.size)
                captureManager.onAutoBudgetReached = { points, quality in
                    pendingPoints = points
                    pendingQuality = quality
                    scanName = captureManager.isLiDARSupported ? "Site Capture" : captureManager.demoPreset.rawValue
                    jobsite.trade = captureManager.demoPreset == .mechanicalRoom ? .mechanical : .general
                    showSaveSheet = true
                }
            }
            .onChange(of: geo.size) { _, newSize in
                syncViewport(size: newSize)
            }
        }
        .sheet(isPresented: $showSettings) {
            captureSettingsSheet
        }
        .sheet(isPresented: $showSaveSheet) {
            saveFieldCaptureSheet
        }
        .onDisappear {
            captureManager.reset()
        }
    }

    private func syncViewport(size: CGSize) {
        let orientation = (UIApplication.shared.connectedScenes.first as? UIWindowScene)?
            .effectiveGeometry.interfaceOrientation ?? .portrait
        captureManager.updateViewport(size: size, orientation: orientation)
    }

    private func topHUD(isCompactWidth: Bool) -> some View {
        VStack(spacing: 6) {
            HStack(spacing: 8) {
                Button {
                    captureManager.reset()
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.headline)
                        .padding(10)
                        .background(.ultraThinMaterial, in: Circle())
                }

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(captureManager.isCapturing && !captureManager.isPaused ? Color.red : Color.secondary)
                            .frame(width: 8, height: 8)
                        Text(captureManager.trackingStatus)
                            .font(.caption.bold())
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        if captureManager.thermalState == .serious || captureManager.thermalState == .critical {
                            Image(systemName: "flame.fill")
                                .font(.caption2)
                                .foregroundStyle(.orange)
                        }
                    }
                    HStack(spacing: 5) {
                        Text("\(captureManager.pointCount.formatted()) pts")
                        Text("•")
                        Text(captureManager.configuration.profile.shortTitle)
                        if !captureManager.capturedKeyframes.isEmpty {
                            Text("•")
                            Text("\(captureManager.capturedKeyframes.count)p")
                        }
                        if captureManager.estimatedFPS > 0 {
                            Text("•")
                            Text("\(Int(captureManager.estimatedFPS))fps")
                        }
                    }
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)

                    if captureManager.isCapturing {
                        ProgressView(value: min(1.0, captureManager.pointBudgetRatio))
                            .tint(captureManager.isNearPointBudget ? .orange : .accentColor)
                            .frame(maxWidth: 140)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(.ultraThinMaterial, in: Capsule())
                .layoutPriority(1)

                Spacer(minLength: 4)

                if !isCompactWidth {
                    liveToolButtons
                }

                Button {
                    showSettings = true
                } label: {
                    Image(systemName: "slider.horizontal.3")
                        .font(.subheadline)
                        .padding(9)
                        .background(.ultraThinMaterial, in: Circle())
                }
            }

            if isCompactWidth, captureManager.isLiDARSupported || captureManager.isTorchAvailable || captureManager.isCapturing {
                HStack(spacing: 8) {
                    liveToolButtons
                    Spacer(minLength: 4)
                    if captureManager.isCapturing, let dist = captureManager.centerTargetDepthMeters {
                        let z = captureManager.rangeCoachingZone
                        Text(String(format: "%@ %.1fm", z.label, dist))
                            .font(.system(size: 10, weight: .bold).monospacedDigit())
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(.ultraThinMaterial, in: Capsule())
                            .overlay(
                                Capsule().stroke(
                                    (z == .optimal ? Color.green : (z == .tooClose ? Color.yellow : Color.orange)).opacity(0.6),
                                    lineWidth: 1
                                )
                            )
                            .foregroundStyle(z == .optimal ? .green : (z == .tooClose ? .yellow : .orange))
                    }
                }
            } else if !isCompactWidth, captureManager.isCapturing, let dist = captureManager.centerTargetDepthMeters {
                HStack {
                    let z = captureManager.rangeCoachingZone
                    Text(String(format: "%@ %.1fm", z.label, dist))
                        .font(.system(size: 10, weight: .bold).monospacedDigit())
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(.ultraThinMaterial, in: Capsule())
                        .foregroundStyle(z == .optimal ? .green : (z == .tooClose ? .yellow : .orange))
                    Spacer()
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var liveToolButtons: some View {
        HStack(spacing: 8) {
            if captureManager.isTorchAvailable {
                Button {
                    captureManager.toggleTorch()
                } label: {
                    Image(systemName: captureManager.isTorchOn ? "flashlight.on.fill" : "flashlight.off.fill")
                        .font(.subheadline)
                        .padding(9)
                        .background(
                            captureManager.isTorchOn ? Color.yellow.opacity(0.85) : Color(.systemBackground).opacity(0.15),
                            in: Circle()
                        )
                        .background(.ultraThinMaterial, in: Circle())
                        .foregroundStyle(captureManager.isTorchOn ? .black : .primary)
                }
                .accessibilityLabel("Toggle flashlight torch")
            }

            if captureManager.isSceneMeshSupported {
                Button {
                    captureManager.configuration.enableSceneMeshOverlay.toggle()
                    captureManager.reconfigureLiveSession()
                } label: {
                    Image(systemName: captureManager.configuration.enableSceneMeshOverlay ? "cube.fill" : "cube")
                        .font(.subheadline)
                        .padding(9)
                        .background(
                            captureManager.configuration.enableSceneMeshOverlay ? Color.cyan.opacity(0.3) : Color(.systemBackground).opacity(0.15),
                            in: Circle()
                        )
                        .background(.ultraThinMaterial, in: Circle())
                }
                .accessibilityLabel("Toggle AR coverage wireframe mesh")
            }

            if captureManager.isLiDARSupported {
                Button {
                    colorMode = (colorMode == .confidence) ? .rgb : .confidence
                } label: {
                    Image(systemName: colorMode == .confidence ? "waveform.path.ecg.rectangle.fill" : "waveform.path.ecg")
                        .font(.subheadline)
                        .padding(9)
                        .background(
                            colorMode == .confidence ? Color.green.opacity(0.32) : Color(.systemBackground).opacity(0.15),
                            in: Circle()
                        )
                        .background(.ultraThinMaterial, in: Circle())
                        .foregroundStyle(colorMode == .confidence ? .green : .primary)
                }
                .accessibilityLabel("Toggle Live Hygiene Confidence Overlay")

                Button {
                    use3DMapOverview.toggle()
                } label: {
                    Image(systemName: use3DMapOverview ? "camera.viewfinder" : "map")
                        .font(.subheadline)
                        .padding(9)
                        .background(.ultraThinMaterial, in: Circle())
                }
                .accessibilityLabel(use3DMapOverview ? "Switch to AR camera view" : "Switch to 3D map overview")
            }
        }
    }

    private var alertBanners: some View {
        VStack(spacing: 6) {
            if captureManager.isLowLightWarningActive {
                HStack(spacing: 8) {
                    Image(systemName: "sun.min.fill")
                        .foregroundStyle(.orange)
                    Text("Low lighting — add external lighting for RGB/photos. LiDAR continues, but color will be unstructured (unsuitable for textured mesh export).")
                        .font(.caption2.bold())
                        .multilineTextAlignment(.leading)
                    if captureManager.isTorchAvailable, !captureManager.isTorchOn {
                        Button("Torch") {
                            captureManager.toggleTorch()
                        }
                        .font(.caption2.bold())
                        .buttonStyle(.borderedProminent)
                        .controlSize(.mini)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.orange.opacity(0.7), lineWidth: 1))
            }

            if captureManager.isVelocityWarningActive {
                Label("Slow down movement for crisp edges", systemImage: "gauge.with.dots.needle.67percent")
                    .font(.caption.bold())
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.orange.opacity(0.92), in: Capsule())
                    .foregroundStyle(.black)
            }

            if captureManager.isNearPointBudget, captureManager.isCapturing {
                Label(
                    "Approaching safe point budget (\(Int(captureManager.pointBudgetRatio * 100))%) — save soon",
                    systemImage: "exclamationmark.triangle.fill"
                )
                .font(.caption.bold())
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Color.yellow.opacity(0.92), in: Capsule())
                .foregroundStyle(.black)
            }
        }
    }

    private var bottomControls: some View {
        VStack(spacing: 10) {
            if !captureManager.isCapturing {
                if captureManager.isRoomPlanSupported {
                    Picker("Capture Mode", selection: Binding(
                        get: { captureManager.sessionMode },
                        set: { captureManager.sessionMode = $0 }
                    )) {
                        ForEach(CaptureSessionMode.allCases) { mode in
                            Text(mode.rawValue).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 4)
                    .background(.ultraThinMaterial, in: Capsule())
                    .frame(maxWidth: 420)
                }

                if captureManager.sessionMode == .lidarCloud {
                    Picker("Profile", selection: Binding(
                        get: { captureManager.configuration.profile },
                        set: { captureManager.applyProfile($0) }
                    )) {
                        ForEach([CaptureProfile.detailMEP, .standardRoom, .largeSpace]) { profile in
                            Text(profile.shortTitle).tag(profile)
                        }
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 4)
                    .background(.ultraThinMaterial, in: Capsule())
                    .frame(maxWidth: 420)
                }
            }

            HStack(spacing: 16) {
                if captureManager.isCapturing {
                    Button {
                        captureManager.togglePause()
                    } label: {
                        Image(systemName: captureManager.isPaused ? "play.fill" : "pause.fill")
                            .font(.title2)
                            .frame(width: 54, height: 54)
                            .background(.ultraThinMaterial, in: Circle())
                    }

                    Button {
                        captureManager.captureKeyframePhoto()
                    } label: {
                        ZStack(alignment: .topTrailing) {
                            Image(systemName: "camera.fill")
                                .font(.title3)
                                .frame(width: 54, height: 54)
                                .background(.ultraThinMaterial, in: Circle())
                            if !captureManager.capturedKeyframes.isEmpty {
                                Text("\(captureManager.capturedKeyframes.count)")
                                    .font(.caption2.bold())
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 2)
                                    .background(Color.accentColor, in: Capsule())
                            }
                        }
                    }
                    .disabled(captureManager.isCapturingKeyframe)
                    .accessibilityLabel("Capture posed 12MP field photo")

                    Button {
                        captureManager.stopCapture { points in
                            pendingPoints = points
                            pendingQuality = captureManager.lastCaptureQuality
                            scanName = captureManager.isLiDARSupported ? "Site Capture" : captureManager.demoPreset.rawValue
                            jobsite.trade = captureManager.demoPreset == .mechanicalRoom ? .mechanical : .general
                            showSaveSheet = true
                        }
                    } label: {
                        Label("Finish", systemImage: "stop.circle.fill")
                            .font(.headline)
                            .padding(.horizontal, 22)
                            .padding(.vertical, 16)
                            .background(.red, in: Capsule())
                            .foregroundStyle(.white)
                    }
                } else {
                    Button {
                        captureManager.startCapture()
                    } label: {
                        Label(
                            captureManager.isLiDARSupported ? "Start LiDAR Scan" : "Start Simulated Scan",
                            systemImage: "record.circle.fill"
                        )
                        .font(.headline)
                        .padding(.horizontal, 26)
                        .padding(.vertical, 16)
                        .background(Color.accentColor, in: Capsule())
                        .foregroundStyle(.white)
                    }
                }
            }
        }
        .padding(.bottom, 12)
    }

    private var saveFieldCaptureSheet: some View {
        NavigationStack {
            Form {
                if captureManager.didAutoPauseForBudget {
                    Section {
                        Label("Capture auto-paused at the device's safe point budget to protect your scan.", systemImage: "checkmark.shield.fill")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                }

                Section("Capture Summary & QA") {
                    LabeledContent("Metric Points", value: pendingPoints.count.formatted())
                    LabeledContent("Posed Field Photos", value: "\(captureManager.capturedKeyframes.count)")
                    LabeledContent("Profile", value: pendingQuality.captureProfileName)
                    LabeledContent("RGB / Lighting") {
                        Text(pendingQuality.isTexturedMeshEligible ? "Optimal" : "Low-Light (No Mesh RGB)")
                            .font(.caption.bold())
                            .foregroundStyle(pendingQuality.isTexturedMeshEligible ? .green : .orange)
                    }
                    LabeledContent("Orientation", value: pendingQuality.usedGravityAndHeading ? "True North (LoGeoRef20)" : "Gravity Only")
                    if pendingQuality.flyingPixelsRejectedCount > 0 {
                        LabeledContent("Flying Pixels Filtered", value: pendingQuality.flyingPixelsRejectedCount.formatted())
                    }
                    if let carved = pendingQuality.rayCarvedVoxelCount, carved > 0 {
                        LabeledContent("Ray-Carved Ghosts", value: carved.formatted())
                    }
                    if let triCount = captureManager.lastCapturedMesh?.triangleCount, triCount > 0 {
                        LabeledContent("Mesh Triangles", value: triCount.formatted())
                    }
                    if !captureManager.lastRoomPlanPriors.isEmpty {
                        LabeledContent("RoomPlan Priors", value: "\(captureManager.lastRoomPlanPriors.count) objects")
                    }
                }

                Section("Jobsite Metadata") {
                    TextField("Capture Name (e.g. Mech Room 2B)", text: $scanName)
                    TextField("Project Name", text: $jobsite.projectName)
                    TextField("Building / Level (e.g. Bldg A, Level 2)", text: $jobsite.buildingLevel)
                    TextField("Room / Zone (e.g. Electrical Closet)", text: $jobsite.roomZone)
                    Picker("Primary Trade", selection: $jobsite.trade) {
                        ForEach(AECTrade.allCases) { trade in
                            Text(trade.rawValue).tag(trade)
                        }
                    }
                    TextField("Field / Punch-List Notes", text: $jobsite.fieldNotes, axis: .vertical)
                        .lineLimit(2 ... 5)
                }
            }
            .navigationTitle("Save Field Capture")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Discard", role: .destructive) {
                        showSaveSheet = false
                        captureManager.reset()
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        let payload = CapturedScanPayload(
                            name: scanName,
                            points: pendingPoints,
                            voxelSize: captureManager.configuration.voxelSizeMeters,
                            isSimulated: !captureManager.isLiDARSupported,
                            jobsite: jobsite,
                            keyframes: captureManager.capturedKeyframes,
                            captureQuality: pendingQuality,
                            mesh: captureManager.lastCapturedMesh,
                            roomPlanPriors: captureManager.lastRoomPlanPriors,
                            worldMapData: captureManager.lastWorldMapData,
                            useAdaptiveWallCoarsening: captureManager.configuration.enableAdaptiveWallCoarsening
                        )
                        showSaveSheet = false
                        onSave(payload)
                        dismiss()
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private var captureSettingsSheet: some View {
        NavigationStack {
            Form {
                Section("Field Sensor Mode") {
                    LabeledContent("Hardware") {
                        Text(captureManager.isLiDARSupported ? "Dual Wide RGB + LiDAR" : "Simulator / Demo")
                    }
                    if !captureManager.isLiDARSupported {
                        Picker("Demo Scene", selection: $captureManager.demoPreset) {
                            ForEach(SyntheticRoomPreset.allCases) { preset in
                                Text(preset.rawValue).tag(preset)
                            }
                        }
                    }
                }

                Section("Capture Profile & Quality") {
                    Picker("Profile", selection: Binding(
                        get: { captureManager.configuration.profile },
                        set: { captureManager.applyProfile($0) }
                    )) {
                        ForEach(CaptureProfile.allCases) { profile in
                            Text(profile.rawValue).tag(profile)
                        }
                    }
                    Picker("Voxel Resolution", selection: $captureManager.configuration.voxelSizeMeters) {
                        ForEach(CaptureConfiguration.availableVoxelSizes, id: \.self) { size in
                            Text("\(Int(size * 100)) cm").tag(size)
                        }
                    }
                    Picker("Min Confidence", selection: $captureManager.configuration.minimumConfidence) {
                        ForEach(ConfidenceLevel.allCases) { level in
                            Text(level.title).tag(level)
                        }
                    }
                    VStack(alignment: .leading) {
                        Text("Max Depth: \(String(format: "%.1f m", captureManager.configuration.maxDepthMeters))")
                        Slider(value: $captureManager.configuration.maxDepthMeters, in: 1.5 ... 5.0, step: 0.25)
                    }
                    Toggle("Use Smoothed Scene Depth", isOn: $captureManager.configuration.useSmoothedDepth)
                    LabeledContent("Safe Point Budget", value: captureManager.configuration.pointBudgetLimit.formatted())
                }

                Section("Dynamic Hygiene & Neural Priors") {
                    Toggle("Dynamic Ray Carving & Loop Submaps", isOn: $captureManager.configuration.enableDynamicHygiene)
                    Toggle("Adaptive Flat-Wall Coarsening", isOn: $captureManager.configuration.enableAdaptiveWallCoarsening)
                    Toggle("Lock White Balance During Scan", isOn: $captureManager.configuration.lockWhiteBalanceDuringScan)
                    if captureManager.isRoomPlanSupported {
                        Toggle("RoomPlan Hybrid (Casework & Fixtures)", isOn: $captureManager.configuration.enableRoomPlanHybrid)
                    }
                    Toggle("Live Mesh Coverage Overlay", isOn: $captureManager.configuration.enableSceneMeshOverlay)
                    Toggle("True North Heading (LoGeoRef20)", isOn: $captureManager.configuration.useGravityAndHeading)
                }

                Section("Sharpness & Physics Hygiene Gates") {
                    Toggle("Grazing-Angle Gate (\(Int(captureManager.configuration.maxGrazingAngleDegrees))°)", isOn: $captureManager.configuration.enableGrazingAngleGate)
                    Toggle("Raw vs. Smooth Temporal Guard", isOn: $captureManager.configuration.enableRawSmoothDisagreementGate)
                    Toggle("Sensor Rim Vignette Mask (\(Int(captureManager.configuration.sensorRimBorderFraction * 100))%)", isOn: $captureManager.configuration.enableSensorRimMask)
                    Toggle("Huber Normal-Consistent Surfels", isOn: $captureManager.configuration.enableHuberSurfelFusion)
                    Toggle("Auto-Stitch Submaps on Finish", isOn: $captureManager.configuration.autoStitchSubmapsOnFinish)
                    Toggle("Velocity Motion-Smear Gate", isOn: $captureManager.configuration.enableVelocityGate)
                    Toggle("Pose-Delta Stationary Skip", isOn: $captureManager.configuration.enablePoseDeltaGate)
                    Toggle("Flying-Pixel Edge Rejection", isOn: $captureManager.configuration.enableFlyingPixelFilter)
                    Toggle("Auto-Shutter 12MP Keyframes", isOn: $captureManager.configuration.autoShutterEnabled)
                    if captureManager.configuration.autoShutterEnabled {
                        VStack(alignment: .leading) {
                            Text("Auto-Shutter Spacing: \(String(format: "%.1f m", captureManager.configuration.autoShutterDistanceMeters))")
                            Slider(value: $captureManager.configuration.autoShutterDistanceMeters, in: 1.0 ... 4.0, step: 0.2)
                        }
                    }
                }

                Section("Preview Shading") {
                    Picker("Color Mode", selection: $colorMode) {
                        ForEach(PointColorMode.allCases) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                }
            }
            .navigationTitle("Capture Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { showSettings = false }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
