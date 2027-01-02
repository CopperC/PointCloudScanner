# Graph Report - PointCloudScanner  (2027-01-01)

## Corpus Check
- 109 files · ~134,657 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 12 file(s) not represented in the graph (top: .bin 4, (none) 3, .wkt2 1)

## Summary
- 2058 nodes · 4462 edges · 102 communities (81 shown, 21 thin omitted)
- Extraction: 87% EXTRACTED · 13% INFERRED · 0% AMBIGUOUS · INFERRED: 560 edges (avg confidence: 0.86)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `0d3b5f2f`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- ScanDocumentSession
- BulkBIMElementInspectorSheet
- SBOM.cdx.json
- BackgroundDepthProcessor
- RoomPlanHybridBridge
- VerifyTabState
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
- SonosThemeTokens
- BIMAuthoringSession
- PosedKeyframeGallerySheet
- View
- OverlayLineVertex
- ModelTabState
- SwiftUI
- MetalUnprojectUniforms
- PointCloudScanner
- ObjectCaptureBridge
- View
- Field Reality Capture — Architecture Blueprint
- PointCloudRenderer.swift
- Shaders.metal
- UploadQueueSheetView
- Hardware & Compute Optimization Roadmap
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
- DatumAlignmentSession
- SonosOperationalHeaderView
- unprojectLiDARDepth
- Getting Started & Device Tiers
- VerifyTabInspectorView
- MeshUniforms
- project.yml
- PointCloudScanner
- String
- Identifiable
- targets
- options
- LiDARCaptureManager.swift
- CameraViewPreset
- DeliverTabInspectorView
- .renderImage
- SonosCardModifier
- .body
- Interactive Controls
- SharedARCameraState
- HygieneTabState
- DocumentUndoController
- capture_help_screenshots.sh
- .swiftlint.yml
- IFCEntityDetailView
- generate_sbom.sh
- HygieneTabInspectorView
- 10-glossary-and-standards.md
- MetalWorldSample
- CaseIterable
- ScanningOperationsTests
- DatumTabInspectorView
- CaptureSessionMode
- .saveCapturedScan
- SnapshotInput
- PencilQuickPaletteView
- BIMFilterAndCurationTests
- MetalUnprojectStats
- ViewerModalState
- RangeCoachingZone
- QAQCPressureTests
- PointCloudScannerApp

## God Nodes (most connected - your core abstractions)
1. `LiDARCaptureManager` - 80 edges
2. `ScanDocumentSession` - 79 edges
3. `BIMAuthoringSession` - 71 edges
4. `RenderSceneSnapshot` - 54 edges
5. `ScanViewerView` - 48 edges
6. `PointCloudRenderer` - 44 edges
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
- `Informative / Read-Only Elements` --references--> `ThermalPowerGovernor`  [INFERRED]
  docs/help/02-live-capture.md → Sources/Capture/ThermalPowerGovernor.swift

## Import Cycles
- None detected.

## Communities (102 total, 21 thin omitted)

### Community 0 - "ScanDocumentSession"
Cohesion: 0.11
Nodes (3): ScanDocumentSession, .body, .measureControls

### Community 1 - "BulkBIMElementInspectorSheet"
Cohesion: 0.09
Nodes (16): BulkBIMElementInspectorSheet, .aggregatedMissingCounts, .body, .commonEntityName, .commonSection, .mepItems, .mepSectionContent, .openingItems (+8 more)

### Community 2 - "SBOM.cdx.json"
Cohesion: 0.05
Nodes (38): A.1 First-Party Internal Swift Package (`RealityGeometryKernel`), A.2 Runtime Dependencies (Apple First-Party OS Frameworks), A.3 Build & Quality Toolchain (Development Only — Not Shipped in App Binary), A.4 Bundled Open-Standards Reference Data, Appendix A: Software Bill of Materials (SBOM), bomFormat, bom-ref, description (+30 more)

### Community 3 - "BackgroundDepthProcessor"
Cohesion: 0.11
Nodes (6): BackgroundDepthProcessor, FrameGateDecision, IngestFrameStats, MeshAnchorSnapshot, State, CaptureTelemetrySnapshot

