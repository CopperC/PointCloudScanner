# Graph Report - PointCloudScanner  (2027-01-01)

## Corpus Check
- 109 files · ~135,717 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 12 file(s) not represented in the graph (top: .bin 4, (none) 3, .wkt2 1)

## Summary
- 2063 nodes · 4476 edges · 100 communities (85 shown, 15 thin omitted)
- Extraction: 87% EXTRACTED · 13% INFERRED · 0% AMBIGUOUS · INFERRED: 561 edges (avg confidence: 0.86)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `8bc7a026`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- ScanDocumentSession
- BulkBIMElementInspectorSheet
- 3. Phase B Locked Physics Upgrades (Next Milestone)
- BackgroundDepthProcessor
- RoomPlanHybridBridge
- ModelTabState
- ScanViewerView
- CaptureFrameFilters
- ScanLibraryViewModel
- ViewerToolTab
- Capture & Hardware
- LiDARCaptureManager
- Coordinator
- RenderSceneSnapshot
- CropBoxFaceHandle
- Sendable
- pages.yml
- base
- LiveCaptureView
- SwiftUI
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
- .body
- OrbitCameraController
- MetalUnprojectUniforms
- .project
- ObjectCaptureBridge
- SelectedBIMElementCardView
- Field Reality Capture — Architecture Blueprint
- UnifiedBIMObjectListView
- Shaders.metal
- UploadQueueSheetView
- .stopCapture
- .publishStatus
- MetalCapturePipeline.swift
- MeshOut
- PointUniforms
- ModelTabInspectorView
- String
- RootNavigationView
- AppAppearanceTheme
- SonosBottomSheetContainer
- .encodeHEIC
- Tab 4 — `Verify` (`⌘4`)
- PointCloudScannerTests
- ThermalMitigationPolicy
- StandardIFCPropertyComposerView
- SonosThemeTokens
- SonosOperationalHeaderView
- unprojectLiDARDepth
- Getting Started & Device Tiers
- CameraViewPreset
- MeshUniforms
- project.yml
- PointCloudScanner
- String
- Identifiable
- targets
- options
- Kind
- CameraViewPreset
- component
- .renderImage
- SBOM.cdx.json
- .body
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
- ViewerAxisSlider
- 10-glossary-and-standards.md
- MetalWorldSample
- CaseIterable
- Appendix A: Software Bill of Materials (SBOM)
- RelateInteractionMode
- CaptureSessionMode
- Tab 1 — `Hygiene` (`⌘1`)
- PencilQuickPaletteView
- MetalUnprojectStats
- RangeCoachingZone
- QAQCPressureTests
- PointCloudScannerApp

## God Nodes (most connected - your core abstractions)
1. `LiDARCaptureManager` - 81 edges
2. `ScanDocumentSession` - 79 edges
3. `BIMAuthoringSession` - 71 edges
4. `RenderSceneSnapshot` - 55 edges
5. `ScanViewerView` - 48 edges
6. `PointCloudRenderer` - 46 edges
7. `BulkBIMElementInspectorSheet` - 44 edges
8. `SonosThemeTokens` - 39 edges
9. `ModelTabState` - 38 edges
10. `OrbitCameraController` - 35 edges

## Surprising Connections (you probably didn't know these)
- `4. What is the ideal scanning distance?` --references--> `LiveCaptureView`  [INFERRED]
  docs/help/11-faq.md → Sources/UI/Capture/LiveCaptureView.swift
- `B.6 1-Tap Submap Loop-Closure ICP Stitch & Live Coaching HUD` --references--> `LiveCaptureView`  [INFERRED]
  docs/SCAN_CAPTURE_AND_HYGIENE_SPEC.md → Sources/UI/Capture/LiveCaptureView.swift
- `Screen 2: Live Capture (`LiveCaptureView`)` --references--> `LiveCaptureView`  [INFERRED]
  docs/UI_OPERATIONAL_OUTLINE.md → Sources/UI/Capture/LiveCaptureView.swift
- `Screen 1: Jobsite Captures (`RootNavigationView`)` --references--> `RootNavigationView`  [INFERRED]
  docs/UI_OPERATIONAL_OUTLINE.md → Sources/UI/Library/RootNavigationView.swift
- `Interactive Controls` --references--> `CropBoxGripMath`  [INFERRED]
  docs/help/04-tab-hygiene.md → Sources/Rendering/CropBoxGripMath.swift

