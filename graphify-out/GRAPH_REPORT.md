# Graph Report - PointCloudScanner  (2027-01-01)

## Corpus Check
- 111 files · ~137,960 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 12 file(s) not represented in the graph (top: .bin 4, (none) 3, .wkt2 1)

## Summary
- 2108 nodes · 4613 edges · 118 communities (90 shown, 28 thin omitted)
- Extraction: 87% EXTRACTED · 13% INFERRED · 0% AMBIGUOUS · INFERRED: 583 edges (avg confidence: 0.86)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `3b7f4ef2`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- ScanDocumentSession
- BulkBIMElementInspectorSheet
- 3. Phase B Locked Physics Upgrades (Next Milestone)
- BackgroundDepthProcessor
- Coordinator
- ScanViewerView
- CaptureFrameFilters
- RootNavigationView
- RoomPlanHybridBridge
- Capture & Hardware
- LiDARCaptureManager
- DatumAlignmentSession
- RenderSceneSnapshot
- CropBoxFaceHandle
- Sendable
- pages.yml
- base
- LiveCaptureView
- Foundation
- ScanRowView
- BIMElementInspectorSheet
- Coordinator
- PointCloudRenderer
- ActivityReport
- CoordinateSystemSheet
- SonosThemeTokens
- BIMAuthoringSession
- PosedKeyframeGallerySheet
- View
- OverlayLineVertex
- IFCTemplateCatalogSession
- OrbitCameraController
- MetalUnprojectUniforms
- Identifiable
- ObjectCaptureBridge
- UnifiedBIMObjectListView
- Field Reality Capture — Architecture Blueprint
- CustomAssemblyEditorSheet
- Shaders.metal
- UploadQueueSheetView
- .stopCapture
- .publishStatus
- MetalCapturePipeline
- MeshOut
- PointUniforms
- ModelTabInspectorView
- String
- String
- AppAppearanceTheme
- VerifyTabInspectorView
- .encodeHEIC
- Tab 4 — `Verify` (`⌘4`)
- PointCloudScannerTests
- .body
- StandardIFCPropertyComposerView
- SonosBottomSheetContainer
- ViewerToolTab
- unprojectLiDARDepth
- Getting Started & Device Tiers
- CameraViewPreset
- MeshUniforms
- project.yml
- PointCloudScanner
- String
- SwiftUI
- targets
- options
- Kind
- CameraViewPreset
- component
- .renderImage
- SBOM.cdx.json
- LiveCaptureView
- Interactive Controls
- BIMInspectorConfiguration
- HygieneTabState
- DocumentUndoController
- Field Reality Capture — Architecture Blueprint
- capture_help_screenshots.sh
- .swiftlint.yml
- IFCEntityDetailView
- generate_sbom.sh
- Field Reality Capture — Product Charter
- .saveCapturedScan
- 10-glossary-and-standards.md
- MetalWorldSample
- CaseIterable
- Appendix A: Software Bill of Materials (SBOM)
- RoomPlanCaptureContainerView
- DatumTabInspectorView
- Tab 1 — `Hygiene` (`⌘1`)
- PencilQuickPaletteView
- MetalUnprojectStats
- ThemedRootContainer
- .stopAndExportPriorsWithWorldMap
- DeliverTabInspectorView
- AEC Field Reality Capture — Screen-by-Screen Operational UI Outline
- Screen 4 — Supporting Modal Sheets
- MetricKeyframeEncoder.swift
- QAQCPressureTests
- CaptureTelemetrySnapshot
- PointCloudScanner
- RelatePrimitiveMode
- IFCSchemaTemplateSheet
- PointCloudRenderer.swift
- BIMFilterAndCurationTests
- Interactive Controls
- Scan Capture & Hygiene Specification
- CaptureConfiguration
- ScanBundleStore.swift

