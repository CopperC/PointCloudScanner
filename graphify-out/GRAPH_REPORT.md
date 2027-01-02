# Graph Report - PointCloudScanner  (2027-01-01)

## Corpus Check
- 105 files · ~128,187 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 12 file(s) not represented in the graph (top: .bin 4, (none) 3, .wkt2 1)

## Summary
- 1905 nodes · 4068 edges · 110 communities (85 shown, 25 thin omitted)
- Extraction: 88% EXTRACTED · 12% INFERRED · 0% AMBIGUOUS · INFERRED: 506 edges (avg confidence: 0.86)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `b78bfd20`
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
- IFCTemplateCatalogSession
- ViewerToolTab
- Capture & Hardware
- LiDARCaptureManager
- ScanLibraryViewModel
- RenderSceneSnapshot
- OrbitCameraController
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
- .publishError
- BIMAuthoringSession
- PosedKeyframeGallerySheet
- .classifySelection
- OverlayLineVertex
- IFCSchemaTemplateSheet
- SwiftUI
- MetalUnprojectUniforms
- PointCloudScanner
- ObjectCaptureBridge
- View
- Field Reality Capture — Architecture Blueprint
- PointCloudRenderer.swift
- Shaders.metal
- UploadQueueSheetView
- .stopCapture
- .publishStatus
- MetalCapturePipeline.swift
- MeshOut
- PointUniforms
- ModelTabInspectorView
- String
- .hitTestHandle
- AppAppearanceTheme
- CaptureTelemetrySnapshot
- .encodeHEIC
- Tab 4 — `Verify` (`⌘4`)
- PointCloudScannerTests
- PosedKeyframeGallerySheet
- StandardIFCPropertyComposerView
- DatumAlignmentSession
- OperationalStatusStripView
- unprojectLiDARDepth
- Getting Started & Device Tiers
- VerifyTabInspectorView
- MeshUniforms
- project.yml
- PointCloudScanner
- MetalCapturePipeline
- Identifiable
- targets
- options
- CameraOrientationState
- ViewCubeOverlayView
- CropBoxFaceHandle
- DeliverTabInspectorView
- .renderImage
- CameraViewPreset
- .body
- ObjectCapturePhase
- SharedARCameraState
- .analyzeIFCConstraints
- DocumentUndoController
- Tab 1 — `Hygiene` (`⌘1`)
- capture_help_screenshots.sh
- .swiftlint.yml
- IFCEntityDetailView
- generate_sbom.sh
- component
- 10-glossary-and-standards.md
- MetalWorldSample
- CaseIterable
- StandardizedFieldPickerRow
- .hitTestFace
- CaptureSessionMode
- SBOM.cdx.json
- PencilQuickPaletteView
- XCTestCase
- MetalUnprojectStats
- Field Reality Capture — Architecture Blueprint
- BIMInspectorConfiguration
- Field Reality Capture — Product Charter
- RangeCoachingZone
- OperationalHealth
- QAQCPressureTests
- InspectViewMode
- PointCloudScannerApp
- Appendix A: Software Bill of Materials (SBOM)
- Interactive Controls

## God Nodes (most connected - your core abstractions)
1. `ScanDocumentSession` - 78 edges
2. `LiDARCaptureManager` - 76 edges
3. `BIMAuthoringSession` - 71 edges
4. `RenderSceneSnapshot` - 52 edges
5. `PointCloudRenderer` - 44 edges
6. `BulkBIMElementInspectorSheet` - 44 edges
7. `ScanViewerView` - 39 edges
8. `ModelTabState` - 38 edges
9. `OrbitCameraController` - 35 edges
10. `MetalUnprojectUniforms` - 34 edges

## Surprising Connections (you probably didn't know these)
- `Informative / Read-Only Elements` --references--> `ThermalPowerGovernor`  [INFERRED]
  docs/help/02-live-capture.md → Sources/Capture/ThermalPowerGovernor.swift
- `Interactive Controls` --references--> `CropBoxGripMath`  [INFERRED]
  docs/help/04-tab-hygiene.md → Sources/Rendering/CropBoxGripMath.swift
