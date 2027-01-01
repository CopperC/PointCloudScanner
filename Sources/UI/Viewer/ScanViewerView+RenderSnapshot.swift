import Foundation
import simd

extension ScanViewerView {
    func makeRenderSceneSnapshot() -> RenderSceneSnapshot {
        let picking = isPickingControlPoint ||
            isQuickRulerActive ||
            (selectedTool == .verify && verifySubMode == .measure) ||
            (selectedTool == .model && relateInteractionMode == .createNew && (relatePrimitiveMode != .plane || planarSelection == nil))
        let showCloud = !(selectedTool == .verify && (inspectViewMode == .ifcPreview || inspectViewMode == .mesh))
        let showBIM = !(selectedTool == .verify && inspectViewMode == .pointCloudOnly)
        let activeMeshMode: MeshDisplayMode = (selectedTool == .verify && inspectViewMode == .mesh) ? meshDisplayMode : .hidden

        return RenderSceneSnapshot(
            points: viewModel.activePoints,
            pointLabels: viewModel.activeLabels,
            pointDeviations: pointDeviations,
            scanRevision: viewModel.activeScanRevision,
            colorMode: colorMode,
            pointSize: pointSize,
            minConfidence: selectedTool == .hygiene ? filterConfidence : previewMinConfidence,
            showFloorGrid: showFloorGrid,
            showPointCloud: showCloud,
            showBIMObjects: showBIM,
            cropPreviewBox: activeCropBox,
            measurements: viewModel.activeMeasurements,
            pendingMeasurementStart: pendingMeasureStart,
            planarSelection: selectedTool == .model && relateInteractionMode == .createNew ? planarSelection : nil,
            planarSeedPicks: selectedTool == .model && relateInteractionMode == .createNew ? planarSeedPicks : [],
            planeVisibility: planeVisibility,
            previewExtrusionThicknessMeters: selectedSemanticClass == .wall
                ? selectedWallPreset.nominalThicknessMeters
                : selectedSemanticClass.defaultExtrusionThicknessMeters,
            previewSemanticClass: selectedSemanticClass,
            previewLocationLine: .finishFaceInterior,
            previewHighlightIndices: activeAutoClassifyPreviewIndices,
            structuralEdges: viewModel.activeEdges,
            structuralCorners: viewModel.activeCorners,
            wallOpenings: viewModel.activeOpenings,
            mepRuns: viewModel.activeMEPRuns,
            penetrations: viewModel.activePenetrations,
            keyframes: viewModel.activeKeyframes,
            controlPoints: viewModel.activeSpatialReference.controlPoints,
            trueNorthAzimuthDegrees: viewModel.activeSpatialReference.mapConversion.trueNorthAzimuthDegrees,
            sceneTopology: viewModel.activeTopology,
            showTopologyOverlay: showTopologyOverlay,
            reconstructedMesh: viewModel.activeMesh,
            meshTextureJPEG: viewModel.activeMeshTextureJPEG,
            meshRevision: viewModel.meshRevision,
            meshDisplayMode: activeMeshMode,
            classifiedGroups: viewModel.activeGroups,
            groupIndices: viewModel.activeGroupIndices,
            selectedBIMTarget: viewModel.selectedBIMTarget,
            multiSelectedBIMTargets: selectedTool == .model && relateInteractionMode == .selectEdit && isMultiSelectMode ? multiSelectedTargets : [],
            isPickingPoint: picking,
            fitTrigger: fitTrigger
        )
    }

    func makeViewportCallbacks() -> MetalViewportCallbacks {
        MetalViewportCallbacks(
            onTapPoint: handleViewportTap(_:),
            onTapBIMTarget: { tapped in
                if selectedTool == .model, relateInteractionMode == .selectEdit, isMultiSelectMode {
                    if let tapped {
                        if multiSelectedTargets.contains(tapped) {
                            multiSelectedTargets.remove(tapped)
                        } else {
                            multiSelectedTargets.insert(tapped)
                        }
                    }
                } else {
                    viewModel.selectedBIMTarget = tapped
                }
            },
            onProjectionUpdate: { projectedLabels = $0 },
            onCameraEyeChanged: { latestCameraEye = $0 }
        )
    }
}