### Community 4 - "RoomPlanHybridBridge"
Cohesion: 0.05
Nodes (8): ARCameraBackgroundView, Coordinator, RoomPlanCaptureContainerView, RoomPlanHybridBridge, .arSession, .captureSession, .isSupported, RoomPlanOnceFlag

### Community 6 - "ScanViewerView"
Cohesion: 0.13
Nodes (9): CameraCommand, ScanViewerView, .activeTheme, .currentOperationalStatus, .iPadKeyboardShortcuts, .primaryCanvasCallbacks, .splitDividerSummary, .viewportCanvas (+1 more)

### Community 7 - "CaptureFrameFilters"
Cohesion: 0.13
Nodes (8): CaptureFrameFilters, DepthNormalSample, PoseGateDecision, ingest, skipPoseUnchanged, skipVelocityTooFast, PoseMotionSample, RawSmoothComparison

### Community 8 - "IFCTemplateCatalogSession"
Cohesion: 0.14
Nodes (6): IFCSchemaTemplateEditorView, .body, IFCSchemaTemplateSheet, .body, IFCTemplateCatalogSession, .activeTemplate

### Community 9 - "ViewerToolTab"
Cohesion: 0.17
Nodes (11): WorkflowTabBarView, .body, .inspectorSidebar, ViewerToolTab, datum, deliver, hygiene, .id (+3 more)

### Community 10 - "Capture & Hardware"
Cohesion: 0.11
Nodes (18): 10. How do I enforce my firm's or client's Revit IFC parameters in the field?, 11. Why does QA show some elements as "Occluded" instead of "Missing"?, 12. How do I import a 2D Metric Orthophoto into Revit, AutoCAD, or Civil 3D at true 1:1 scale?, 13. Does the Help System work offline on a jobsite?, 1. Which iPhones and iPads can run live LiDAR scanning?, 2. What can I do on an iPad mini or standard iPad without LiDAR?, 3. Why did Live Capture show a "Low Light (Untextured)" warning?, 4. What is the ideal scanning distance? (+10 more)

### Community 11 - "LiDARCaptureManager"
Cohesion: 0.08
Nodes (10): LiDARCaptureManager, .activeDisplaySession, .configuration, .isNearPointBudget, .isObjectCaptureSupported, .isRoomPlanSupported, .pointBudgetRatio, .thermalBannerMessage (+2 more)

### Community 13 - "RenderSceneSnapshot"
Cohesion: 0.06
Nodes (26): MeshDisplayMode, hidden, .id, shaded, textured, wireframe, MetalViewportCallbacks, PointColorMode (+18 more)

### Community 14 - "OrbitCameraController"
Cohesion: 0.05
Nodes (29): Informative / Read-Only Elements, Interactive Controls, Tab 1 — `Hygiene` (`⌘1`), CropBoxFaceHandle, .axisDirection, .baseColorRGBA, .displayLabel, maxX (+21 more)

### Community 15 - "Sendable"
Cohesion: 0.05
Nodes (31): CryptoKit, RLEBuffer, Run, BackgroundFileUploadTransport, BackgroundUploadSessionDelegate, HTTPMultipartUploadTransport, KeyframeSnapshotStager, MockUploadTransport (+23 more)

### Community 16 - "pages.yml"
Cohesion: 0.06
Nodes (33): concurrency, cancel-in-progress, group, environment, runs-on, steps, name, url (+25 more)

### Community 17 - "base"
Cohesion: 0.08
Nodes (26): ASSETCATALOG_COMPILER_APPICON_NAME, ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME, BUNDLE_LOADER, CODE_SIGN_STYLE, CURRENT_PROJECT_VERSION, DEVELOPMENT_TEAM, ENABLE_PREVIEWS, GENERATE_INFOPLIST_FILE (+18 more)

### Community 18 - "LiveCaptureView"
Cohesion: 0.18
Nodes (3): CapturedScanPayload, LiveCaptureView, .isARLockedOverlay

### Community 19 - "Foundation"
Cohesion: 0.22
Nodes (4): CoreGraphics, Foundation, Observation, simd