- `4. What is the ideal scanning distance?` --references--> `LiveCaptureView`  [INFERRED]
  docs/help/11-faq.md → Sources/UI/Capture/LiveCaptureView.swift
- `B.6 1-Tap Submap Loop-Closure ICP Stitch & Live Coaching HUD` --references--> `LiveCaptureView`  [INFERRED]
  docs/SCAN_CAPTURE_AND_HYGIENE_SPEC.md → Sources/UI/Capture/LiveCaptureView.swift
- `Screen 2: Live Capture (`LiveCaptureView`)` --references--> `LiveCaptureView`  [INFERRED]
  docs/UI_OPERATIONAL_OUTLINE.md → Sources/UI/Capture/LiveCaptureView.swift

## Import Cycles
- None detected.

## Communities (110 total, 25 thin omitted)

### Community 1 - "BulkBIMElementInspectorSheet"
Cohesion: 0.09
Nodes (17): BulkBIMElementInspectorSheet, .aggregatedMissingCounts, .allPreviewItemsReadyForSignOff, .body, .commonEntityName, .commonSection, .mepItems, .mepSectionContent (+9 more)

### Community 2 - "3. Phase B Locked Physics Upgrades (Next Milestone)"
Cohesion: 0.18
Nodes (10): 1. Survey-Fidelity Invariant, 2. Live Capture Pipeline (Implemented in Phase 0 / Unified Capture), 3. Phase B Locked Physics Upgrades (Next Milestone), B.1 Profile-Tiered Physics Gates (ON by default, individually overridable), B.2 `cos²θ / d²` Incidence Weighting, B.3 Raw vs. Smoothed Depth Disagreement Gate, B.4 Depth-Map Sensor Rim Vignette Mask, B.5 Huber / Normal-Consistent Surfel Voxel Accumulator (+2 more)

### Community 3 - "BackgroundDepthProcessor"
Cohesion: 0.17
Nodes (4): BackgroundDepthProcessor, MeshAnchorSnapshot, State, .configuration

### Community 4 - "RoomPlanHybridBridge"
Cohesion: 0.05
Nodes (7): ARCameraBackgroundView, Coordinator, RoomPlanCaptureContainerView, RoomPlanHybridBridge, .arSession, .captureSession, .isSupported

### Community 5 - "ModelTabState"
Cohesion: 0.09
Nodes (6): ViewerRenderSnapshotBuilder, SnapshotInput, DeliverTabState, HygieneTabState, .cropBox, VerifyTabState

### Community 6 - "ScanViewerView"
Cohesion: 0.13
Nodes (9): CameraCommand, ScanViewerView, .activeTheme, .iPadKeyboardShortcuts, .toolContent, .viewportCanvas, .viewportHUD, ViewerModalState (+1 more)

### Community 7 - "CaptureFrameFilters"
Cohesion: 0.07
Nodes (13): CaptureFrameFilters, DepthNormalSample, PoseGateDecision, ingest, skipPoseUnchanged, skipVelocityTooFast, PoseMotionSample, RawSmoothComparison (+5 more)

### Community 8 - "IFCTemplateCatalogSession"
Cohesion: 0.14
Nodes (4): .body, IFCTemplateCatalogSession, .activeTemplate, BIMFilterAndCurationTests

### Community 9 - "ViewerToolTab"
Cohesion: 0.25
Nodes (8): ViewerToolTab, datum, deliver, hygiene, .id, model, .systemImage, verify

### Community 10 - "Capture & Hardware"
Cohesion: 0.11
Nodes (18): 10. How do I enforce my firm's or client's Revit IFC parameters in the field?, 11. Why does QA show some elements as "Occluded" instead of "Missing"?, 12. How do I import a 2D Metric Orthophoto into Revit, AutoCAD, or Civil 3D at true 1:1 scale?, 13. Does the Help System work offline on a jobsite?, 1. Which iPhones and iPads can run live LiDAR scanning?, 2. What can I do on an iPad mini or standard iPad without LiDAR?, 3. Why did Live Capture show a "Low Light (Untextured)" warning?, 4. What is the ideal scanning distance? (+10 more)