## God Nodes (most connected - your core abstractions)
1. `LiDARCaptureManager` - 81 edges
2. `ScanDocumentSession` - 79 edges
3. `BIMAuthoringSession` - 72 edges
4. `RenderSceneSnapshot` - 55 edges
5. `ScanViewerView` - 48 edges
6. `PointCloudRenderer` - 46 edges
7. `BulkBIMElementInspectorSheet` - 44 edges
8. `ModelTabState` - 39 edges
9. `SonosThemeTokens` - 39 edges
10. `BIMElementInspectorSheet` - 37 edges

## Surprising Connections (you probably didn't know these)
- `Tab 3: `Model` (`⌘3` — `ScanViewerView+ModelTab.swift`)` --references--> `BulkBIMElementInspectorSheet`  [INFERRED]
  docs/UI_OPERATIONAL_OUTLINE.md → Sources/UI/Viewer/BulkBIMElementInspectorSheet.swift
- `4. `IFCSchemaTemplateSheet` (Contracted IFC Schema Normalizer)` --references--> `IFCSchemaTemplateSheet`  [INFERRED]
  docs/help/09-supporting-sheets.md → Sources/UI/BIM/IFCSchemaTemplateSheet.swift
- `Interactive Controls` --references--> `CropBoxGripMath`  [INFERRED]
  docs/help/04-tab-hygiene.md → Sources/Rendering/CropBoxGripMath.swift
- `4. What is the ideal scanning distance?` --references--> `LiveCaptureView`  [INFERRED]
  docs/help/11-faq.md → Sources/UI/Capture/LiveCaptureView.swift
- `B.6 1-Tap Submap Loop-Closure ICP Stitch & Live Coaching HUD` --references--> `LiveCaptureView`  [INFERRED]
  docs/SCAN_CAPTURE_AND_HYGIENE_SPEC.md → Sources/UI/Capture/LiveCaptureView.swift

## Import Cycles
- None detected.

## Communities (118 total, 28 thin omitted)

### Community 1 - "BulkBIMElementInspectorSheet"
Cohesion: 0.07
Nodes (20): CustomBIMArchetypeStore, BulkBIMElementInspectorSheet, .aggregatedMissingCounts, .allPreviewItemsReadyForSignOff, .commonEntityName, .commonSection, .mepItems, .mepSectionContent (+12 more)

### Community 2 - "3. Phase B Locked Physics Upgrades (Next Milestone)"
Cohesion: 0.29
Nodes (7): 3. Phase B Locked Physics Upgrades (Next Milestone), B.1 Profile-Tiered Physics Gates (ON by default, individually overridable), B.2 `cos²θ / d²` Incidence Weighting, B.3 Raw vs. Smoothed Depth Disagreement Gate, B.4 Depth-Map Sensor Rim Vignette Mask, B.5 Huber / Normal-Consistent Surfel Voxel Accumulator, B.6 1-Tap Submap Loop-Closure ICP Stitch & Live Coaching HUD

### Community 3 - "BackgroundDepthProcessor"
Cohesion: 0.14
Nodes (4): BackgroundDepthProcessor, IngestFrameStats, MeshAnchorSnapshot, State

### Community 6 - "ScanViewerView"
Cohesion: 0.10
Nodes (11): CameraCommand, ScanViewerView, .activeTheme, .body, .iPadKeyboardShortcuts, .primaryCanvasCallbacks, .splitDividerSummary, .viewportCanvas (+3 more)

### Community 7 - "CaptureFrameFilters"
Cohesion: 0.06
Nodes (18): CaptureFrameFilters, DepthNormalSample, PoseGateDecision, ingest, skipPoseUnchanged, skipVelocityTooFast, PoseMotionSample, RangeCoachingZone (+10 more)

### Community 8 - "RootNavigationView"
Cohesion: 0.12
Nodes (10): RootNavigationView, .activeTheme, .body, .compactStackLayout, .emptyDetailView, .errorAlertBinding, .navigationShell, .regularSplitLayout (+2 more)

### Community 9 - "RoomPlanHybridBridge"
Cohesion: 0.16
Nodes (4): RoomPlanHybridBridge, .arSession, .captureSession, .isSupported