### Community 20 - "ScanRowView"
Cohesion: 0.24
Nodes (3): ScanRowView, .body, .statusDotColor

### Community 21 - "BIMElementInspectorSheet"
Cohesion: 0.11
Nodes (13): BIMElementInspectorSheet, .body, .disciplineSection, .identitySection, .isGroup, .isWall, .mepSection, .normalOrientationSection (+5 more)

### Community 24 - "ActivityReport"
Cohesion: 0.23
Nodes (9): ActivityReport, ActivityReportMetric, ActivityReportOutcome, attention, completed, noChange, ActivityReportSheet, .body (+1 more)

### Community 25 - "CoordinateSystemSheet"
Cohesion: 0.12
Nodes (10): Informative / Read-Only Elements, Interactive Controls, Tab 2 — `Datum` (`⌘2`), CoordinateSystemSheet, .body, .controlPointsSection, .crsDefinitionSection, .lmvMatrixSection (+2 more)

### Community 26 - "SonosThemeTokens"
Cohesion: 0.09
Nodes (19): .title, SonosThemeTokens, SonosActionTileCard, .body, SonosFloatingActiveBar, .body, SonosKeyValueRow, .body (+11 more)

### Community 27 - "BIMAuthoringSession"
Cohesion: 0.09
Nodes (5): BIMAuthoringSession, .bimReadinessSummary, .selectedGroup, .selectedGroupID, .body

### Community 28 - "PosedKeyframeGallerySheet"
Cohesion: 0.10
Nodes (15): 5. `PosedKeyframeGallerySheet` (Upright Field Photos), AEC Field Reality Capture — Screen-by-Screen Operational UI Outline, Companion Architecture & Governance Documentation, Navigation Map (Workflow-Ordered), Screen 1: Jobsite Captures (`RootNavigationView`), Screen 2: Live Capture (`LiveCaptureView`), Screen 3: 3D Scan Viewer (`ScanViewerView` + 5 Modular Tab Views), Screen 4: Supporting Sheets (+7 more)

### Community 29 - "View"
Cohesion: 0.22
Nodes (5): CaptureFinalizationHandoffView, .body, .isProcessing, .navigationTitle, View

### Community 30 - "OverlayLineVertex"
Cohesion: 0.24
Nodes (3): OverlayGeometryBuffers, OverlayLineVertex, SceneOverlayGeometryBuilder

### Community 31 - "ModelTabState"
Cohesion: 0.14
Nodes (5): AutoClassifyPanelView, .body, .body, ModelTabState, .activeAutoClassifyPreviewIndices

### Community 32 - "SwiftUI"
Cohesion: 0.18
Nodes (7): MetalKit, RealityGeometryCore, RealityGeometryIFC, RealityGeometryMedia, RoomPlan, SwiftUI, UIKit

### Community 33 - "MetalUnprojectUniforms"
Cohesion: 0.06
Nodes (30): MetalUnprojectUniforms, cx, cy, depthSize, enableFlyingPixelFilter, enableGrazingGate, enableHuberNormals, enableRawSmoothGate (+22 more)

### Community 34 - "PointCloudScanner"
Cohesion: 0.19
Nodes (4): PointCloudScanner, IFCStandardCatalogTests, Phase2And3Tests, XCTest

### Community 35 - "ObjectCaptureBridge"
Cohesion: 0.08
Nodes (20): RealityKit, _RealityKit_SwiftUI, ObjectCaptureBridge, .isSupported, ObjectCaptureContainerView, .body, ObjectCapturePhase, capturing (+12 more)

### Community 36 - "View"
Cohesion: 0.12
Nodes (10): .selectEditSection, .viewportHUD, .previewControls, SelectedBIMElementCardView, .body, UnifiedBIMObjectListView, .body, ViewerAxisSlider (+2 more)

### Community 37 - "Field Reality Capture — Architecture Blueprint"
Cohesion: 0.10
Nodes (17): 1. Two-Unit Workspace Layout, 2. End-to-End Data Flow, 3. Viewer Tab Responsibilities & Landing Logic, 4. `.pcscan` On-Disk Bundle Contract, 5. Governance & Concurrency Boundaries, Field Reality Capture — Architecture Blueprint, LineVertex, color (+9 more)