### Community 11 - "LiDARCaptureManager"
Cohesion: 0.10
Nodes (7): LiDARCaptureManager, .activeDisplaySession, .isNearPointBudget, .isObjectCaptureSupported, .isRoomPlanSupported, .pointBudgetRatio, .thermalBannerMessage

### Community 12 - "ScanLibraryViewModel"
Cohesion: 0.21
Nodes (4): RootNavigationView, .body, ScanLibraryViewModel, .selectedScan

### Community 13 - "RenderSceneSnapshot"
Cohesion: 0.06
Nodes (27): MeshDisplayMode, hidden, .id, shaded, textured, wireframe, MetalViewportCallbacks, PointColorMode (+19 more)

### Community 14 - "OrbitCameraController"
Cohesion: 0.19
Nodes (4): OrbitCameraController, .eyePosition, .safeUpVector, .viewMatrix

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
Cohesion: 0.25
Nodes (4): CapturedScanPayload, LiveCaptureView, .isARLockedOverlay, .saveFieldCaptureSheet

### Community 19 - "Foundation"
Cohesion: 0.16
Nodes (10): ARKit, AVFoundation, CoreGraphics, CoreImage, Foundation, ImageIO, Observation, RoomPlan (+2 more)

### Community 21 - "BIMElementInspectorSheet"
Cohesion: 0.17
Nodes (7): BIMElementInspectorSheet, .body, .disciplineSection, .isGroup, .isWall, .normalOrientationSection, .valueContext

### Community 24 - "ActivityReport"
Cohesion: 0.11
Nodes (13): ActivityReport, ActivityReportMetric, ActivityReportOutcome, attention, completed, noChange, ActivityReportSheet, .body (+5 more)

### Community 25 - "CoordinateSystemSheet"
Cohesion: 0.15
Nodes (7): CoordinateSystemSheet, .body, .controlPointsSection, .crsDefinitionSection, .lmvMatrixSection, .mapConversionSection, .validation

### Community 27 - "BIMAuthoringSession"
Cohesion: 0.11
Nodes (4): BIMAuthoringSession, .bimReadinessSummary, .selectedGroup, .selectedGroupID

### Community 28 - "PosedKeyframeGallerySheet"
Cohesion: 0.17
Nodes (12): AEC Field Reality Capture — Screen-by-Screen Operational UI Outline, Companion Architecture & Governance Documentation, Navigation Map (Workflow-Ordered), Screen 1: Jobsite Captures (`RootNavigationView`), Screen 2: Live Capture (`LiveCaptureView`), Screen 3: 3D Scan Viewer (`ScanViewerView` + 5 Modular Tab Views), Screen 4: Supporting Sheets, Tab 1: `Hygiene` (`⌘1` — `ScanViewerView+HygieneTab.swift`) (+4 more)

### Community 29 - ".classifySelection"
Cohesion: 0.16
Nodes (3): SemanticClass, .swiftUIColor, .body

### Community 30 - "OverlayLineVertex"
Cohesion: 0.26
Nodes (3): OverlayGeometryBuffers, OverlayLineVertex, SceneOverlayGeometryBuilder

### Community 31 - "IFCSchemaTemplateSheet"
Cohesion: 0.40
Nodes (3): IFCSchemaTemplateEditorView, .body, IFCSchemaTemplateSheet

### Community 32 - "SwiftUI"
Cohesion: 0.13
Nodes (9): os, RealityGeometryCore, RealityGeometryIFC, RealityGeometryMedia, SceneKit, ScanThumbnailBootstrap, FieldPalette, .apsReadinessSection (+1 more)

### Community 33 - "MetalUnprojectUniforms"
Cohesion: 0.06
Nodes (30): MetalUnprojectUniforms, cx, cy, depthSize, enableFlyingPixelFilter, enableGrazingGate, enableHuberNormals, enableRawSmoothGate (+22 more)