## Import Cycles
- None detected.

## Communities (100 total, 15 thin omitted)

### Community 0 - "ScanDocumentSession"
Cohesion: 0.09
Nodes (3): ScanDocumentSession, DatumAlignmentSession, .measureControls

### Community 1 - "BulkBIMElementInspectorSheet"
Cohesion: 0.08
Nodes (22): Screen 3: 3D Scan Viewer (`ScanViewerView` + 5 Modular Tab Views), Tab 1: `Hygiene` (`⌘1` — `ScanViewerView+HygieneTab.swift`), Tab 2: `Datum` (`⌘2` — `ScanViewerView+DatumTab.swift`), Tab 3: `Model` (`⌘3` — `ScanViewerView+ModelTab.swift`), Tab 4: `Verify` (`⌘4` — `ScanViewerView+VerifyTab.swift`), Tab 5: `Deliver` (`⌘5` — `ScanViewerView+DeliverTab.swift`), BulkBIMElementInspectorSheet, .aggregatedMissingCounts (+14 more)

### Community 2 - "3. Phase B Locked Physics Upgrades (Next Milestone)"
Cohesion: 0.18
Nodes (10): 1. Survey-Fidelity Invariant, 2. Live Capture Pipeline (Implemented in Phase 0 / Unified Capture), 3. Phase B Locked Physics Upgrades (Next Milestone), B.1 Profile-Tiered Physics Gates (ON by default, individually overridable), B.2 `cos²θ / d²` Incidence Weighting, B.3 Raw vs. Smoothed Depth Disagreement Gate, B.4 Depth-Map Sensor Rim Vignette Mask, B.5 Huber / Normal-Consistent Surfel Voxel Accumulator (+2 more)

### Community 3 - "BackgroundDepthProcessor"
Cohesion: 0.12
Nodes (7): BackgroundDepthProcessor, FrameGateDecision, IngestFrameStats, MeshAnchorSnapshot, State, CaptureTelemetrySnapshot, .configuration

### Community 4 - "RoomPlanHybridBridge"
Cohesion: 0.09
Nodes (6): RoomPlanCaptureContainerView, RoomPlanHybridBridge, .arSession, .captureSession, .isSupported, RoomPlanOnceFlag

### Community 5 - "ModelTabState"
Cohesion: 0.10
Nodes (6): DeliverTabState, ModelTabState, .activeAutoClassifyPreviewIndices, VerifyTabState, ViewerModalState, .hasAnyModalPresented

### Community 6 - "ScanViewerView"
Cohesion: 0.18
Nodes (7): CameraCommand, ScanViewerView, .activeTheme, .iPadKeyboardShortcuts, .primaryCanvasCallbacks, .splitDividerSummary, .viewportModeCornerLabel

### Community 7 - "CaptureFrameFilters"
Cohesion: 0.13
Nodes (8): CaptureFrameFilters, DepthNormalSample, PoseGateDecision, ingest, skipPoseUnchanged, skipVelocityTooFast, PoseMotionSample, RawSmoothComparison

### Community 8 - "ScanLibraryViewModel"
Cohesion: 0.05
Nodes (14): Informative / Read-Only Elements, Interactive Controls, Tab 2 — `Datum` (`⌘2`), IFCSchemaTemplateEditorView, .body, IFCSchemaTemplateSheet, .body, IFCTemplateCatalogSession (+6 more)

### Community 9 - "ViewerToolTab"
Cohesion: 0.25
Nodes (8): ViewerToolTab, datum, deliver, hygiene, .id, model, .systemImage, verify

### Community 10 - "Capture & Hardware"
Cohesion: 0.11
Nodes (18): 10. How do I enforce my firm's or client's Revit IFC parameters in the field?, 11. Why does QA show some elements as "Occluded" instead of "Missing"?, 12. How do I import a 2D Metric Orthophoto into Revit, AutoCAD, or Civil 3D at true 1:1 scale?, 13. Does the Help System work offline on a jobsite?, 1. Which iPhones and iPads can run live LiDAR scanning?, 2. What can I do on an iPad mini or standard iPad without LiDAR?, 3. Why did Live Capture show a "Low Light (Untextured)" warning?, 4. What is the ideal scanning distance? (+10 more)