### Community 10 - "Capture & Hardware"
Cohesion: 0.11
Nodes (18): 10. How do I enforce my firm's or client's Revit IFC parameters in the field?, 11. Why does QA show some elements as "Occluded" instead of "Missing"?, 12. How do I import a 2D Metric Orthophoto into Revit, AutoCAD, or Civil 3D at true 1:1 scale?, 13. Does the Help System work offline on a jobsite?, 1. Which iPhones and iPads can run live LiDAR scanning?, 2. What can I do on an iPad mini or standard iPad without LiDAR?, 3. Why did Live Capture show a "Low Light (Untextured)" warning?, 4. What is the ideal scanning distance? (+10 more)

### Community 11 - "LiDARCaptureManager"
Cohesion: 0.09
Nodes (8): LiDARCaptureManager, .activeDisplaySession, .isAwaitingWorldMapRelocalization, .isNearPointBudget, .isObjectCaptureSupported, .isRoomPlanSupported, .pointBudgetRatio, .thermalBannerMessage

### Community 13 - "RenderSceneSnapshot"
Cohesion: 0.06
Nodes (26): MeshDisplayMode, hidden, .id, shaded, textured, wireframe, MetalViewportCallbacks, PointColorMode (+18 more)

### Community 14 - "CropBoxFaceHandle"
Cohesion: 0.12
Nodes (13): CropBoxFaceHandle, .axisDirection, .baseColorRGBA, .displayLabel, maxX, maxY, maxZ, minX (+5 more)

### Community 15 - "Sendable"
Cohesion: 0.06
Nodes (29): CryptoKit, BackgroundFileUploadTransport, BackgroundUploadSessionDelegate, HTTPMultipartUploadTransport, KeyframeSnapshotStager, MockUploadTransport, MultipartFileBuilder, UploadDestinationConfig (+21 more)

### Community 16 - "pages.yml"
Cohesion: 0.06
Nodes (33): concurrency, cancel-in-progress, group, environment, runs-on, steps, name, url (+25 more)

### Community 17 - "base"
Cohesion: 0.08
Nodes (26): ASSETCATALOG_COMPILER_APPICON_NAME, ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME, BUNDLE_LOADER, CODE_SIGN_STYLE, CURRENT_PROJECT_VERSION, DEVELOPMENT_TEAM, ENABLE_PREVIEWS, GENERATE_INFOPLIST_FILE (+18 more)

### Community 19 - "Foundation"
Cohesion: 0.23
Nodes (4): CoreGraphics, Foundation, Observation, simd

### Community 20 - "ScanRowView"
Cohesion: 0.21
Nodes (3): ScanRowView, .body, .statusDotColor

### Community 21 - "BIMElementInspectorSheet"
Cohesion: 0.21
Nodes (10): BIMElementInspectorSheet, .disciplineSection, .identitySection, .isGroup, .isWall, .mepSection, .normalOrientationSection, .openingSection (+2 more)

### Community 24 - "ActivityReport"
Cohesion: 0.16
Nodes (11): ActivityReport, ActivityReportMetric, ActivityReportOutcome, attention, completed, noChange, ActivityReportSheet, .body (+3 more)

### Community 25 - "CoordinateSystemSheet"
Cohesion: 0.15
Nodes (7): CoordinateSystemSheet, .body, .controlPointsSection, .crsDefinitionSection, .lmvMatrixSection, .mapConversionSection, .validation

### Community 26 - "SonosThemeTokens"
Cohesion: 0.08
Nodes (21): .title, SonosThemeTokens, SonosActionTileCard, .body, SonosCardModifier, SonosFloatingActiveBar, .body, SonosInspectorSurfaceModifier (+13 more)

### Community 27 - "BIMAuthoringSession"
Cohesion: 0.09
Nodes (5): BIMAuthoringSession, .bimReadinessSummary, .selectedGroup, .selectedGroupID, .body