### Community 35 - "ObjectCaptureBridge"
Cohesion: 0.11
Nodes (12): RealityKit, _RealityKit_SwiftUI, ObjectCaptureBridge, .isSupported, ObjectCaptureContainerView, .body, ObjectCaptureSessionConfigSummary, ObjectCaptureTargetMode (+4 more)

### Community 36 - "View"
Cohesion: 0.13
Nodes (8): .selectEditSection, SelectedBIMElementCardView, .body, UnifiedBIMObjectListView, .body, ViewerAxisSlider, .body, ViewerBIMElementHelper

### Community 37 - "Field Reality Capture — Architecture Blueprint"
Cohesion: 0.16
Nodes (11): LineVertex, color, position, MeshVertexIn, color, normal, position, uv (+3 more)

### Community 38 - "PointCloudRenderer.swift"
Cohesion: 0.18
Nodes (5): Metal, MetalKit, MeshUniforms, MetalMeshVertex, PointUniforms

### Community 39 - "Shaders.metal"
Cohesion: 0.23
Nodes (10): CameraQuadOut cameraBackgroundVertexShader(), deviationColor(), heatmapColor(), lineFragmentShader(), LineOut, color, lineVertexShader(), meshVertexShader() (+2 more)

### Community 40 - "UploadQueueSheetView"
Cohesion: 0.15
Nodes (9): Informative / Read-Only Elements, Interactive Controls, Screen 1 — Scan Library, Informative / Read-Only Elements, Interactive Controls, Tab 5 — `Deliver` (`⌘5`), 6. `UploadQueueSheetView` (Background Transfer Manager), UploadQueueSheetView (+1 more)

### Community 41 - ".stopCapture"
Cohesion: 0.15
Nodes (6): Hardware & Compute Optimization Roadmap, Related Tagged Future Items, Sprint 1 — P0 Immediate Stability, Precision & Field-Session Endurance, Sprint 3 — P1/P2 Equipment Object Capture (`STEP`/MCAD Bridge), GPU UV Baker & ANE Pinning, .alertBanners, .liveToolButtons

### Community 42 - ".publishStatus"
Cohesion: 0.10
Nodes (3): HygieneConditioningSession, .body, .meshConditioningCard

### Community 43 - "MetalCapturePipeline.swift"
Cohesion: 0.15
Nodes (10): CoreVideo, FrameProcessInput, FrameRejectCounters, MetalUnprojectStatsRaw, MetalUnprojectUniforms, MetalWorldSample, .normal, .position (+2 more)

### Community 44 - "MeshOut"
Cohesion: 0.22
Nodes (9): CameraQuadOut, texCoord, MeshOut, color, normal, uv, pointFragmentShader(), PointOut (+1 more)

### Community 45 - "PointUniforms"
Cohesion: 0.17
Nodes (12): PointUniforms, colorMode, cropEnabled, cropMax, cropMin, hasDeviationBuffer, hasFlagsBuffer, maxElevation (+4 more)

### Community 46 - "ModelTabInspectorView"
Cohesion: 0.08
Nodes (13): AutoClassifyPanelView, .body, IFCConstraintReviewCardView, ModelTabInspectorView, .body, .createNewSection, .mepSummarySections, .structuralTopologySummarySections (+5 more)

### Community 47 - "String"
Cohesion: 0.16
Nodes (12): .body, CapturePipelineStage, demo, envelopeOnly, envelopePlusMEP, imported, lidarCloud, .shortBadge (+4 more)

### Community 49 - "AppAppearanceTheme"
Cohesion: 0.12
Nodes (12): AppAppearanceTheme, .accentColor, .accentForegroundColor, daylightHighContrast, .displayName, hpsDark, .id, .nextTheme (+4 more)

### Community 52 - "Tab 4 — `Verify` (`⌘4`)"
Cohesion: 0.22
Nodes (8): Informative / Read-Only Elements, Interactive Controls, Interactive Controls, Interactive Controls, Sub-Mode 1: `Preview`, Sub-Mode 2: `Measure`, Sub-Mode 3: `QA / LOA` (Exact Point-to-Triangle Accuracy & Coverage), Tab 4 — `Verify` (`⌘4`)