### Community 11 - "LiDARCaptureManager"
Cohesion: 0.08
Nodes (10): LiDARCaptureManager, .activeDisplaySession, .isAwaitingWorldMapRelocalization, .isNearPointBudget, .isObjectCaptureSupported, .isRoomPlanSupported, .pointBudgetRatio, .thermalBannerMessage (+2 more)

### Community 13 - "RenderSceneSnapshot"
Cohesion: 0.06
Nodes (28): MeshDisplayMode, hidden, .id, shaded, textured, wireframe, MetalViewportCallbacks, PointColorMode (+20 more)

### Community 14 - "CropBoxFaceHandle"
Cohesion: 0.11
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

### Community 18 - "LiveCaptureView"
Cohesion: 0.18
Nodes (3): CapturedScanPayload, LiveCaptureView, .isARLockedOverlay

### Community 19 - "SwiftUI"
Cohesion: 0.06
Nodes (24): ARKit, AVFoundation, CoreGraphics, CoreImage, CoreVideo, Foundation, ImageIO, Metal (+16 more)

### Community 20 - "ScanRowView"
Cohesion: 0.21
Nodes (3): ScanRowView, .body, .statusDotColor

### Community 21 - "BIMElementInspectorSheet"
Cohesion: 0.13
Nodes (11): BIMElementInspectorSheet, .body, .disciplineSection, .identitySection, .isGroup, .isWall, .normalOrientationSection, .valueContext (+3 more)

### Community 24 - "ActivityReport"
Cohesion: 0.06
Nodes (18): ActivityReport, ActivityReportMetric, ActivityReportOutcome, attention, completed, noChange, ActivityReportSheet, .body (+10 more)

### Community 25 - "CoordinateSystemSheet"
Cohesion: 0.16
Nodes (7): CoordinateSystemSheet, .body, .controlPointsSection, .crsDefinitionSection, .lmvMatrixSection, .mapConversionSection, .validation

### Community 26 - "SonosThemeTokens"
Cohesion: 0.14
Nodes (13): SonosActionTileCard, .body, SonosCardModifier, SonosFloatingActiveBar, .body, SonosInspectorSurfaceModifier, SonosKeyValueRow, .body (+5 more)

### Community 27 - "BIMAuthoringSession"
Cohesion: 0.07
Nodes (7): BIMAuthoringSession, .bimReadinessSummary, .selectedGroup, .selectedGroupID, .body, .mepRunControls, .mepSummarySections

### Community 28 - "PosedKeyframeGallerySheet"
Cohesion: 0.14
Nodes (9): 5. `PosedKeyframeGallerySheet` (Upright Field Photos), AEC Field Reality Capture — Screen-by-Screen Operational UI Outline, Companion Architecture & Governance Documentation, Navigation Map (Workflow-Ordered), Screen 1: Jobsite Captures (`RootNavigationView`), Screen 2: Live Capture (`LiveCaptureView`), Screen 4: Supporting Sheets, PosedKeyframeGallerySheet (+1 more)

### Community 29 - "View"
Cohesion: 0.18
Nodes (4): CaptureFinalizationHandoffView, .body, .isProcessing, .navigationTitle

### Community 30 - "OverlayLineVertex"
Cohesion: 0.24
Nodes (3): OverlayGeometryBuffers, OverlayLineVertex, SceneOverlayGeometryBuilder

### Community 32 - "OrbitCameraController"
Cohesion: 0.22
Nodes (6): CameraOrientationState, OrbitCameraController, .eyePosition, .orientationState, .safeUpVector, .viewMatrix

### Community 33 - "MetalUnprojectUniforms"
Cohesion: 0.06
Nodes (30): MetalUnprojectUniforms, cx, cy, depthSize, enableFlyingPixelFilter, enableGrazingGate, enableHuberNormals, enableRawSmoothGate (+22 more)

### Community 34 - ".project"
Cohesion: 0.15
Nodes (3): FieldCADErgonomicsTests, IFCStandardCatalogTests, Phase2And3Tests

### Community 35 - "ObjectCaptureBridge"
Cohesion: 0.08
Nodes (20): RealityKit, _RealityKit_SwiftUI, ObjectCaptureBridge, .isSupported, ObjectCaptureContainerView, .body, ObjectCapturePhase, capturing (+12 more)

### Community 36 - "SelectedBIMElementCardView"
Cohesion: 0.21
Nodes (6): .selectEditSection, .viewportHUD, .previewControls, SelectedBIMElementCardView, .body, ViewerBIMElementHelper