### Community 28 - "PosedKeyframeGallerySheet"
Cohesion: 0.25
Nodes (3): 5. `PosedKeyframeGallerySheet` (Upright Field Photos), PosedKeyframeGallerySheet, .body

### Community 29 - "View"
Cohesion: 0.15
Nodes (6): CaptureFinalizationHandoffView, .body, .isProcessing, .navigationTitle, FieldPalette, .apsReadinessSection

### Community 30 - "OverlayLineVertex"
Cohesion: 0.23
Nodes (3): OverlayGeometryBuffers, OverlayLineVertex, SceneOverlayGeometryBuilder

### Community 31 - "IFCTemplateCatalogSession"
Cohesion: 0.20
Nodes (3): .body, IFCTemplateCatalogSession, .activeTemplate

### Community 32 - "OrbitCameraController"
Cohesion: 0.19
Nodes (4): OrbitCameraController, .eyePosition, .safeUpVector, .viewMatrix

### Community 33 - "MetalUnprojectUniforms"
Cohesion: 0.06
Nodes (30): MetalUnprojectUniforms, cx, cy, depthSize, enableFlyingPixelFilter, enableGrazingGate, enableHuberNormals, enableRawSmoothGate (+22 more)

### Community 34 - "Identifiable"
Cohesion: 0.31
Nodes (7): FieldHelpSheetView, .body, .filteredElements, .filteredPages, OfflineHelpElement, OfflineHelpIndex, OfflineHelpPage

### Community 35 - "ObjectCaptureBridge"
Cohesion: 0.07
Nodes (20): RealityKit, _RealityKit_SwiftUI, ObjectCaptureBridge, .isSupported, ObjectCaptureContainerView, .body, ObjectCapturePhase, capturing (+12 more)

### Community 36 - "UnifiedBIMObjectListView"
Cohesion: 0.12
Nodes (9): View, .selectEditSection, SelectedBIMElementCardView, .body, UnifiedBIMObjectListView, .body, ViewerAxisSlider, .body (+1 more)

### Community 37 - "Field Reality Capture — Architecture Blueprint"
Cohesion: 0.16
Nodes (11): LineVertex, color, position, MeshVertexIn, color, normal, position, uv (+3 more)

### Community 38 - "CustomAssemblyEditorSheet"
Cohesion: 0.15
Nodes (8): .body, .body, CustomAssemblyEditorSheet, .canSave, .valueContext, CustomIFCEntityPickerSheet, .body, .matchingEntities

### Community 39 - "Shaders.metal"
Cohesion: 0.23
Nodes (10): CameraQuadOut cameraBackgroundVertexShader(), deviationColor(), heatmapColor(), lineFragmentShader(), LineOut, color, lineVertexShader(), meshVertexShader() (+2 more)

### Community 40 - "UploadQueueSheetView"
Cohesion: 0.16
Nodes (8): Informative / Read-Only Elements, Interactive Controls, Screen 1 — Scan Library, Informative / Read-Only Elements, Interactive Controls, Tab 5 — `Deliver` (`⌘5`), UploadQueueSheetView, .body

### Community 41 - ".stopCapture"
Cohesion: 0.14
Nodes (6): Hardware & Compute Optimization Roadmap, Related Tagged Future Items, Sprint 1 — P0 Immediate Stability, Precision & Field-Session Endurance, Sprint 3 — P1/P2 Equipment Object Capture (`STEP`/MCAD Bridge), GPU UV Baker & ANE Pinning, .alertBanners, .liveToolButtons

### Community 42 - ".publishStatus"
Cohesion: 0.08
Nodes (4): HygieneConditioningSession, HygieneTabInspectorView, .body, .meshConditioningCard

### Community 43 - "MetalCapturePipeline"
Cohesion: 0.06
Nodes (17): CoreVideo, FrameProcessInput, FrameRejectCounters, GPUCompletionBox, MetalCapturePipeline, MetalUnprojectStatsRaw, MetalUnprojectUniforms, MetalWorldSample (+9 more)

