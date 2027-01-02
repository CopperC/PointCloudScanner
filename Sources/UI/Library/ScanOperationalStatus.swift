import Foundation

enum OperationalHealth: Equatable, Sendable {
    case ready
    case inProgress
    case attention
    case busy
    case pending
}

enum CapturePipelineStage: String, Equatable, Sendable {
    case envelopeOnly = "Envelope (RoomPlan)"
    case envelopePlusMEP = "Envelope + LiDAR MEP"
    case lidarCloud = "LiDAR Cloud"
    case imported = "Imported Cloud"
    case demo = "Demo QA Scan"

    var shortBadge: String {
        switch self {
        case .envelopeOnly: "Envelope"
        case .envelopePlusMEP: "Envelope + MEP"
        case .lidarCloud: "LiDAR"
        case .imported: "Imported"
        case .demo: "DEMO"
        }
    }

    static func classify(metadata: ScanMetadata) -> CapturePipelineStage {
        if metadata.isSimulated { return .demo }
        if let q = metadata.captureQuality {
            if q.isEnvelopePlusMEP { return .envelopePlusMEP }
            if q.isRoomPlanEnvelopeOnly { return .envelopeOnly }
            if q.captureProfileName == "RoomPlan Pass" { return .envelopeOnly }
        }
        if metadata.deviceModel.lowercased().contains("import") {
            return .imported
        }
        return .lidarCloud
    }
}

struct TabOperationalState: Identifiable, Equatable, Sendable {
    let id: String
    let tab: ViewerToolTab
    let health: OperationalHealth
    let summary: String
}

struct RecommendedNextAction: Equatable, Sendable {
    let title: String
    let systemImage: String
    let targetTab: ViewerToolTab?
    let launchesStage2MEP: Bool
}

/// Computes the unified operational status across the entire Scan-to-IFC workflow
/// (`Hygiene` -> `Datum` -> `Model` -> `Verify` -> `Deliver`) and recommends the single highest-value next action.
struct ScanOperationalStatus: Equatable, Sendable {
    let stage: CapturePipelineStage
    let tabs: [TabOperationalState]
    let activeOperationLabel: String?
    let bimReadyCount: Int
    let bimTotalCount: Int
    let crsAligned: Bool
    let canLaunchStage2MEP: Bool
    let nextAction: RecommendedNextAction

    func state(for tab: ViewerToolTab) -> TabOperationalState? {
        tabs.first { $0.tab == tab }
    }

    @MainActor
    static func evaluate(
        document: ScanDocumentSession,
        uploadQueue: UploadQueueManager,
        isExporting: Bool = false,
        isGeneratingOrtho: Bool = false
    ) -> ScanOperationalStatus {
        let meta = document.metadata
        let h = document.hygiene
        let d = document.datum
        let b = document.bim
        let stage = CapturePipelineStage.classify(metadata: meta)
        let bimSummary = b.bimReadinessSummary
        let crsAligned = d.activeSpatialReference.isAligned
        let canLaunchStage2 = stage == .envelopeOnly && h.hasSavedWorldMap

        // Active background task readout (first highest-priority running op)
        let activeOp: String? = if document.isMergingDetailPass {
            "Merging LiDAR MEP…"
        } else if h.isProcessing {
            "Conditioning cloud…"
        } else if h.isBakingTexture {
            "Baking UV texture…"
        } else if h.isRunningVisionPriors {
            "Tagging Vision priors…"
        } else if d.isAligning {
            "Aligning to IFC…"
        } else if d.isRunningQA {
            "Running LOA QA…"
        } else if isExporting {
            "Exporting deliverable…"
        } else if isGeneratingOrtho {
            "Rendering orthophoto…"
        } else if uploadQueue.activeCount > 0 {
            "Uploading (\(uploadQueue.activeCount))…"
        } else {
            nil
        }

        // Per-tab operational health
        let hygieneHealth: OperationalHealth = if h.isProcessing || h.isBakingTexture || h.isRunningVisionPriors || document.isMergingDetailPass {
            .busy
        } else if meta.captureQuality?.isTexturedMeshEligible == false {
            .attention
        } else if canLaunchStage2 {
            .inProgress
        } else {
            .ready
        }

        let datumHealth: OperationalHealth = if d.isAligning {
            .busy
        } else if crsAligned {
            .ready
        } else if d.activeReferenceBIM != nil {
            .inProgress
        } else {
            .attention
        }

        let modelHealth: OperationalHealth = if bimSummary.total == 0 {
            .pending
        } else if bimSummary.needsInfill == 0 {
            .ready
        } else {
            .inProgress
        }

        let verifyHealth: OperationalHealth = if d.isRunningQA {
            .busy
        } else if d.activeQAReport != nil {
            .ready
        } else if bimSummary.total > 0 {
            .inProgress
        } else {
            .pending
        }

        let deliverHealth: OperationalHealth = if isExporting || isGeneratingOrtho || uploadQueue.activeCount > 0 {
            .busy
        } else if bimSummary.total > 0, bimSummary.needsInfill == 0, crsAligned {
            .ready
        } else {
            .pending
        }

        let tabs: [TabOperationalState] = [
            TabOperationalState(id: ViewerToolTab.hygiene.rawValue, tab: .hygiene, health: hygieneHealth, summary: stage.shortBadge),
            TabOperationalState(id: ViewerToolTab.datum.rawValue, tab: .datum, health: datumHealth, summary: crsAligned ? "Aligned" : "Local"),
            TabOperationalState(id: ViewerToolTab.model.rawValue, tab: .model, health: modelHealth, summary: "\(bimSummary.apsReady)/\(bimSummary.total) Ready"),
            TabOperationalState(id: ViewerToolTab.verify.rawValue, tab: .verify, health: verifyHealth, summary: d.activeQAReport?.overallLOA.rawValue ?? "QA"),
            TabOperationalState(id: ViewerToolTab.deliver.rawValue, tab: .deliver, health: deliverHealth, summary: uploadQueue.activeCount > 0 ? "Uploading" : "Export"),
        ]

        let nextAction = if canLaunchStage2 {
            RecommendedNextAction(
                title: "Add LiDAR MEP",
                systemImage: "point.3.connected.trianglepath.dotted",
                targetTab: nil,
                launchesStage2MEP: true
            )
        } else if bimSummary.total == 0 {
            RecommendedNextAction(
                title: "Classify IFC",
                systemImage: "sparkles",
                targetTab: .model,
                launchesStage2MEP: false
            )
        } else if bimSummary.needsInfill > 0 {
            RecommendedNextAction(
                title: "Infill \(bimSummary.needsInfill)",
                systemImage: "slider.horizontal.3",
                targetTab: .model,
                launchesStage2MEP: false
            )
        } else if !crsAligned {
            RecommendedNextAction(
                title: "Align Datum",
                systemImage: "globe.americas",
                targetTab: .datum,
                launchesStage2MEP: false
            )
        } else {
            RecommendedNextAction(
                title: "Deliver",
                systemImage: "square.and.arrow.up",
                targetTab: .deliver,
                launchesStage2MEP: false
            )
        }

        return ScanOperationalStatus(
            stage: stage,
            tabs: tabs,
            activeOperationLabel: activeOp,
            bimReadyCount: bimSummary.apsReady,
            bimTotalCount: bimSummary.total,
            crsAligned: crsAligned,
            canLaunchStage2MEP: canLaunchStage2,
            nextAction: nextAction
        )
    }
}
