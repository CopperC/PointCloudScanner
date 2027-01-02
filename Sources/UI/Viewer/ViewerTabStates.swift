import CoreGraphics
import Foundation
import simd

enum ViewerToolTab: String, CaseIterable, Identifiable {
    case hygiene = "Hygiene"
    case datum = "Datum"
    case model = "Model"
    case verify = "Verify"
    case deliver = "Deliver"

    var id: String { rawValue }

    var systemImage: String {
        switch self {
        case .hygiene: "wand.and.stars"
        case .datum: "globe.americas"
        case .model: "square.3.layers.3d"
        case .verify: "checkmark.shield"
        case .deliver: "square.and.arrow.up"
        }
    }
}

enum VerifySubMode: String, CaseIterable, Identifiable {
    case preview = "Preview"
    case measure = "Measure"
    case qaLOA = "QA / LOA"

    var id: String { rawValue }
}

enum RelatePrimitiveMode: String, CaseIterable, Identifiable {
    case plane = "Plane"
    case cylinder = "Pipe / Conduit"
    case duct = "Duct"

    var id: String { rawValue }
}

enum InspectViewMode: String, CaseIterable, Identifiable {
    case overlay = "IFC + Cloud"
    case ifcPreview = "IFC Preview"
    case mesh = "Mesh"
    case pointCloudOnly = "Cloud"

    var id: String { rawValue }
}

enum ViewerCanvasLayoutMode: String, CaseIterable, Identifiable {
    case threeD = "3D"
    case split = "Split"
    case twoD = "2D"

    var id: String { rawValue }
}

enum SonosSheetDetent: CaseIterable, Equatable {
    case peek
    case half
    case expanded
}

enum RelateInteractionMode: String, CaseIterable, Identifiable {
    case selectEdit = "Select / Edit"
    case createNew = "Create New"
    case autoClassify = "Auto-Classify"

    var id: String { rawValue }
}

/// Tab 1 (`Hygiene`) isolated value-type UI state.
struct HygieneTabState {
    var autoCleanupConfig = AutoCleanupConfig()
    var autoCleanupPreview: AutoCleanupReport?
    var cropEnabled = false
    var cropMinX: Float = -3
    var cropMaxX: Float = 3
    var cropMinY: Float = -1
    var cropMaxY: Float = 3
    var cropMinZ: Float = -3
    var cropMaxZ: Float = 3
    var enableOutlierRemoval = true
    var outlierMinNeighbors = 4
    var filterConfidence: ConfidenceLevel = .medium
    var postCropBoundsPolicy: PostCropBIMBoundsPolicy = .lockAuthoredIntent
    var activeCropHandle: CropBoxFaceHandle?
    var hoveredCropHandle: CropBoxFaceHandle?

    var cropBox: BoundingBox3D? {
        guard cropEnabled else { return nil }
        return BoundingBox3D(
            min: SIMD3<Float>(min(cropMinX, cropMaxX - 0.1), min(cropMinY, cropMaxY - 0.1), min(cropMinZ, cropMaxZ - 0.1)),
            max: SIMD3<Float>(max(cropMaxX, cropMinX + 0.1), max(cropMaxY, cropMinY + 0.1), max(cropMaxZ, cropMinZ + 0.1))
        )
    }

    mutating func syncCropBounds(from bounds: BoundingBox3D) {
        cropMinX = bounds.minX
        cropMaxX = bounds.maxX
        cropMinY = bounds.minY
        cropMaxY = bounds.maxY
        cropMinZ = bounds.minZ
        cropMaxZ = bounds.maxZ
    }

    mutating func applyCropBox(_ box: BoundingBox3D) {
        cropMinX = box.minX
        cropMaxX = box.maxX
        cropMinY = box.minY
        cropMaxY = box.maxY
        cropMinZ = box.minZ
        cropMaxZ = box.maxZ
    }
}