### Community 38 - "PointCloudRenderer.swift"
Cohesion: 0.29
Nodes (4): Metal, MeshUniforms, MetalMeshVertex, PointUniforms

### Community 39 - "Shaders.metal"
Cohesion: 0.23
Nodes (10): CameraQuadOut cameraBackgroundVertexShader(), deviationColor(), heatmapColor(), lineFragmentShader(), LineOut, color, lineVertexShader(), meshVertexShader() (+2 more)

### Community 40 - "UploadQueueSheetView"
Cohesion: 0.16
Nodes (8): Informative / Read-Only Elements, Interactive Controls, Screen 1 — Scan Library, Informative / Read-Only Elements, Interactive Controls, Tab 5 — `Deliver` (`⌘5`), UploadQueueSheetView, .body

### Community 41 - "Hardware & Compute Optimization Roadmap"
Cohesion: 0.29
Nodes (4): Hardware & Compute Optimization Roadmap, Related Tagged Future Items, Sprint 1 — P0 Immediate Stability, Precision & Field-Session Endurance, Sprint 3 — P1/P2 Equipment Object Capture (`STEP`/MCAD Bridge), GPU UV Baker & ANE Pinning

### Community 42 - ".publishStatus"
Cohesion: 0.10
Nodes (3): HygieneConditioningSession, .body, .meshConditioningCard

### Community 43 - "MetalCapturePipeline.swift"
Cohesion: 0.09
Nodes (12): CoreVideo, FrameProcessInput, FrameRejectCounters, GPUCompletionBox, MetalCapturePipeline, MetalUnprojectStatsRaw, MetalUnprojectUniforms, MetalWorldSample (+4 more)

### Community 44 - "MeshOut"
Cohesion: 0.22
Nodes (9): CameraQuadOut, texCoord, MeshOut, color, normal, uv, pointFragmentShader(), PointOut (+1 more)

### Community 45 - "PointUniforms"
Cohesion: 0.17
Nodes (12): PointUniforms, colorMode, cropEnabled, cropMax, cropMin, hasDeviationBuffer, hasFlagsBuffer, maxElevation (+4 more)

### Community 46 - "ModelTabInspectorView"
Cohesion: 0.11
Nodes (9): IFCConstraintReviewCardView, ModelTabInspectorView, .createNewSection, .mepRunControls, .mepSummarySections, .structuralTopologySummarySections, PlanarSelectionFitHelper, PlanarSelectionInspectorView (+1 more)

### Community 47 - "String"
Cohesion: 0.13
Nodes (16): CapturePipelineStage, demo, envelopeOnly, envelopePlusMEP, imported, lidarCloud, .shortBadge, OperationalHealth (+8 more)

### Community 48 - "RootNavigationView"
Cohesion: 0.18
Nodes (8): RootNavigationView, .activeTheme, .body, .compactStackLayout, .emptyDetailView, .errorAlertBinding, .navigationShell, .regularSplitLayout

### Community 49 - "AppAppearanceTheme"
Cohesion: 0.12
Nodes (15): .tokens, AppAppearanceTheme, .accentColor, .accentForegroundColor, daylightHighContrast, .displayName, hpsDark, .id (+7 more)

### Community 50 - "SonosBottomSheetContainer"
Cohesion: 0.18
Nodes (11): Informative / Read-Only Elements, Interactive Controls, Screen 3 — 3D Viewport & HUD, SonosBottomSheetContainer, .baseHeight, .body, .effectiveHeight, SonosSheetDetent (+3 more)

### Community 52 - "Tab 4 — `Verify` (`⌘4`)"
Cohesion: 0.22
Nodes (8): Informative / Read-Only Elements, Interactive Controls, Interactive Controls, Interactive Controls, Sub-Mode 1: `Preview`, Sub-Mode 2: `Measure`, Sub-Mode 3: `QA / LOA` (Exact Point-to-Triangle Accuracy & Coverage), Tab 4 — `Verify` (`⌘4`)

