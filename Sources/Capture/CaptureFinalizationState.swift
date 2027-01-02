import Foundation

public enum CaptureStepStatus: String, Equatable, Sendable {
    case pending
    case active
    case completed
    case warning
}

/// One live progress row shown inside `CaptureFinalizationHandoffView` while a capture finalizes.
public struct CaptureFinalizationStep: Identifiable, Equatable, Sendable {
    public let id: String
    public var title: String
    public var detail: String
    public var status: CaptureStepStatus

    public init(id: String, title: String, detail: String = "", status: CaptureStepStatus = .pending) {
        self.id = id
        self.title = title
        self.detail = detail
        self.status = status
    }
}

/// Summary scorecard shown on the Stage 1 -> Stage 2 directional handoff screen.
public struct CaptureFinalizationSummary: Equatable, Sendable {
    public var mode: CaptureSessionMode
    public var wallCount: Int
    public var openingCount: Int
    public var fixtureCount: Int
    public var pointCount: Int
    public var keyframeCount: Int
    public var meshTriangleCount: Int
    public var worldMapBytes: Int
    public var elapsedSeconds: Double
    public var isTexturedMeshEligible: Bool
    public var usdzURL: URL?

    public var hasWorldMap: Bool { worldMapBytes > 0 }

    public init(
        mode: CaptureSessionMode,
        wallCount: Int = 0,
        openingCount: Int = 0,
        fixtureCount: Int = 0,
        pointCount: Int = 0,
        keyframeCount: Int = 0,
        meshTriangleCount: Int = 0,
        worldMapBytes: Int = 0,
        elapsedSeconds: Double = 0,
        isTexturedMeshEligible: Bool = true,
        usdzURL: URL? = nil
    ) {
        self.mode = mode
        self.wallCount = wallCount
        self.openingCount = openingCount
        self.fixtureCount = fixtureCount
        self.pointCount = pointCount
        self.keyframeCount = keyframeCount
        self.meshTriangleCount = meshTriangleCount
        self.worldMapBytes = worldMapBytes
        self.elapsedSeconds = elapsedSeconds
        self.isTexturedMeshEligible = isTexturedMeshEligible
        self.usdzURL = usdzURL
    }
}

/// Unified post-capture finalization & directional handoff state machine for all 3 capture modes.
public enum CaptureFinalizationPhase: Equatable, Sendable {
    case idle
    case processing(
        mode: CaptureSessionMode,
        startedAt: Date,
        steps: [CaptureFinalizationStep],
        canSkipBeautify: Bool
    )
    case readyForHandoff(
        summary: CaptureFinalizationSummary,
        steps: [CaptureFinalizationStep]
    )
    case failed(
        mode: CaptureSessionMode,
        message: String
    )

    public var isPresented: Bool {
        self != .idle
    }
}

public enum CaptureFinalizationState {
    public static func initialSteps(for mode: CaptureSessionMode, roomElementCount: Int = 0) -> [CaptureFinalizationStep] {
        switch mode {
        case .roomPlanPass:
            [
                CaptureFinalizationStep(
                    id: "worldmap",
                    title: "Locking ARWorldMap Spatial Anchor",
                    detail: "Saving coordinate frame for Stage 2 MEP pass…",
                    status: .active
                ),
                CaptureFinalizationStep(
                    id: "roombuilder",
                    title: "Beautifying \(roomElementCount) Room Elements",
                    detail: "Waiting for Apple Neural RoomBuilder…",
                    status: .pending
                ),
                CaptureFinalizationStep(
                    id: "ifc_shell",
                    title: "Materializing IFC4 Envelope & Openings",
                    detail: "Builds walls, slabs, doors, windows & fixtures",
                    status: .pending
                ),
            ]
        case .lidarCloud:
            [
                CaptureFinalizationStep(
                    id: "worldmap",
                    title: "Locking ARWorldMap & Mesh Anchors",
                    detail: "Capturing final session geometry…",
                    status: .active
                ),
                CaptureFinalizationStep(
                    id: "extract",
                    title: "Extracting Metric Cloud & Submap Stitch",
                    detail: "Running off main thread…",
                    status: .pending
                ),
                CaptureFinalizationStep(
                    id: "scorecard",
                    title: "Building Capture Quality Scorecard",
                    detail: "Computing lighting & noise hygiene stats",
                    status: .pending
                ),
            ]
        case .objectCapture:
            [
                CaptureFinalizationStep(
                    id: "shots",
                    title: "Finalizing Captured Shots",
                    detail: "Closing capture stream…",
                    status: .active
                ),
                CaptureFinalizationStep(
                    id: "reconstruct",
                    title: "Photogrammetry / Over-Capture Packaging",
                    detail: "Preparing equipment asset…",
                    status: .pending
                ),
                CaptureFinalizationStep(
                    id: "validate",
                    title: "Validating Equipment Deliverable",
                    detail: "Checking USDZ / shot directory",
                    status: .pending
                ),
            ]
        }
    }

    public static func updatingStep(
        _ steps: [CaptureFinalizationStep],
        id: String,
        status: CaptureStepStatus,
        detail: String
    ) -> [CaptureFinalizationStep] {
        steps.map { step in
            guard step.id == id else { return step }
            var copy = step
            copy.status = status
            copy.detail = detail
            return copy
        }
    }
}
