# Graph Report - PointCloudScanner  (2026-12-31)

## Corpus Check
- 88 files · ~102,447 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 12 file(s) not represented in the graph (top: .bin 4, (none) 3, .wkt2 1)

## Summary
- 1363 nodes · 2675 edges · 75 communities (63 shown, 12 thin omitted)
- Extraction: 89% EXTRACTED · 11% INFERRED · 0% AMBIGUOUS · INFERRED: 288 edges (avg confidence: 0.86)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `974ff87f`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- ScanLibraryViewModel
- BulkBIMElementInspectorSheet
- SBOM.cdx.json
- State
- RoomPlanHybridBridge
- VerifyTabState
- .resolveBIMProfile
- CaptureFrameFilters
- ModelTabState
- .body
- Float
- LiDARCaptureManager
- .body
- RenderSceneSnapshot
- OrbitCameraController
- BackgroundDepthProcessor
- pages.yml
- base
- LiveCaptureView
- simd
- Sendable
- View
- ViewerToolTab
- PointCloudRenderer
- ActivityReport
- CoordinateSystemSheet
- PointCloudScannerApp
- BIMAuthoringSession
- PosedKeyframeGallerySheet
- HygieneTabInspectorView
- OverlayLineVertex
- ModelTabInspectorView
- RealityGeometryCore
- DatumTabInspectorView
- PointCloudScanner
- UploadQueueSheetView
- View
- Field Reality Capture — Architecture Blueprint
- SwiftUI
- Shaders.metal
- Screen 4 — Supporting Modal Sheets
- RangeCoachingZone
- HygieneConditioningSession
- IFCSchemaTemplateSheet
- MeshOut
- PointUniforms
- PlanarSelectionInspectorView
- LiDARCaptureManager.swift
- Coordinator
- Interactive Controls
- Tab 4 — `Verify` (`⌘4`)
- PointCloudScannerTests
- PosedKeyframeGallerySheet
- DeliverTabInspectorView
- DatumAlignmentSession
- Getting Started & Device Tiers
- VerifyTabInspectorView
- MeshUniforms
- project.yml
- PointCloudScanner
- MeshVertexIn
- targets
- options
- ScanRowView
- Screen 3 — 3D Viewport & HUD
- Tab 1 — `Hygiene` (`⌘1`)
- capture_help_screenshots.sh
- .swiftlint.yml
- IFCEntityDetailView
- generate_sbom.sh
- 10-glossary-and-standards.md
- PointColorMode
- QAQCPressureTests

## God Nodes (most connected - your core abstractions)
1. `ScanLibraryViewModel` - 107 edges
2. `LiDARCaptureManager` - 61 edges
3. `BIMAuthoringSession` - 50 edges
4. `RenderSceneSnapshot` - 47 edges
5. `BulkBIMElementInspectorSheet` - 44 edges
6. `ModelTabState` - 38 edges
7. `PointCloudRenderer` - 36 edges
8. `BIMElementInspectorSheet` - 32 edges
9. `base` - 28 edges
10. `.body` - 27 edges

## Surprising Connections (you probably didn't know these)
- `4. `IFCSchemaTemplateSheet` (Contracted IFC Schema Normalizer)` --references--> `IFCSchemaTemplateSheet`  [INFERRED]
  docs/help/09-supporting-sheets.md → Sources/UI/BIM/IFCSchemaTemplateSheet.swift
- `Screen 1: Jobsite Captures (`RootNavigationView`)` --references--> `RootNavigationView`  [INFERRED]
  docs/UI_OPERATIONAL_OUTLINE.md → Sources/UI/Library/RootNavigationView.swift
- `1. `BIMElementInspectorSheet` (Single Element Authoring)` --references--> `BIMElementInspectorSheet`  [INFERRED]
  docs/help/09-supporting-sheets.md → Sources/UI/Viewer/BIMElementInspectorSheet.swift