### Community 37 - "Field Reality Capture — Architecture Blueprint"
Cohesion: 0.15
Nodes (12): 4. `.pcscan` On-Disk Bundle Contract, LineVertex, color, position, MeshVertexIn, color, normal, position (+4 more)

### Community 39 - "Shaders.metal"
Cohesion: 0.23
Nodes (10): CameraQuadOut cameraBackgroundVertexShader(), deviationColor(), heatmapColor(), lineFragmentShader(), LineOut, color, lineVertexShader(), meshVertexShader() (+2 more)

### Community 40 - "UploadQueueSheetView"
Cohesion: 0.14
Nodes (11): Informative / Read-Only Elements, Interactive Controls, Tab 5 — `Deliver` (`⌘5`), 1. `BIMElementInspectorSheet` (Single Element Authoring), 2. `BulkBIMElementInspectorSheet` (Revit-Style `<Varies>` Multi-Edit), 3. `CoordinateSystemSheet` (OGC WKT2 & Helmert Registration), 4. `IFCSchemaTemplateSheet` (Contracted IFC Schema Normalizer), 6. `UploadQueueSheetView` (Background Transfer Manager) (+3 more)

### Community 41 - ".stopCapture"
Cohesion: 0.09
Nodes (7): Hardware & Compute Optimization Roadmap, Related Tagged Future Items, Sprint 1 — P0 Immediate Stability, Precision & Field-Session Endurance, Sprint 3 — P1/P2 Equipment Object Capture (`STEP`/MCAD Bridge), GPU UV Baker & ANE Pinning, .alertBanners, .liveToolButtons, ScanningOperationsTests

### Community 42 - ".publishStatus"
Cohesion: 0.08
Nodes (5): HygieneConditioningSession, HygieneTabInspectorView, .body, .captureQualityCard, .meshConditioningCard

### Community 43 - "MetalCapturePipeline.swift"
Cohesion: 0.06
Nodes (16): FrameProcessInput, FrameRejectCounters, GPUCompletionBox, MetalCapturePipeline, MetalUnprojectStatsRaw, MetalUnprojectUniforms, MetalWorldSample, .normal (+8 more)

### Community 44 - "MeshOut"
Cohesion: 0.22
Nodes (9): CameraQuadOut, texCoord, MeshOut, color, normal, uv, pointFragmentShader(), PointOut (+1 more)

### Community 45 - "PointUniforms"
Cohesion: 0.17
Nodes (12): PointUniforms, colorMode, cropEnabled, cropMax, cropMin, hasDeviationBuffer, hasFlagsBuffer, maxElevation (+4 more)

### Community 46 - "ModelTabInspectorView"
Cohesion: 0.11
Nodes (10): AutoClassifyPanelView, .body, IFCConstraintReviewCardView, ModelTabInspectorView, .createNewSection, .structuralTopologySummarySections, PlanarSelectionFitHelper, PlanarSelectionInspectorView (+2 more)

### Community 47 - "String"
Cohesion: 0.12
Nodes (17): CapturePipelineStage, demo, envelopeOnly, envelopePlusMEP, imported, lidarCloud, .shortBadge, OperationalHealth (+9 more)

### Community 48 - "RootNavigationView"
Cohesion: 0.13
Nodes (11): Informative / Read-Only Elements, Interactive Controls, Screen 1 — Scan Library, RootNavigationView, .activeTheme, .compactStackLayout, .emptyDetailView, .errorAlertBinding (+3 more)

### Community 49 - "AppAppearanceTheme"
Cohesion: 0.12
Nodes (14): AppAppearanceTheme, .accentColor, .accentForegroundColor, daylightHighContrast, .displayName, hpsDark, .id, .nextTheme (+6 more)

### Community 50 - "SonosBottomSheetContainer"
Cohesion: 0.27
Nodes (8): SonosBottomSheetContainer, .baseHeight, .body, .effectiveHeight, SonosSheetDetent, expanded, half, peek

### Community 52 - "Tab 4 — `Verify` (`⌘4`)"
Cohesion: 0.22
Nodes (8): Informative / Read-Only Elements, Interactive Controls, Interactive Controls, Interactive Controls, Sub-Mode 1: `Preview`, Sub-Mode 2: `Measure`, Sub-Mode 3: `QA / LOA` (Exact Point-to-Triangle Accuracy & Coverage), Tab 4 — `Verify` (`⌘4`)