### Community 53 - "PointCloudScannerTests"
Cohesion: 0.22
Nodes (9): target, sources, dependencies, platform, settings, sources, type, path (+1 more)

### Community 54 - "ThermalMitigationPolicy"
Cohesion: 0.25
Nodes (3): ThermalMitigationPolicy, ThermalPowerGovernor, ObserverBag

### Community 55 - "StandardIFCPropertyComposerView"
Cohesion: 0.10
Nodes (17): 1. `BIMElementInspectorSheet` (Single Element Authoring), 2. `BulkBIMElementInspectorSheet` (Revit-Style `<Varies>` Multi-Edit), 3. `CoordinateSystemSheet` (OGC WKT2 & Helmert Registration), 4. `IFCSchemaTemplateSheet` (Contracted IFC Schema Normalizer), 6. `UploadQueueSheetView` (Background Transfer Manager), Screen 4 — Supporting Modal Sheets, .customParametersSection, .openingSection (+9 more)

### Community 57 - "SonosOperationalHeaderView"
Cohesion: 0.28
Nodes (5): OperationalStatusStripView, .body, SonosOperationalHeaderView, .readinessText, .statusDotColor

### Community 58 - "unprojectLiDARDepth"
Cohesion: 0.16
Nodes (8): Sprint 2 — P1 Metal Zero-Copy Compute & Metric Photogrammetry Keyframes, Informative / Read-Only Elements, Interactive Controls, Screen 2 — Live Capture, cameraBackgroundFragmentShader(), convertYCbCrToRGBA(), meshFragmentShader(), unprojectLiDARDepth()

### Community 59 - "Getting Started & Device Tiers"
Cohesion: 0.29
Nodes (6): 1. End-to-End Field Workflow, 2. Supported Apple Device Classes, 3. 3D Viewport Gestures & iPad Keyboard Shortcuts, Getting Started & Device Tiers, iPad Hardware Keyboard Shortcuts, Touch & Trackpad Gestures

### Community 60 - "VerifyTabInspectorView"
Cohesion: 0.20
Nodes (3): VerifyTabInspectorView, .body, .qaLOAControls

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
Cohesion: 0.27
Nodes (7): CaptureFinalizationState, CaptureFinalizationStep, CaptureStepStatus, active, completed, pending, warning

### Community 65 - "Identifiable"
Cohesion: 0.33
Nodes (7): FieldHelpSheetView, .body, .filteredElements, .filteredPages, OfflineHelpElement, OfflineHelpIndex, OfflineHelpPage

### Community 66 - "targets"
Cohesion: 0.33
Nodes (6): targets, build, test, schemes, PointCloudScanner, targets

### Community 67 - "options"
Cohesion: 0.33
Nodes (6): iOS, options, bundleIdPrefix, createIntermediateGroups, deploymentTarget, xcodeVersion

### Community 68 - "LiDARCaptureManager.swift"
Cohesion: 0.22
Nodes (7): ARKit, AVFoundation, CoreImage, ImageIO, os, SceneKit, UniformTypeIdentifiers

### Community 69 - "CameraViewPreset"
Cohesion: 0.09
Nodes (21): CameraViewPreset, back, bottom, .cubeFaces, .displayName, front, homeIso, .id (+13 more)

### Community 71 - "DeliverTabInspectorView"
Cohesion: 0.22
Nodes (3): DeliverTabInspectorView, .body, .selectedWallGroupForOrtho

### Community 72 - ".renderImage"
Cohesion: 0.18
Nodes (3): ScanThumbnailBootstrap, ScanThumbnailRenderer, PhaseCMEPAndFieldCaptureTests

### Community 74 - ".body"
Cohesion: 0.14
Nodes (3): .body, .bottomControls, .captureSettingsSheet

### Community 75 - "Interactive Controls"
Cohesion: 0.22
Nodes (8): Informative / Read-Only Elements, Interactive Controls, Interactive Controls, Interactive Controls, Sub-Mode 1: `Select / Edit` (Curation, Phase E Snaps & Bulk Authoring), Sub-Mode 2: `Create New` (Manual Precision Authoring), Sub-Mode 3: `Auto-Classify` (6-Stage Deterministic Solver), Tab 3 — `Model` (`⌘3`)