### Community 44 - "MeshOut"
Cohesion: 0.22
Nodes (9): CameraQuadOut, texCoord, MeshOut, color, normal, uv, pointFragmentShader(), PointOut (+1 more)

### Community 45 - "PointUniforms"
Cohesion: 0.17
Nodes (12): PointUniforms, colorMode, cropEnabled, cropMax, cropMin, hasDeviationBuffer, hasFlagsBuffer, maxElevation (+4 more)

### Community 46 - "ModelTabInspectorView"
Cohesion: 0.07
Nodes (14): AutoClassifyPanelView, .body, IFCConstraintReviewCardView, ModelTabInspectorView, .body, .createNewSection, .mepRunControls, .mepSummarySections (+6 more)

### Community 47 - "String"
Cohesion: 0.12
Nodes (17): CapturePipelineStage, demo, envelopeOnly, envelopePlusMEP, imported, lidarCloud, .shortBadge, OperationalHealth (+9 more)

### Community 48 - "String"
Cohesion: 0.24
Nodes (7): CaptureFinalizationState, CaptureFinalizationStep, CaptureStepStatus, active, completed, pending, warning

### Community 49 - "AppAppearanceTheme"
Cohesion: 0.11
Nodes (16): .tokens, AppAppearanceTheme, .accentColor, .accentForegroundColor, daylightHighContrast, .displayName, hpsDark, .id (+8 more)

### Community 50 - "VerifyTabInspectorView"
Cohesion: 0.17
Nodes (5): VerifyTabInspectorView, .body, .measureControls, .previewControls, .qaLOAControls

### Community 52 - "Tab 4 — `Verify` (`⌘4`)"
Cohesion: 0.22
Nodes (8): Informative / Read-Only Elements, Interactive Controls, Interactive Controls, Interactive Controls, Sub-Mode 1: `Preview`, Sub-Mode 2: `Measure`, Sub-Mode 3: `QA / LOA` (Exact Point-to-Triangle Accuracy & Coverage), Tab 4 — `Verify` (`⌘4`)

### Community 53 - "PointCloudScannerTests"
Cohesion: 0.22
Nodes (9): target, sources, dependencies, platform, settings, sources, type, path (+1 more)

### Community 55 - "StandardIFCPropertyComposerView"
Cohesion: 0.15
Nodes (10): 1. `BIMElementInspectorSheet` (Single Element Authoring), .customParametersSection, StandardIFCPropertyComposerView, .activePropRecord, .availableProps, .availablePsets, .body, .valuePicklist (+2 more)

### Community 56 - "SonosBottomSheetContainer"
Cohesion: 0.27
Nodes (8): SonosBottomSheetContainer, .baseHeight, .body, .effectiveHeight, SonosSheetDetent, expanded, half, peek

### Community 57 - "ViewerToolTab"
Cohesion: 0.11
Nodes (16): OperationalStatusStripView, .body, SonosOperationalHeaderView, .readinessText, .statusDotColor, WorkflowTabBarView, .body, .inspectorSidebar (+8 more)

### Community 58 - "unprojectLiDARDepth"
Cohesion: 0.16
Nodes (8): Sprint 2 — P1 Metal Zero-Copy Compute & Metric Photogrammetry Keyframes, Informative / Read-Only Elements, Interactive Controls, Screen 2 — Live Capture, cameraBackgroundFragmentShader(), convertYCbCrToRGBA(), meshFragmentShader(), unprojectLiDARDepth()

### Community 59 - "Getting Started & Device Tiers"
Cohesion: 0.29
Nodes (6): 1. End-to-End Field Workflow, 2. Supported Apple Device Classes, 3. 3D Viewport Gestures & iPad Keyboard Shortcuts, Getting Started & Device Tiers, iPad Hardware Keyboard Shortcuts, Touch & Trackpad Gestures

### Community 60 - "CameraViewPreset"
Cohesion: 0.15
Nodes (13): CameraViewPreset, back, bottom, .cubeFaces, .displayName, front, homeIso, .id (+5 more)