### Community 53 - "PointCloudScannerTests"
Cohesion: 0.22
Nodes (9): target, sources, dependencies, platform, settings, sources, type, path (+1 more)

### Community 54 - "ThermalMitigationPolicy"
Cohesion: 0.16
Nodes (6): Informative / Read-Only Elements, Interactive Controls, Screen 2 — Live Capture, ThermalMitigationPolicy, ThermalPowerGovernor, ObserverBag

### Community 55 - "StandardIFCPropertyComposerView"
Cohesion: 0.12
Nodes (12): .customParametersSection, .mepSection, .openingSection, .psetWallCommonSection, StandardIFCPropertyComposerView, .activePropRecord, .availableProps, .availablePsets (+4 more)

### Community 56 - "SonosThemeTokens"
Cohesion: 0.20
Nodes (9): FieldPalette, SonosThemeTokens, .apsReadinessSection, WorkflowTabBarView, .body, SonosCanvasCornerTag, .body, SonosSplitMetricDivider (+1 more)

### Community 57 - "SonosOperationalHeaderView"
Cohesion: 0.15
Nodes (8): SonosPrimaryButtonStyle, OperationalStatusStripView, .body, SonosOperationalHeaderView, .body, .readinessText, .statusDotColor, .inspectorSidebar

### Community 58 - "unprojectLiDARDepth"
Cohesion: 0.24
Nodes (5): Sprint 2 — P1 Metal Zero-Copy Compute & Metric Photogrammetry Keyframes, cameraBackgroundFragmentShader(), convertYCbCrToRGBA(), meshFragmentShader(), unprojectLiDARDepth()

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
Cohesion: 0.16
Nodes (13): CaptureFinalizationPhase, failed, idle, .isPresented, processing, readyForHandoff, CaptureFinalizationState, CaptureFinalizationStep (+5 more)

### Community 65 - "Identifiable"
Cohesion: 0.31
Nodes (7): FieldHelpSheetView, .body, .filteredElements, .filteredPages, OfflineHelpElement, OfflineHelpIndex, OfflineHelpPage

### Community 66 - "targets"
Cohesion: 0.33
Nodes (6): targets, build, test, schemes, PointCloudScanner, targets

### Community 67 - "options"
Cohesion: 0.33
Nodes (6): iOS, options, bundleIdPrefix, createIntermediateGroups, deploymentTarget, xcodeVersion

### Community 68 - "Kind"
Cohesion: 0.20
Nodes (6): Kind, fitHome, focusBounds, orbitDelta, preset, setOrthographic

### Community 69 - "CameraViewPreset"
Cohesion: 0.15
Nodes (8): ViewCubeGeometry, CubeFaceDef, ProjectedFace, ViewCubeOverlayView, .body, .compactPhoneCluster, .regularPadCluster, .tokens

### Community 71 - "component"
Cohesion: 0.20
Nodes (10): bom-ref, description, name, properties, type, version, metadata, component (+2 more)

### Community 73 - "SBOM.cdx.json"
Cohesion: 0.25
Nodes (7): bomFormat, components, dependencies, $schema, serialNumber, specVersion, version

### Community 75 - "Interactive Controls"
Cohesion: 0.22
Nodes (8): Informative / Read-Only Elements, Interactive Controls, Interactive Controls, Interactive Controls, Sub-Mode 1: `Select / Edit` (Curation, Phase E Snaps & Bulk Authoring), Sub-Mode 2: `Create New` (Manual Precision Authoring), Sub-Mode 3: `Auto-Classify` (6-Stage Deterministic Solver), Tab 3 — `Model` (`⌘3`)

### Community 77 - "HygieneTabState"
Cohesion: 0.18
Nodes (3): SnapshotInput, HygieneTabState, .cropBox

### Community 78 - "DocumentUndoController"
Cohesion: 0.09
Nodes (14): DocumentUndoController, BIMSnapshot, Entry, Payload, bim, .holdsPointBuffer, pointsAndBIM, PointAndBIMSnapshot (+6 more)

### Community 79 - "Field Reality Capture — Architecture Blueprint"
Cohesion: 0.33
Nodes (5): 1. Two-Unit Workspace Layout, 2. End-to-End Data Flow, 3. Viewer Tab Responsibilities & Landing Logic, 5. Governance & Concurrency Boundaries, Field Reality Capture — Architecture Blueprint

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
Nodes (21): InspectViewMode, .id, ifcPreview, mesh, overlay, pointCloudOnly, RelatePrimitiveMode, cylinder (+13 more)