- `2. `BulkBIMElementInspectorSheet` (Revit-Style `<Varies>` Multi-Edit)` --references--> `BulkBIMElementInspectorSheet`  [INFERRED]
  docs/help/09-supporting-sheets.md → Sources/UI/Viewer/BulkBIMElementInspectorSheet.swift
- `Tab 3: `Model` (`⌘3` — `ScanViewerView+ModelTab.swift`)` --references--> `BulkBIMElementInspectorSheet`  [INFERRED]
  docs/UI_OPERATIONAL_OUTLINE.md → Sources/UI/Viewer/BulkBIMElementInspectorSheet.swift

## Import Cycles
- None detected.

## Communities (75 total, 12 thin omitted)

### Community 1 - "BulkBIMElementInspectorSheet"
Cohesion: 0.10
Nodes (15): BulkBIMElementInspectorSheet, .aggregatedMissingCounts, .body, .commonSection, .mepItems, .mepSectionContent, .openingItems, .openingSectionContent (+7 more)

### Community 2 - "SBOM.cdx.json"
Cohesion: 0.04
Nodes (42): A.1 First-Party Internal Swift Package (`RealityGeometryKernel`), A.2 Runtime Dependencies (Apple First-Party OS Frameworks), A.3 Build & Quality Toolchain (Development Only — Not Shipped in App Binary), A.4 Bundled Open-Standards Reference Data, Appendix A: Software Bill of Materials (SBOM), bomFormat, bom-ref, description (+34 more)

### Community 3 - "State"
Cohesion: 0.19
Nodes (3): MeshAnchorSnapshot, State, CaptureTelemetrySnapshot

### Community 4 - "RoomPlanHybridBridge"
Cohesion: 0.09
Nodes (6): Informative / Read-Only Elements, Interactive Controls, Screen 2 — Live Capture, RoomPlanHybridBridge, .arSession, .isSupported

### Community 5 - "VerifyTabState"
Cohesion: 0.13
Nodes (4): DeliverTabState, HygieneTabState, .cropBox, VerifyTabState

### Community 6 - ".resolveBIMProfile"
Cohesion: 0.22
Nodes (3): .viewportHUD, .body, ViewerBIMElementHelper

### Community 7 - "CaptureFrameFilters"
Cohesion: 0.17
Nodes (3): CaptureFrameFilters, PoseMotionSample, ScanningOperationsTests

### Community 8 - "ModelTabState"
Cohesion: 0.15
Nodes (5): AutoClassifyPanelView, .body, .body, ModelTabState, .activeAutoClassifyPreviewIndices

### Community 9 - ".body"
Cohesion: 0.17
Nodes (5): ScanViewerView, .body, .inspectorSidebar, .iPadKeyboardShortcuts, .viewportCanvas

### Community 10 - "Float"
Cohesion: 0.23
Nodes (6): DepthNormalSample, PoseGateDecision, ingest, skipPoseUnchanged, skipVelocityTooFast, RawSmoothComparison

### Community 11 - "LiDARCaptureManager"
Cohesion: 0.08
Nodes (7): LiDARCaptureManager, .activeDisplaySession, .isNearPointBudget, .isRoomPlanSupported, .pointBudgetRatio, .bottomControls, .captureSettingsSheet

### Community 13 - "RenderSceneSnapshot"
Cohesion: 0.11
Nodes (3): MetalViewportCallbacks, RenderSceneSnapshot, .selectedGroupID

### Community 14 - "OrbitCameraController"
Cohesion: 0.11
Nodes (5): ScanThumbnailRenderer, OrbitCameraController, .eyePosition, .viewMatrix, PhaseCMEPAndFieldCaptureTests

### Community 15 - "BackgroundDepthProcessor"
Cohesion: 0.18
Nodes (3): BackgroundDepthProcessor, IngestFrameStats, .configuration

### Community 16 - "pages.yml"
Cohesion: 0.06
Nodes (32): concurrency, cancel-in-progress, group, environment, runs-on, steps, name, url (+24 more)