### Community 61 - "MeshUniforms"
Cohesion: 0.29
Nodes (6): MeshUniforms, isWireframe, maxElevation, minElevation, useTexture, viewProjectionMatrix

### Community 62 - "project.yml"
Cohesion: 0.29
Nodes (6): name, packages, RealityGeometryKernel, path, settings, targets

### Community 63 - "PointCloudScanner"
Cohesion: 0.29
Nodes (7): package, product, dependencies, platform, settings, type, PointCloudScanner

### Community 64 - "String"
Cohesion: 0.13
Nodes (13): CaptureFinalizationPhase, failed, idle, .isPresented, processing, readyForHandoff, CaptureFinalizationSummary, .hasWorldMap (+5 more)

### Community 65 - "SwiftUI"
Cohesion: 0.19
Nodes (6): RealityGeometryCore, RealityGeometryIFC, RealityGeometryMedia, RoomPlan, SwiftUI, UIKit

### Community 66 - "targets"
Cohesion: 0.33
Nodes (6): targets, build, test, schemes, PointCloudScanner, targets

### Community 67 - "options"
Cohesion: 0.33
Nodes (6): iOS, options, bundleIdPrefix, createIntermediateGroups, deploymentTarget, xcodeVersion

### Community 68 - "Kind"
Cohesion: 0.15
Nodes (9): Kind, fitHome, focusBounds, orbitDelta, preset, setOrthographic, CameraOrientationState, .orientationState (+1 more)

### Community 69 - "CameraViewPreset"
Cohesion: 0.16
Nodes (7): ViewCubeGeometry, CubeFaceDef, ProjectedFace, ViewCubeOverlayView, .body, .compactPhoneCluster, .regularPadCluster

### Community 71 - "component"
Cohesion: 0.20
Nodes (10): bom-ref, description, name, properties, type, version, metadata, component (+2 more)

### Community 73 - "SBOM.cdx.json"
Cohesion: 0.25
Nodes (7): bomFormat, components, dependencies, $schema, serialNumber, specVersion, version

### Community 74 - "LiveCaptureView"
Cohesion: 0.21
Nodes (5): LiveCaptureView, .body, .bottomControls, .captureSettingsSheet, .isARLockedOverlay

### Community 75 - "Interactive Controls"
Cohesion: 0.22
Nodes (8): Informative / Read-Only Elements, Interactive Controls, Interactive Controls, Interactive Controls, Sub-Mode 1: `Select / Edit` (Curation, Phase E Snaps & Bulk Authoring), Sub-Mode 2: `Create New` (Manual Precision Authoring), Sub-Mode 3: `Auto-Classify` (6-Stage Deterministic Solver), Tab 3 — `Model` (`⌘3`)

### Community 77 - "HygieneTabState"
Cohesion: 0.18
Nodes (4): ViewerRenderSnapshotBuilder, SnapshotInput, HygieneTabState, .cropBox

### Community 78 - "DocumentUndoController"
Cohesion: 0.10
Nodes (13): DocumentUndoController, BIMSnapshot, Entry, Payload, bim, .holdsPointBuffer, pointsAndBIM, PointAndBIMSnapshot (+5 more)

### Community 79 - "Field Reality Capture — Architecture Blueprint"
Cohesion: 0.29
Nodes (6): 1. Two-Unit Workspace Layout, 2. End-to-End Data Flow, 3. Viewer Tab Responsibilities & Landing Logic, 4. `.pcscan` On-Disk Bundle Contract, 5. Governance & Concurrency Boundaries, Field Reality Capture — Architecture Blueprint

### Community 80 - "capture_help_screenshots.sh"
Cohesion: 0.67
Nodes (3): capture_device(), PATH, capture_help_screenshots.sh script

### Community 81 - ".swiftlint.yml"
Cohesion: 0.50
Nodes (3): disabled_rules, excluded, included