### Community 53 - "PointCloudScannerTests"
Cohesion: 0.22
Nodes (9): target, sources, dependencies, platform, settings, sources, type, path (+1 more)

### Community 54 - "PosedKeyframeGallerySheet"
Cohesion: 0.25
Nodes (3): 5. `PosedKeyframeGallerySheet` (Upright Field Photos), PosedKeyframeGallerySheet, .body

### Community 55 - "StandardIFCPropertyComposerView"
Cohesion: 0.12
Nodes (11): 1. `BIMElementInspectorSheet` (Single Element Authoring), 2. `BulkBIMElementInspectorSheet` (Revit-Style `<Varies>` Multi-Edit), 3. `CoordinateSystemSheet` (OGC WKT2 & Helmert Registration), 4. `IFCSchemaTemplateSheet` (Contracted IFC Schema Normalizer), Screen 4 — Supporting Modal Sheets, .customParametersSection, StandardIFCPropertyComposerView, .activePropRecord (+3 more)

### Community 57 - "OperationalStatusStripView"
Cohesion: 0.15
Nodes (9): Informative / Read-Only Elements, Interactive Controls, Screen 3 — 3D Viewport & HUD, OperationalStatusStripView, .body, .stageColor, WorkflowTabBarView, .body (+1 more)

### Community 58 - "unprojectLiDARDepth"
Cohesion: 0.16
Nodes (8): Sprint 2 — P1 Metal Zero-Copy Compute & Metric Photogrammetry Keyframes, Informative / Read-Only Elements, Interactive Controls, Screen 2 — Live Capture, cameraBackgroundFragmentShader(), convertYCbCrToRGBA(), meshFragmentShader(), unprojectLiDARDepth()

### Community 59 - "Getting Started & Device Tiers"
Cohesion: 0.29
Nodes (6): 1. End-to-End Field Workflow, 2. Supported Apple Device Classes, 3. 3D Viewport Gestures & iPad Keyboard Shortcuts, Getting Started & Device Tiers, iPad Hardware Keyboard Shortcuts, Touch & Trackpad Gestures

### Community 60 - "VerifyTabInspectorView"
Cohesion: 0.17
Nodes (5): VerifyTabInspectorView, .body, .measureControls, .previewControls, .qaLOAControls

### Community 61 - "MeshUniforms"
Cohesion: 0.29
Nodes (6): MeshUniforms, isWireframe, maxElevation, minElevation, useTexture, viewProjectionMatrix

### Community 62 - "project.yml"
Cohesion: 0.29
Nodes (6): name, packages, RealityGeometryKernel, path, settings, targets

### Community 63 - "PointCloudScanner"
Cohesion: 0.29
Nodes (7): package, product, dependencies, platform, settings, type, PointCloudScanner

### Community 65 - "Identifiable"
Cohesion: 0.31
Nodes (7): FieldHelpSheetView, .body, .filteredElements, .filteredPages, OfflineHelpElement, OfflineHelpIndex, OfflineHelpPage

### Community 66 - "targets"
Cohesion: 0.33
Nodes (6): targets, build, test, schemes, PointCloudScanner, targets

### Community 67 - "options"
Cohesion: 0.33
Nodes (6): iOS, options, bundleIdPrefix, createIntermediateGroups, deploymentTarget, xcodeVersion

### Community 68 - "CameraOrientationState"
Cohesion: 0.18
Nodes (8): Kind, fitHome, focusBounds, orbitDelta, preset, setOrthographic, CameraOrientationState, .orientationState

### Community 69 - "ViewCubeOverlayView"
Cohesion: 0.24
Nodes (4): ViewCubeOverlayView, .body, .compactPhoneCluster, .regularPadCluster

### Community 70 - "CropBoxFaceHandle"
Cohesion: 0.15
Nodes (11): CropBoxFaceHandle, .axisDirection, .baseColorRGBA, .displayLabel, maxX, maxY, maxZ, minX (+3 more)