### Community 17 - "base"
Cohesion: 0.08
Nodes (26): ASSETCATALOG_COMPILER_APPICON_NAME, ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME, BUNDLE_LOADER, CODE_SIGN_STYLE, CURRENT_PROJECT_VERSION, DEVELOPMENT_TEAM, ENABLE_PREVIEWS, GENERATE_INFOPLIST_FILE (+18 more)

### Community 18 - "LiveCaptureView"
Cohesion: 0.06
Nodes (25): 10. How do I enforce my firm's or client's Revit IFC parameters in the field?, 11. Why does QA show some elements as "Occluded" instead of "Missing"?, 12. How do I import a 2D Metric Orthophoto into Revit, AutoCAD, or Civil 3D at true 1:1 scale?, 13. Does the Help System work offline on a jobsite?, 1. Which iPhones and iPads can run live LiDAR scanning?, 2. What can I do on an iPad mini or standard iPad without LiDAR?, 3. Why did Live Capture show a "Low Light (Untextured)" warning?, 4. What is the ideal scanning distance? (+17 more)

### Community 19 - "simd"
Cohesion: 0.31
Nodes (4): CoreGraphics, Foundation, Observation, simd

### Community 20 - "Sendable"
Cohesion: 0.06
Nodes (28): CryptoKit, BackgroundFileUploadTransport, BackgroundUploadSessionDelegate, HTTPMultipartUploadTransport, MockUploadTransport, MultipartFileBuilder, UploadDestinationConfig, UploadDestinationMode (+20 more)

### Community 21 - "View"
Cohesion: 0.10
Nodes (16): BIMElementInspectorSheet, .apsReadinessSection, .body, .customParametersSection, .disciplineSection, .identitySection, .isGroup, .isWall (+8 more)

### Community 22 - "ViewerToolTab"
Cohesion: 0.18
Nodes (10): ViewerRenderSnapshotBuilder, SnapshotInput, ViewerToolTab, datum, deliver, hygiene, .id, model (+2 more)

### Community 23 - "PointCloudRenderer"
Cohesion: 0.06
Nodes (7): Metal, MetalPointCloudView, Coordinator, MeshUniforms, MetalMeshVertex, PointCloudRenderer, PointUniforms

### Community 24 - "ActivityReport"
Cohesion: 0.19
Nodes (10): ActivityReport, ActivityReportMetric, ActivityReportOutcome, attention, completed, noChange, ActivityReportSheet, .body (+2 more)

### Community 25 - "CoordinateSystemSheet"
Cohesion: 0.16
Nodes (7): CoordinateSystemSheet, .body, .controlPointsSection, .crsDefinitionSection, .lmvMatrixSection, .mapConversionSection, .validation

### Community 27 - "BIMAuthoringSession"
Cohesion: 0.07
Nodes (4): BIMAuthoringSession, .bimReadinessSummary, .selectedGroup, .selectedGroupID

### Community 28 - "PosedKeyframeGallerySheet"
Cohesion: 0.17
Nodes (12): AEC Field Reality Capture — Screen-by-Screen Operational UI Outline, Companion Architecture & Governance Documentation, Navigation Map (Workflow-Ordered), Screen 1: Jobsite Captures (`RootNavigationView`), Screen 2: Live Capture (`LiveCaptureView`), Screen 3: 3D Scan Viewer (`ScanViewerView` + 5 Modular Tab Views), Screen 4: Supporting Sheets, Tab 1: `Hygiene` (`⌘1` — `ScanViewerView+HygieneTab.swift`) (+4 more)

### Community 29 - "HygieneTabInspectorView"
Cohesion: 0.18
Nodes (6): HygieneTabInspectorView, .body, .captureQualityCard, .meshConditioningCard, ViewerAxisSlider, .body

### Community 30 - "OverlayLineVertex"
Cohesion: 0.25
Nodes (3): OverlayGeometryBuffers, OverlayLineVertex, SceneOverlayGeometryBuilder

### Community 31 - "ModelTabInspectorView"
Cohesion: 0.28
Nodes (5): ModelTabInspectorView, .createNewSection, .mepRunControls, .mepSummarySections, .structuralTopologySummarySections

