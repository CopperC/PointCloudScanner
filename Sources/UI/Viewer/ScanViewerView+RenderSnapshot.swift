import Foundation
import simd

enum ViewerRenderSnapshotBuilder {
    struct SnapshotInput {
        let selectedTool: ViewerToolTab
        let hygiene: HygieneTabState
        let model: ModelTabState
        let verify: VerifyTabState
        let isPickingControlPoint: Bool
        let viewportClearColor: SIMD4<Float>
        let isDarkViewport: Bool
        let pencilPrecisionMode: Bool
    }

    @MainActor
    static func buildSnapshot(
        document: ScanDocumentSession,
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

        let h = document.hygiene
        let d = document.datum
        let b = document.bim
        let floorY = StructuralIntersectionEngine.finishedFloorElevation(
            from: b.activeGroups,
            fallbackMinY: document.metadata.bounds.minY
        ) ?? document.metadata.bounds.minY

        return RenderSceneSnapshot(
            points: h.activePoints,
            pointLabels: b.activeLabels,
            pointDeviations: verify.pointDeviations,
            scanRevision: h.activeScanRevision,
            colorMode: verify.colorMode,
            pointSize: verify.pointSize,
            minConfidence: selectedTool == .hygiene ? hygiene.filterConfidence : verify.previewMinConfidence,
            showFloorGrid: verify.showFloorGrid,
            showPointCloud: showCloud,
            showBIMObjects: showBIM,
            cropPreviewBox: activeCrop,
            measurements: document.activeMeasurements,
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
            structuralEdges: b.activeEdges,
            structuralCorners: b.activeCorners,
            wallOpenings: b.activeOpenings,
            mepRuns: b.activeMEPRuns,
            penetrations: b.activePenetrations,
            keyframes: document.activeKeyframes,
            controlPoints: d.activeSpatialReference.controlPoints,
            trueNorthAzimuthDegrees: d.activeSpatialReference.mapConversion.trueNorthAzimuthDegrees,
            sceneTopology: h.activeTopology,
            showTopologyOverlay: verify.showTopologyOverlay,
            reconstructedMesh: h.activeMesh,
            meshTextureJPEG: h.activeMeshTextureJPEG,
            meshRevision: h.meshRevision,
            meshDisplayMode: activeMeshMode,
            classifiedGroups: b.activeGroups,
            groupIndices: b.activeGroupIndices,
            selectedBIMTarget: b.selectedBIMTarget,
            multiSelectedBIMTargets: selectedTool == .model && model.interactionMode == .selectEdit && model.isMultiSelectMode ? model.multiSelectedTargets : [],
            isPickingPoint: picking,
            fitTrigger: verify.fitTrigger,
            viewportClearColor: context.viewportClearColor,
            isDarkViewport: context.isDarkViewport,
            activeCropHandle: selectedTool == .hygiene ? hygiene.activeCropHandle : nil,
            hoveredCropHandle: selectedTool == .hygiene ? hygiene.hoveredCropHandle : nil,
            cameraCommand: verify.pendingCameraCommand,
            pencilPrecisionMode: context.pencilPrecisionMode,
            floorElevationY: floorY
        )
    }
}