/// Tab 3 (`Model`) isolated value-type UI state.
struct ModelTabState {
    var interactionMode: RelateInteractionMode = .selectEdit
    var primitiveMode: RelatePrimitiveMode = .plane
    var mepCylinderClass: SemanticClass = .conduit
    var mepNameInput = ""
    var planarPickMode: PlanarPickMode = .fivePoint
    var planarSeedPicks: [SIMD3<Float>] = []
    var planarSelection: PlanarSelectionModel?
    var planeVisibility = PlaneLayerVisibility()
    var useSeededBounds = true
    var selectedParentScopeGroupID: UUID?
    var selectedSemanticClass: SemanticClass = .wall
    var selectedWallPreset: RevitWallAssemblyPreset = .cmu8
    var selectedCustomWallArchetype: CustomAssemblyArchetype?
    var groupNameInput = ""
    var planarError: String?
    var autoClassifyConfig = AutoClassifyConfig()
    var autoClassifyProposal: AutoClassifyProposal?
    var stagedCandidates: [AutoClassifyCandidate] = []
    var isRunningAutoClassify = false
    var previewingCandidateID: UUID?
    var acceptedConstraintIDs: Set<UUID> = []
    var isMultiSelectMode = false
    var multiSelectedTargets: Set<SelectableBIMTarget> = []
    var bimFilterCriteria = BIMFilterCriteria()
    var isShowingAttributeFilters = false
    var pendingDeleteTargets: [SelectableBIMTarget]?
    var pendingDeleteTitle = ""

    var activeAutoClassifyPreviewIndices: [Int] {
        guard interactionMode == .autoClassify,
              let id = previewingCandidateID,
              let cand = stagedCandidates.first(where: { $0.id == id }) else {
            return []
        }
        return cand.highlightPointIndices
    }

    mutating func clearPlanarDraft() {
        planarSeedPicks = []
        planarSelection = nil
        planarError = nil
    }

    mutating func resetOnScanRevision() {
        clearPlanarDraft()
        previewingCandidateID = nil
    }
}

/// Tab 4 (`Verify`) and 3D viewport display isolated value-type UI state.
struct VerifyTabState {
    var subMode: VerifySubMode = .preview
    var inspectViewMode: InspectViewMode = .overlay
    var canvasLayoutMode: ViewerCanvasLayoutMode = .threeD
    var isQuickRulerActive = false
    var colorMode: PointColorMode = .rgb
    var pointDeviations: [UInt8] = []
    var pointSize: Float = 5.5
    var previewMinConfidence: ConfidenceLevel = .low
    var showFloorGrid = true
    var showTopologyOverlay = false
    var meshDisplayMode: MeshDisplayMode = .shaded
    var fitTrigger = 0
    var pendingMeasureStart: SIMD3<Float>?
    var projectedLabels: [UUID: CGPoint] = [:]
    var latestCameraEye: SIMD3<Float>?
    var cameraOrientation = CameraOrientationState()
    var pendingCameraCommand: CameraCommand?
    var hovered3DPoint: Hovered3DPoint?
    var isShowingPencilPalette = false
    var customQAToleranceMM: Float?
    var exportedLOACSVURL: URL?

    mutating func resetOnScanRevision() {
        pendingMeasureStart = nil
        pointDeviations = []
        hovered3DPoint = nil
    }
}

/// Tab 5 (`Deliver`) isolated value-type UI state.
struct DeliverTabState {
    var selectedFormats: Set<ExportFormat> = [.plyBinary, .las, .ifc, .usdz]
    var lastExportResult: ExportResult?
    var exportError: String?
    var orthoGSDmm: Float = 10.0
    var orthoIncludeLinework = true
    var lastOrthoPNGURL: URL?
    var lastOrthoPGWURL: URL?
    var lastOrthoSummary: String?
    var isExporting = false
    var isGeneratingOrtho = false

    mutating func resetOnScanRevision() {
        lastExportResult = nil
        exportError = nil
    }
}

/// Modal sheets and picking mode flags for `ScanViewerView`.
struct ViewerModalState {
    var isShowingResumeCapture = false
    var isShowingKeyframeGallery = false
    var isShowingCRSSheet = false
    var isPickingControlPoint = false
    var inspectingBIMElement: BIMEditableElement?
    var inspectingIsReadOnly = false
    var isShowingBulkInspector = false
    var isShowingTemplatesSheet = false
    var isShowingIFCCatalogSheet = false
    var isShowingRefIFCImporter = false
    var isShowingHelpSheet = false
    var activeActivityReport: ActivityReport?

    var hasAnyModalPresented: Bool {
        isShowingResumeCapture ||
            isShowingKeyframeGallery ||
            isShowingCRSSheet ||
            inspectingBIMElement != nil ||
            isShowingBulkInspector ||
            isShowingTemplatesSheet ||
            isShowingIFCCatalogSheet ||
            isShowingRefIFCImporter ||
            isShowingHelpSheet ||
            activeActivityReport != nil
    }
}