### Community 32 - "RealityGeometryCore"
Cohesion: 0.25
Nodes (4): RealityGeometryCore, RealityGeometryIFC, RealityGeometryMedia, ScanThumbnailBootstrap

### Community 33 - "DatumTabInspectorView"
Cohesion: 0.33
Nodes (3): DatumTabInspectorView, .body, .toolContent

### Community 35 - "UploadQueueSheetView"
Cohesion: 0.15
Nodes (9): Informative / Read-Only Elements, Interactive Controls, Screen 1 — Scan Library, Informative / Read-Only Elements, Interactive Controls, Tab 5 — `Deliver` (`⌘5`), 6. `UploadQueueSheetView` (Background Transfer Manager), UploadQueueSheetView (+1 more)

### Community 36 - "View"
Cohesion: 0.26
Nodes (4): .selectEditSection, SelectedBIMElementCardView, UnifiedBIMObjectListView, .body

### Community 37 - "Field Reality Capture — Architecture Blueprint"
Cohesion: 0.14
Nodes (12): 1. Two-Unit Workspace Layout, 2. End-to-End Data Flow, 3. Viewer Tab Responsibilities & Landing Logic, 4. `.pcscan` On-Disk Bundle Contract, 5. Governance & Concurrency Boundaries, Field Reality Capture — Architecture Blueprint, LineVertex, color (+4 more)

### Community 38 - "SwiftUI"
Cohesion: 0.21
Nodes (4): MetalKit, SwiftUI, UIKit, UniformTypeIdentifiers

### Community 39 - "Shaders.metal"
Cohesion: 0.24
Nodes (9): deviationColor(), heatmapColor(), lineFragmentShader(), LineOut, color, lineVertexShader(), meshVertexShader(), pointVertexShader() (+1 more)

### Community 40 - "Screen 4 — Supporting Modal Sheets"
Cohesion: 0.33
Nodes (5): 1. `BIMElementInspectorSheet` (Single Element Authoring), 2. `BulkBIMElementInspectorSheet` (Revit-Style `<Varies>` Multi-Edit), 3. `CoordinateSystemSheet` (OGC WKT2 & Helmert Registration), 4. `IFCSchemaTemplateSheet` (Contracted IFC Schema Normalizer), Screen 4 — Supporting Modal Sheets

### Community 41 - "RangeCoachingZone"
Cohesion: 0.33
Nodes (6): RangeCoachingZone, far, .label, optimal, tooClose, unknown

### Community 43 - "IFCSchemaTemplateSheet"
Cohesion: 0.33
Nodes (4): IFCSchemaTemplateEditorView, .body, IFCSchemaTemplateSheet, .body

### Community 44 - "MeshOut"
Cohesion: 0.18
Nodes (8): meshFragmentShader(), MeshOut, color, normal, uv, pointFragmentShader(), PointOut, color

### Community 45 - "PointUniforms"
Cohesion: 0.17
Nodes (12): PointUniforms, colorMode, cropEnabled, cropMax, cropMin, hasDeviationBuffer, hasFlagsBuffer, maxElevation (+4 more)

### Community 46 - "PlanarSelectionInspectorView"
Cohesion: 0.14
Nodes (6): IFCConstraintReviewCardView, .body, PlanarSelectionFitHelper, PlanarSelectionInspectorView, .body, planeLayerChip()

### Community 47 - "LiDARCaptureManager.swift"
Cohesion: 0.25
Nodes (6): ARKit, AVFoundation, CoreImage, os, RoomPlan, SceneKit

### Community 49 - "Interactive Controls"
Cohesion: 0.50
Nodes (3): Informative / Read-Only Elements, Interactive Controls, Tab 2 — `Datum` (`⌘2`)

### Community 52 - "Tab 4 — `Verify` (`⌘4`)"
Cohesion: 0.22
Nodes (8): Informative / Read-Only Elements, Interactive Controls, Interactive Controls, Interactive Controls, Sub-Mode 1: `Preview`, Sub-Mode 2: `Measure`, Sub-Mode 3: `QA / LOA` (Exact Point-to-Triangle Accuracy & Coverage), Tab 4 — `Verify` (`⌘4`)