### Community 71 - "DeliverTabInspectorView"
Cohesion: 0.22
Nodes (3): DeliverTabInspectorView, .body, .selectedWallGroupForOrtho

### Community 73 - "CameraViewPreset"
Cohesion: 0.15
Nodes (13): CameraViewPreset, back, bottom, .cubeFaces, .displayName, front, homeIso, .id (+5 more)

### Community 75 - "ObjectCapturePhase"
Cohesion: 0.17
Nodes (8): ObjectCapturePhase, capturing, completed, detecting, failed, finishing, idle, ready

### Community 78 - "DocumentUndoController"
Cohesion: 0.10
Nodes (13): DocumentUndoController, BIMSnapshot, Entry, Payload, bim, .holdsPointBuffer, pointsAndBIM, PointAndBIMSnapshot (+5 more)

### Community 79 - "Tab 1 — `Hygiene` (`⌘1`)"
Cohesion: 0.50
Nodes (3): Informative / Read-Only Elements, Interactive Controls, Tab 1 — `Hygiene` (`⌘1`)

### Community 80 - "capture_help_screenshots.sh"
Cohesion: 0.67
Nodes (3): capture_device(), PATH, capture_help_screenshots.sh script

### Community 81 - ".swiftlint.yml"
Cohesion: 0.50
Nodes (3): disabled_rules, excluded, included

### Community 82 - "IFCEntityDetailView"
Cohesion: 0.11
Nodes (15): Informative / Read-Only Elements, Interactive Controls, Interactive Controls, Interactive Controls, Sub-Mode 1: `Select / Edit` (Curation, Phase E Snaps & Bulk Authoring), Sub-Mode 2: `Create New` (Manual Precision Authoring), Sub-Mode 3: `Auto-Classify` (6-Stage Deterministic Solver), Tab 3 — `Model` (`⌘3`) (+7 more)

### Community 85 - "component"
Cohesion: 0.20
Nodes (10): bom-ref, description, name, properties, type, version, metadata, component (+2 more)

### Community 87 - "MetalWorldSample"
Cohesion: 0.20
Nodes (10): MetalWorldSample, colorAndConfidence, cosIncidence, depth, hasNormal, normal, pad0, pad1 (+2 more)

### Community 88 - "CaseIterable"
Cohesion: 0.12
Nodes (15): RelateInteractionMode, autoClassify, createNew, .id, selectEdit, RelatePrimitiveMode, cylinder, duct (+7 more)

### Community 89 - "StandardizedFieldPickerRow"
Cohesion: 0.24
Nodes (7): .identitySection, .mepSection, .openingSection, .psetWallCommonSection, .body, StandardizedFieldPickerRow, .body

### Community 90 - ".hitTestFace"
Cohesion: 0.36
Nodes (3): ViewCubeGeometry, CubeFaceDef, ProjectedFace

### Community 91 - "CaptureSessionMode"
Cohesion: 0.22
Nodes (7): CaptureSessionMode, .id, lidarCloud, objectCapture, roomPlanPass, .bottomControls, .captureSettingsSheet

### Community 93 - "SBOM.cdx.json"
Cohesion: 0.25
Nodes (7): bomFormat, components, dependencies, $schema, serialNumber, specVersion, version

### Community 95 - "XCTestCase"
Cohesion: 0.25
Nodes (3): FieldCADErgonomicsTests, IFCStandardCatalogTests, Phase2And3Tests

### Community 96 - "MetalUnprojectStats"
Cohesion: 0.29
Nodes (6): MetalUnprojectStats, flyingRejected, grazingRejected, outCount, rimMasked, temporalRejected

### Community 97 - "Field Reality Capture — Architecture Blueprint"
Cohesion: 0.29
Nodes (6): 1. Two-Unit Workspace Layout, 2. End-to-End Data Flow, 3. Viewer Tab Responsibilities & Landing Logic, 4. `.pcscan` On-Disk Bundle Contract, 5. Governance & Concurrency Boundaries, Field Reality Capture — Architecture Blueprint

