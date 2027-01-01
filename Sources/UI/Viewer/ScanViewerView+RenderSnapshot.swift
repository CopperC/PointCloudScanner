import Foundation
import simd

enum ViewerRenderSnapshotBuilder {
    @MainActor
    struct SnapshotInput {
        let selectedTool: ViewerToolTab
        let hygiene: HygieneTabState
        let model: ModelTabState
        let verify: VerifyTabState
        let isPickingControlPoint: Bool
    }

    @MainActor
    static func buildSnapshot(
        viewModel: ScanLibraryViewModel,
        context: SnapshotInput
    ) -> RenderSceneSnapshot {
        let selectedTool = context.selectedTool
        let hygiene = context.hygiene
        let model = context.model
        let verify = context.verify
        let picking = context.isPickingControlPoint ||
            verify.isQuickRulerActive ||
            (selectedTool == .verify && verify.subMode == .measure) ||
            (selectedTool == .model && model.interactionMode == .createNew && (model.primitiveMode != .plane || model.planarSelection == nil))
        let showCloud = !(selectedTool == .verify && (verify.inspectViewMode == .ifcPreview || verify.inspectViewMode == .mesh))
        let showBIM = !(selectedTool == .verify && verify.inspectViewMode == .pointCloudOnly)
        let activeMeshMode: MeshDisplayMode = (selectedTool == .verify && verify.inspectViewMode == .mesh) ? verify.meshDisplayMode : .hidden
        let activeCrop = selectedTool == .hygiene ? hygiene.cropBox : nil

        return RenderSceneSnapshot(
            points: viewModel.hygiene.activePoints,
            pointLabels: viewModel.bim.activeLabels,
            pointDeviations: verify.pointDeviations,
            scanRevision: viewModel.hygiene.activeScanRevision,
            colorMode: verify.colorMode,
            pointSize: verify.pointSize,
            minConfidence: selectedTool == .hygiene ? hygiene.filterConfidence : verify.previewMinConfidence,
            showFloorGrid: verify.showFloorGrid,
            showPointCloud: showCloud,
            showBIMObjects: showBIM,
            cropPreviewBox: activeCrop,
            measurements: viewModel.activeMeasurements,
            pendingMeasurementStart: verify.pendingMeasureStart,
            planarSelection: selectedTool == .model && model.interactionMode == .createNew ? model.planarSelection : nil,
            planarSeedPicks: selectedTool == .model && model.interactionMode == .createNew ? model.planarSeedPicks : [],
            planeVisibility: model.planeVisibility,
            previewExtrusionThicknessMeters: model.selectedSemanticClass == .wall
                ? model.selectedWallPreset.nominalThicknessMeters
                : model.selectedSemanticClass.defaultExtrusionThicknessMeters,
            previewSemanticClass: model.selectedSemanticClass,
            previewLocationLine: .finishFaceInterior,
            previewHighlightIndices: selectedTool == .model ? model.activeAutoClassifyPreviewIndices : [],
            structuralEdges: viewModel.bim.activeEdges,
            structuralCorners: viewModel.bim.activeCorners,
            wallOpenings: viewModel.bim.activeOpenings,
            mepRuns: viewModel.bim.activeMEPRuns,
            penetrations: viewModel.bim.activePenetrations,
            keyframes: viewModel.activeKeyframes,
            controlPoints: viewModel.datum.activeSpatialReference.controlPoints,
            trueNorthAzimuthDegrees: viewModel.datum.activeSpatialReference.mapConversion.trueNorthAzimuthDegrees,
            sceneTopology: viewModel.hygiene.activeTopology,
            showTopologyOverlay: verify.showTopologyOverlay,
            reconstructedMesh: viewModel.hygiene.activeMesh,
            meshTextureJPEG: viewModel.hygiene.activeMeshTextureJPEG,
            meshRevision: viewModel.hygiene.meshRevision,
            meshDisplayMode: activeMeshMode,
            classifiedGroups: viewModel.bim.activeGroups,
            groupIndices: viewModel.bim.activeGroupIndices,
            selectedBIMTarget: viewModel.bim.selectedBIMTarget,
            multiSelectedBIMTargets: selectedTool == .model && model.interactionMode == .selectEdit && model.isMultiSelectMode ? model.multiSelectedTargets : [],
            isPickingPoint: picking,
            fitTrigger: verify.fitTrigger
        )
    }
}