### Community 53 - "PointCloudScannerTests"
Cohesion: 0.22
Nodes (9): target, sources, dependencies, platform, settings, sources, type, path (+1 more)

### Community 54 - "PosedKeyframeGallerySheet"
Cohesion: 0.25
Nodes (3): 5. `PosedKeyframeGallerySheet` (Upright Field Photos), PosedKeyframeGallerySheet, .body

### Community 55 - "DeliverTabInspectorView"
Cohesion: 0.20
Nodes (3): DeliverTabInspectorView, .body, .selectedWallGroupForOrtho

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

### Community 65 - "MeshVertexIn"
Cohesion: 0.33
Nodes (5): MeshVertexIn, color, normal, position, uv

### Community 66 - "targets"
Cohesion: 0.33
Nodes (6): targets, build, test, schemes, PointCloudScanner, targets

### Community 67 - "options"
Cohesion: 0.33
Nodes (6): iOS, options, bundleIdPrefix, createIntermediateGroups, deploymentTarget, xcodeVersion

### Community 78 - "Screen 3 — 3D Viewport & HUD"
Cohesion: 0.50
Nodes (3): Informative / Read-Only Elements, Interactive Controls, Screen 3 — 3D Viewport & HUD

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

### Community 88 - "PointColorMode"
Cohesion: 0.05
Nodes (46): CaptureSessionMode, .id, lidarCloud, roomPlanPass, MeshDisplayMode, hidden, .id, shaded (+38 more)

### Community 103 - "QAQCPressureTests"
Cohesion: 0.13
Nodes (4): BIMFilterAndCurationTests, IFCStandardCatalogTests, Phase2And3Tests, QAQCPressureTests

## Knowledge Gaps
- **153 isolated node(s):** `.body`, `.body`, `.selectedGroupID`, `.selectedGroup`, `.bimReadinessSummary` (+148 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 521 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **12 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `ScanLibraryViewModel` connect `ScanLibraryViewModel` to `.resolveBIMProfile`, `ModelTabState`, `.body`, `.body`, `simd`, `Sendable`, `ViewerToolTab`, `PointCloudScannerApp`, `BIMAuthoringSession`, `HygieneTabInspectorView`, `ModelTabInspectorView`, `DatumTabInspectorView`, `View`, `HygieneConditioningSession`, `IFCSchemaTemplateSheet`, `PlanarSelectionInspectorView`, `.addMeasurement`, `DeliverTabInspectorView`, `DatumAlignmentSession`, `VerifyTabInspectorView`?**
  _High betweenness centrality (0.182) - this node is a cross-community bridge._
- **Are the 55 inferred relationships involving `ScanLibraryViewModel` (e.g. with `PointCloudScannerApp` and `.body`) actually correct?**
  _`ScanLibraryViewModel` has 55 INFERRED edges - model-reasoned connections that need verification._
- **What connects `.body`, `.body`, `.selectedGroupID` to the rest of the system?**
  _153 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `BulkBIMElementInspectorSheet` be split into smaller, more focused modules?**
  _Cohesion score 0.09745293466223699 - nodes in this community are weakly interconnected._
- **Why does `SemanticClass` connect `View` to `BulkBIMElementInspectorSheet`, `.resolveBIMProfile`, `ModelTabState`, `RenderSceneSnapshot`, `BIMAuthoringSession`, `RealityGeometryCore`, `Field Reality Capture — Architecture Blueprint`?**
  _High betweenness centrality (0.128) - this node is a cross-community bridge._
- **Are the 2 inferred relationships involving `LiDARCaptureManager` (e.g. with `LiveCaptureView` and `.topHUD()`) actually correct?**
  _`LiDARCaptureManager` has 2 INFERRED edges - model-reasoned connections that need verification._
- **Should `SBOM.cdx.json` be split into smaller, more focused modules?**
  _Cohesion score 0.04343971631205674 - nodes in this community are weakly interconnected._