### Community 89 - "Appendix A: Software Bill of Materials (SBOM)"
Cohesion: 0.40
Nodes (5): A.1 First-Party Internal Swift Package (`RealityGeometryKernel`), A.2 Runtime Dependencies (Apple First-Party OS Frameworks), A.3 Build & Quality Toolchain (Development Only — Not Shipped in App Binary), A.4 Bundled Open-Standards Reference Data, Appendix A: Software Bill of Materials (SBOM)

### Community 90 - "RelateInteractionMode"
Cohesion: 0.40
Nodes (5): RelateInteractionMode, autoClassify, createNew, .id, selectEdit

### Community 91 - "CaptureSessionMode"
Cohesion: 0.24
Nodes (7): CaptureFinalizationSummary, .hasWorldMap, CaptureSessionMode, .id, lidarCloud, objectCapture, roomPlanPass

### Community 93 - "Tab 1 — `Hygiene` (`⌘1`)"
Cohesion: 0.50
Nodes (3): Informative / Read-Only Elements, Interactive Controls, Tab 1 — `Hygiene` (`⌘1`)

### Community 94 - "PencilQuickPaletteView"
Cohesion: 0.21
Nodes (5): Informative / Read-Only Elements, Interactive Controls, Screen 3 — 3D Viewport & HUD, PencilQuickPaletteView, .body

### Community 96 - "MetalUnprojectStats"
Cohesion: 0.29
Nodes (6): MetalUnprojectStats, flyingRejected, grazingRejected, outCount, rimMasked, temporalRejected

### Community 101 - "RangeCoachingZone"
Cohesion: 0.33
Nodes (6): RangeCoachingZone, far, .label, optimal, tooClose, unknown

### Community 103 - "QAQCPressureTests"
Cohesion: 0.20
Nodes (5): AEC Field Reality Capture (iOS & iPadOS), Build & Verify, Capabilities, Governance & Documentation, QAQCPressureTests

### Community 105 - "PointCloudScannerApp"
Cohesion: 0.33
Nodes (4): PointCloudScannerApp, .body, ThemedRootContainer, .body

## Knowledge Gaps
- **316 isolated node(s):** `AVFoundation`, `lidarCloud`, `roomPlanPass`, `objectCapture`, `.id` (+311 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 783 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **15 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `ScanDocumentSession` connect `ScanDocumentSession` to `ScanViewerView`, `ScanLibraryViewModel`, `SwiftUI`, `ActivityReport`, `BIMAuthoringSession`, `.body`, `.publishStatus`, `ModelTabInspectorView`, `String`, `RootNavigationView`, `AppAppearanceTheme`, `Identifiable`, `DocumentUndoController`?**
  _High betweenness centrality (0.106) - this node is a cross-community bridge._
- **Are the 7 inferred relationships involving `LiDARCaptureManager` (e.g. with `ObjectCaptureBridge` and `ThermalPowerGovernor`) actually correct?**
  _`LiDARCaptureManager` has 7 INFERRED edges - model-reasoned connections that need verification._
- **What connects `AVFoundation`, `lidarCloud`, `roomPlanPass` to the rest of the system?**
  _316 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `ScanDocumentSession` be split into smaller, more focused modules?**
  _Cohesion score 0.0889894419306184 - nodes in this community are weakly interconnected._
- **Why does `SemanticClass` connect `BIMElementInspectorSheet` to `BulkBIMElementInspectorSheet`, `ModelTabState`, `RenderSceneSnapshot`, `SwiftUI`, `BIMAuthoringSession`, `Field Reality Capture — Architecture Blueprint`, `ModelTabInspectorView`?**
  _High betweenness centrality (0.096) - this node is a cross-community bridge._
- **Are the 34 inferred relationships involving `ScanDocumentSession` (e.g. with `DocumentUndoController` and `.applyBulkBIMPatch()`) actually correct?**
  _`ScanDocumentSession` has 34 INFERRED edges - model-reasoned connections that need verification._
- **Should `BulkBIMElementInspectorSheet` be split into smaller, more focused modules?**
  _Cohesion score 0.0784313725490196 - nodes in this community are weakly interconnected._