### Community 100 - "Field Reality Capture — Product Charter"
Cohesion: 0.33
Nodes (6): 1. Mission & Product Identity, 2. Target AEC Field Personas, 3. Workflow-First Design Principle, 4. Non-Negotiable Standards & Governance Commitments, 5. Hardware Tier Strategy (`iOS / iPadOS 18.0+`), Field Reality Capture — Product Charter

### Community 101 - "RangeCoachingZone"
Cohesion: 0.33
Nodes (6): RangeCoachingZone, far, .label, optimal, tooClose, unknown

### Community 102 - "OperationalHealth"
Cohesion: 0.33
Nodes (6): OperationalHealth, attention, busy, inProgress, pending, ready

### Community 103 - "QAQCPressureTests"
Cohesion: 0.20
Nodes (5): AEC Field Reality Capture (iOS & iPadOS), Build & Verify, Capabilities, Governance & Documentation, QAQCPressureTests

### Community 104 - "InspectViewMode"
Cohesion: 0.33
Nodes (6): InspectViewMode, .id, ifcPreview, mesh, overlay, pointCloudOnly

### Community 106 - "Appendix A: Software Bill of Materials (SBOM)"
Cohesion: 0.40
Nodes (5): A.1 First-Party Internal Swift Package (`RealityGeometryKernel`), A.2 Runtime Dependencies (Apple First-Party OS Frameworks), A.3 Build & Quality Toolchain (Development Only — Not Shipped in App Binary), A.4 Bundled Open-Standards Reference Data, Appendix A: Software Bill of Materials (SBOM)

### Community 108 - "Interactive Controls"
Cohesion: 0.50
Nodes (3): Informative / Read-Only Elements, Interactive Controls, Tab 2 — `Datum` (`⌘2`)

## Knowledge Gaps
- **282 isolated node(s):** `SceneKit`, `ingest`, `skipVelocityTooFast`, `skipPoseUnchanged`, `unknown` (+277 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 736 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **25 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `LiDARCaptureManager` connect `LiDARCaptureManager` to `BackgroundDepthProcessor`, `RoomPlanHybridBridge`, `CaptureFrameFilters`, `LiveCaptureView`, `Foundation`, `ObjectCaptureBridge`, `.stopCapture`, `String`, `CaptureTelemetrySnapshot`, `MetalCapturePipeline`, `.body`, `SharedARCameraState`, `.updateViewport`, `CaptureSessionMode`, `RangeCoachingZone`?**
  _High betweenness centrality (0.121) - this node is a cross-community bridge._
- **Are the 34 inferred relationships involving `ScanDocumentSession` (e.g. with `DocumentUndoController` and `.applyBulkBIMPatch()`) actually correct?**
  _`ScanDocumentSession` has 34 INFERRED edges - model-reasoned connections that need verification._
- **What connects `SceneKit`, `ingest`, `skipVelocityTooFast` to the rest of the system?**
  _282 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `ScanDocumentSession` be split into smaller, more focused modules?**
  _Cohesion score 0.13105413105413105 - nodes in this community are weakly interconnected._
- **Why does `LiveCaptureView` connect `LiveCaptureView` to `ScanDocumentSession`, `3. Phase B Locked Physics Upgrades (Next Milestone)`, `Capture & Hardware`, `LiDARCaptureManager`, `ScanLibraryViewModel`, `RenderSceneSnapshot`, `PosedKeyframeGallerySheet`, `View`, `UploadQueueSheetView`, `.stopCapture`, `unprojectLiDARDepth`, `.body`, `.updateViewport`, `CaptureSessionMode`?**
  _High betweenness centrality (0.090) - this node is a cross-community bridge._
- **Are the 6 inferred relationships involving `LiDARCaptureManager` (e.g. with `ObjectCaptureBridge` and `ThermalPowerGovernor`) actually correct?**
  _`LiDARCaptureManager` has 6 INFERRED edges - model-reasoned connections that need verification._
- **Should `BulkBIMElementInspectorSheet` be split into smaller, more focused modules?**
  _Cohesion score 0.09178743961352658 - nodes in this community are weakly interconnected._