### Community 82 - "IFCEntityDetailView"
Cohesion: 0.19
Nodes (7): IFCEntityDetailView, .body, .predefinedTypes, .psets, IFCStandardCatalogBrowserSheet, .body, .results

### Community 84 - "Field Reality Capture — Product Charter"
Cohesion: 0.33
Nodes (6): 1. Mission & Product Identity, 2. Target AEC Field Personas, 3. Workflow-First Design Principle, 4. Non-Negotiable Standards & Governance Commitments, 5. Hardware Tier Strategy (`iOS / iPadOS 18.0+`), Field Reality Capture — Product Charter

### Community 87 - "MetalWorldSample"
Cohesion: 0.20
Nodes (10): MetalWorldSample, colorAndConfidence, cosIncidence, depth, hasNormal, normal, pad0, pad1 (+2 more)

### Community 88 - "CaseIterable"
Cohesion: 0.09
Nodes (21): InspectViewMode, .id, ifcPreview, mesh, overlay, pointCloudOnly, RelateInteractionMode, autoClassify (+13 more)

### Community 89 - "Appendix A: Software Bill of Materials (SBOM)"
Cohesion: 0.40
Nodes (5): A.1 First-Party Internal Swift Package (`RealityGeometryKernel`), A.2 Runtime Dependencies (Apple First-Party OS Frameworks), A.3 Build & Quality Toolchain (Development Only — Not Shipped in App Binary), A.4 Bundled Open-Standards Reference Data, Appendix A: Software Bill of Materials (SBOM)

### Community 91 - "DatumTabInspectorView"
Cohesion: 0.33
Nodes (3): DatumTabInspectorView, .body, .toolContent

### Community 93 - "Tab 1 — `Hygiene` (`⌘1`)"
Cohesion: 0.50
Nodes (3): Informative / Read-Only Elements, Interactive Controls, Tab 1 — `Hygiene` (`⌘1`)

### Community 94 - "PencilQuickPaletteView"
Cohesion: 0.21
Nodes (5): Informative / Read-Only Elements, Interactive Controls, Screen 3 — 3D Viewport & HUD, PencilQuickPaletteView, .body

### Community 96 - "MetalUnprojectStats"
Cohesion: 0.29
Nodes (6): MetalUnprojectStats, flyingRejected, grazingRejected, outCount, rimMasked, temporalRejected

### Community 97 - "ThemedRootContainer"
Cohesion: 0.33
Nodes (4): PointCloudScannerApp, .body, ThemedRootContainer, .body

### Community 99 - "DeliverTabInspectorView"
Cohesion: 0.14
Nodes (4): DeliverTabInspectorView, .body, .selectedWallGroupForOrtho, DeliverTabState

### Community 100 - "AEC Field Reality Capture — Screen-by-Screen Operational UI Outline"
Cohesion: 0.17
Nodes (12): AEC Field Reality Capture — Screen-by-Screen Operational UI Outline, Companion Architecture & Governance Documentation, Navigation Map (Workflow-Ordered), Screen 1: Jobsite Captures (`RootNavigationView`), Screen 2: Live Capture (`LiveCaptureView`), Screen 3: 3D Scan Viewer (`ScanViewerView` + 5 Modular Tab Views), Screen 4: Supporting Sheets, Tab 1: `Hygiene` (`⌘1` — `ScanViewerView+HygieneTab.swift`) (+4 more)

### Community 101 - "Screen 4 — Supporting Modal Sheets"
Cohesion: 0.33
Nodes (5): 2. `BulkBIMElementInspectorSheet` (Revit-Style `<Varies>` Multi-Edit), 3. `CoordinateSystemSheet` (OGC WKT2 & Helmert Registration), 4. `IFCSchemaTemplateSheet` (Contracted IFC Schema Normalizer), 6. `UploadQueueSheetView` (Background Transfer Manager), Screen 4 — Supporting Modal Sheets

### Community 102 - "MetricKeyframeEncoder.swift"
Cohesion: 0.22
Nodes (7): ARKit, AVFoundation, CoreImage, ImageIO, os, SceneKit, UniformTypeIdentifiers