### Community 78 - "DocumentUndoController"
Cohesion: 0.12
Nodes (11): DocumentUndoController, BIMSnapshot, Entry, Payload, bim, .holdsPointBuffer, pointsAndBIM, PointAndBIMSnapshot (+3 more)

### Community 80 - "capture_help_screenshots.sh"
Cohesion: 0.67
Nodes (3): capture_device(), PATH, capture_help_screenshots.sh script

### Community 81 - ".swiftlint.yml"
Cohesion: 0.50
Nodes (3): disabled_rules, excluded, included

### Community 82 - "IFCEntityDetailView"
Cohesion: 0.19
Nodes (7): IFCEntityDetailView, .body, .predefinedTypes, .psets, IFCStandardCatalogBrowserSheet, .body, .results

### Community 84 - "HygieneTabInspectorView"
Cohesion: 0.25
Nodes (3): HygieneTabInspectorView, .captureQualityCard, .toolContent

### Community 87 - "MetalWorldSample"
Cohesion: 0.20
Nodes (10): MetalWorldSample, colorAndConfidence, cosIncidence, depth, hasNormal, normal, pad0, pad1 (+2 more)

### Community 88 - "CaseIterable"
Cohesion: 0.08
Nodes (26): InspectViewMode, .id, ifcPreview, mesh, overlay, pointCloudOnly, RelateInteractionMode, autoClassify (+18 more)

### Community 91 - "CaptureSessionMode"
Cohesion: 0.15
Nodes (13): CaptureFinalizationPhase, failed, idle, .isPresented, processing, readyForHandoff, CaptureFinalizationSummary, .hasWorldMap (+5 more)

### Community 94 - "PencilQuickPaletteView"
Cohesion: 0.24
Nodes (4): FieldPalette, .apsReadinessSection, PencilQuickPaletteView, .body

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
- **315 isolated node(s):** `pending`, `active`, `completed`, `warning`, `.hasWorldMap` (+310 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 781 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **21 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `RenderSceneSnapshot` connect `RenderSceneSnapshot` to `ScanViewerView`, `OrbitCameraController`, `Sendable`, `Foundation`, `BIMElementInspectorSheet`, `Coordinator`, `PointCloudRenderer`, `OverlayLineVertex`, `PointCloudRenderer.swift`, `.body`, `SnapshotInput`?**
  _High betweenness centrality (0.099) - this node is a cross-community bridge._
- **Are the 7 inferred relationships involving `LiDARCaptureManager` (e.g. with `ObjectCaptureBridge` and `ThermalPowerGovernor`) actually correct?**
  _`LiDARCaptureManager` has 7 INFERRED edges - model-reasoned connections that need verification._
- **What connects `pending`, `active`, `completed` to the rest of the system?**
  _315 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `ScanDocumentSession` be split into smaller, more focused modules?**
  _Cohesion score 0.10967741935483871 - nodes in this community are weakly interconnected._
- **Why does `View` connect `View` to `ScanViewerView`, `ViewerToolTab`, `LiveCaptureView`, `ScanRowView`, `BIMElementInspectorSheet`, `SonosThemeTokens`, `ModelTabState`, `View`, `ModelTabInspectorView`, `RootNavigationView`, `SonosBottomSheetContainer`, `SonosOperationalHeaderView`, `VerifyTabInspectorView`, `CameraViewPreset`, `DeliverTabInspectorView`, `SonosCardModifier`, `.body`, `HygieneTabInspectorView`, `DatumTabInspectorView`, `PencilQuickPaletteView`, `PointCloudScannerApp`?**
  _High betweenness centrality (0.097) - this node is a cross-community bridge._
- **Are the 34 inferred relationships involving `ScanDocumentSession` (e.g. with `DocumentUndoController` and `.applyBulkBIMPatch()`) actually correct?**
  _`ScanDocumentSession` has 34 INFERRED edges - model-reasoned connections that need verification._
- **Should `BulkBIMElementInspectorSheet` be split into smaller, more focused modules?**
  _Cohesion score 0.09494949494949495 - nodes in this community are weakly interconnected._