### Community 103 - "QAQCPressureTests"
Cohesion: 0.20
Nodes (5): AEC Field Reality Capture (iOS & iPadOS), Build & Verify, Capabilities, Governance & Documentation, QAQCPressureTests

### Community 105 - "PointCloudScanner"
Cohesion: 0.19
Nodes (4): PointCloudScanner, IFCStandardCatalogTests, Phase2And3Tests, XCTest

### Community 106 - "RelatePrimitiveMode"
Cohesion: 0.40
Nodes (5): RelatePrimitiveMode, cylinder, duct, .id, plane

### Community 107 - "IFCSchemaTemplateSheet"
Cohesion: 0.40
Nodes (3): IFCSchemaTemplateEditorView, .body, IFCSchemaTemplateSheet

### Community 112 - "Interactive Controls"
Cohesion: 0.50
Nodes (3): Informative / Read-Only Elements, Interactive Controls, Tab 2 — `Datum` (`⌘2`)

### Community 113 - "Scan Capture & Hygiene Specification"
Cohesion: 0.50
Nodes (3): 1. Survey-Fidelity Invariant, 2. Live Capture Pipeline (Implemented in Phase 0 / Unified Capture), Scan Capture & Hygiene Specification

## Knowledge Gaps
- **319 isolated node(s):** `.structuralTopologySummarySections`, `.activeTheme`, `.viewportModeCornerLabel`, `.splitDividerSummary`, `.aggregatedMissingCounts` (+314 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 796 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **28 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `View` connect `UnifiedBIMObjectListView` to `BulkBIMElementInspectorSheet`, `ScanViewerView`, `RootNavigationView`, `ScanRowView`, `BIMElementInspectorSheet`, `SonosThemeTokens`, `View`, `IFCTemplateCatalogSession`, `CustomAssemblyEditorSheet`, `.publishStatus`, `ModelTabInspectorView`, `VerifyTabInspectorView`, `StandardIFCPropertyComposerView`, `SonosBottomSheetContainer`, `ViewerToolTab`, `CameraViewPreset`, `LiveCaptureView`, `DatumTabInspectorView`, `PencilQuickPaletteView`, `ThemedRootContainer`, `DeliverTabInspectorView`, `IFCSchemaTemplateSheet`?**
  _High betweenness centrality (0.118) - this node is a cross-community bridge._
- **Are the 7 inferred relationships involving `LiDARCaptureManager` (e.g. with `ObjectCaptureBridge` and `ThermalPowerGovernor`) actually correct?**
  _`LiDARCaptureManager` has 7 INFERRED edges - model-reasoned connections that need verification._
- **What connects `.structuralTopologySummarySections`, `.activeTheme`, `.viewportModeCornerLabel` to the rest of the system?**
  _319 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `ScanDocumentSession` be split into smaller, more focused modules?**
  _Cohesion score 0.13333333333333333 - nodes in this community are weakly interconnected._
- **Why does `LiDARCaptureManager` connect `LiDARCaptureManager` to `BackgroundDepthProcessor`, `Coordinator`, `CaptureFrameFilters`, `RoomPlanHybridBridge`, `ObjectCaptureBridge`, `.stopCapture`, `MetalCapturePipeline`, `String`, `String`, `.renderImage`, `LiveCaptureView`, `MetricKeyframeEncoder.swift`, `CaptureTelemetrySnapshot`, `CaptureConfiguration`, `.updateViewport`?**
  _High betweenness centrality (0.096) - this node is a cross-community bridge._
- **Are the 34 inferred relationships involving `ScanDocumentSession` (e.g. with `DocumentUndoController` and `.applyBulkBIMPatch()`) actually correct?**
  _`ScanDocumentSession` has 34 INFERRED edges - model-reasoned connections that need verification._
- **Should `BulkBIMElementInspectorSheet` be split into smaller, more focused modules?**
  _Cohesion score 0.06648575305291723 - nodes in this community are weakly interconnected._