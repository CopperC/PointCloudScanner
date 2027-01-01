# Graph Report - PointCloudScanner  (2026-12-31)

## Corpus Check
- 91 files · ~105,742 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 12 file(s) not represented in the graph (top: .bin 4, (none) 3, .wkt2 1)

## Summary
- 1448 nodes · 2975 edges · 75 communities (59 shown, 16 thin omitted)
- Extraction: 87% EXTRACTED · 13% INFERRED · 0% AMBIGUOUS · INFERRED: 378 edges (avg confidence: 0.86)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `911ae982`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- ScanDocumentSession
- BulkBIMElementInspectorSheet
- SBOM.cdx.json
- BackgroundDepthProcessor
- RoomPlanHybridBridge
- ModelTabState
- .resolveBIMProfile
- CaptureFrameFilters
- IFCTemplateCatalogSession
- .body
- Capture & Hardware
- LiDARCaptureManager
- ScanLibraryViewModel
- RenderSceneSnapshot
- OrbitCameraController
- Sendable
- pages.yml
- base
- LiveCaptureView
- simd
- RootNavigationView
- View
- .commitPointSubset
- PointCloudRenderer
- ActivityReport
- CoordinateSystemSheet
- BIMAuthoringSession
- PosedKeyframeGallerySheet
- .classifySelection
- OverlayLineVertex
- IFCSchemaTemplateSheet
- RealityGeometryCore
- DatumTabInspectorView
- PointCloudScanner
- Interactive Controls
- View
- Field Reality Capture — Architecture Blueprint
- SwiftUI
- Shaders.metal
- UploadQueueSheetView
- .toggleTorch
- HygieneConditioningSession
- MeshVertexIn
- MeshOut
- PointUniforms
- ModelTabInspectorView
- LiDARCaptureManager.swift
- Coordinator
- .configureAndStart
- String
- Tab 4 — `Verify` (`⌘4`)
- PointCloudScannerTests
- PosedKeyframeGallerySheet
- DatumAlignmentSession
- Getting Started & Device Tiers
- VerifyTabInspectorView
- MeshUniforms
- project.yml
- PointCloudScanner
- targets
- options
- BIMFilterAndCurationTests.swift
- .analyzeIFCConstraints
- DocumentUndoController
- Tab 1 — `Hygiene` (`⌘1`)
- capture_help_screenshots.sh
- .swiftlint.yml
- IFCEntityDetailView
- generate_sbom.sh
- 10-glossary-and-standards.md
- String
- QAQCPressureTests

## God Nodes (most connected - your core abstractions)
1. `ScanDocumentSession` - 74 edges
2. `BIMAuthoringSession` - 69 edges
3. `LiDARCaptureManager` - 61 edges
4. `RenderSceneSnapshot` - 47 edges
5. `BulkBIMElementInspectorSheet` - 44 edges
6. `ModelTabState` - 38 edges
7. `PointCloudRenderer` - 36 edges
8. `BIMElementInspectorSheet` - 32 edges
9. `HygieneConditioningSession` - 28 edges
10. `base` - 28 edges

## Surprising Connections (you probably didn't know these)
- `2. `BulkBIMElementInspectorSheet` (Revit-Style `<Varies>` Multi-Edit)` --references--> `BulkBIMElementInspectorSheet`  [INFERRED]
  docs/help/09-supporting-sheets.md → Sources/UI/Viewer/BulkBIMElementInspectorSheet.swift
- `Tab 3: `Model` (`⌘3` — `ScanViewerView+ModelTab.swift`)` --references--> `BulkBIMElementInspectorSheet`  [INFERRED]
  docs/UI_OPERATIONAL_OUTLINE.md → Sources/UI/Viewer/BulkBIMElementInspectorSheet.swift
- `3. `CoordinateSystemSheet` (OGC WKT2 & Helmert Registration)` --references--> `CoordinateSystemSheet`  [INFERRED]
  docs/help/09-supporting-sheets.md → Sources/UI/Viewer/CoordinateSystemSheet.swift
- `4. `IFCSchemaTemplateSheet` (Contracted IFC Schema Normalizer)` --references--> `IFCSchemaTemplateSheet`  [INFERRED]
  docs/help/09-supporting-sheets.md → Sources/UI/BIM/IFCSchemaTemplateSheet.swift
- `4. What is the ideal scanning distance?` --references--> `LiveCaptureView`  [INFERRED]
  docs/help/11-faq.md → Sources/UI/Capture/LiveCaptureView.swift

## Import Cycles
- None detected.

## Communities (75 total, 16 thin omitted)

### Community 1 - "BulkBIMElementInspectorSheet"
Cohesion: 0.10
Nodes (15): BulkBIMElementInspectorSheet, .aggregatedMissingCounts, .body, .commonSection, .mepItems, .mepSectionContent, .openingItems, .openingSectionContent (+7 more)

### Community 2 - "SBOM.cdx.json"
Cohesion: 0.05
Nodes (38): A.1 First-Party Internal Swift Package (`RealityGeometryKernel`), A.2 Runtime Dependencies (Apple First-Party OS Frameworks), A.3 Build & Quality Toolchain (Development Only — Not Shipped in App Binary), A.4 Bundled Open-Standards Reference Data, Appendix A: Software Bill of Materials (SBOM), bomFormat, bom-ref, description (+30 more)

### Community 3 - "BackgroundDepthProcessor"
Cohesion: 0.16
Nodes (4): BackgroundDepthProcessor, IngestFrameStats, MeshAnchorSnapshot, State

### Community 4 - "RoomPlanHybridBridge"
Cohesion: 0.09
Nodes (6): Informative / Read-Only Elements, Interactive Controls, Screen 2 — Live Capture, RoomPlanHybridBridge, .arSession, .isSupported

### Community 5 - "ModelTabState"
Cohesion: 0.07
Nodes (10): ViewerRenderSnapshotBuilder, SnapshotInput, .viewportCanvas, DeliverTabState, HygieneTabState, .cropBox, ModelTabState, .activeAutoClassifyPreviewIndices (+2 more)

### Community 7 - "CaptureFrameFilters"
Cohesion: 0.10
Nodes (15): CaptureFrameFilters, DepthNormalSample, PoseGateDecision, ingest, skipPoseUnchanged, skipVelocityTooFast, PoseMotionSample, RangeCoachingZone (+7 more)

### Community 8 - "IFCTemplateCatalogSession"
Cohesion: 0.20
Nodes (3): .body, IFCTemplateCatalogSession, .activeTemplate

### Community 9 - ".body"
Cohesion: 0.13
Nodes (11): ScanViewerView, .body, .inspectorSidebar, ViewerToolTab, datum, deliver, hygiene, .id (+3 more)

### Community 10 - "Capture & Hardware"
Cohesion: 0.11
Nodes (18): 10. How do I enforce my firm's or client's Revit IFC parameters in the field?, 11. Why does QA show some elements as "Occluded" instead of "Missing"?, 12. How do I import a 2D Metric Orthophoto into Revit, AutoCAD, or Civil 3D at true 1:1 scale?, 13. Does the Help System work offline on a jobsite?, 1. Which iPhones and iPads can run live LiDAR scanning?, 2. What can I do on an iPad mini or standard iPad without LiDAR?, 3. Why did Live Capture show a "Low Light (Untextured)" warning?, 4. What is the ideal scanning distance? (+10 more)

### Community 11 - "LiDARCaptureManager"
Cohesion: 0.09
Nodes (7): LiDARCaptureManager, .activeDisplaySession, .isNearPointBudget, .isRoomPlanSupported, .pointBudgetRatio, .bottomControls, .captureSettingsSheet

### Community 12 - "ScanLibraryViewModel"
Cohesion: 0.16
Nodes (3): .body, ScanLibraryViewModel, .selectedScan

### Community 13 - "RenderSceneSnapshot"
Cohesion: 0.07
Nodes (17): MeshDisplayMode, hidden, .id, shaded, textured, wireframe, MetalViewportCallbacks, PointColorMode (+9 more)

### Community 14 - "OrbitCameraController"
Cohesion: 0.11
Nodes (5): ScanThumbnailRenderer, OrbitCameraController, .eyePosition, .viewMatrix, PhaseCMEPAndFieldCaptureTests

### Community 15 - "Sendable"
Cohesion: 0.06
Nodes (29): CryptoKit, BackgroundFileUploadTransport, BackgroundUploadSessionDelegate, HTTPMultipartUploadTransport, KeyframeSnapshotStager, MockUploadTransport, MultipartFileBuilder, UploadDestinationConfig (+21 more)

### Community 16 - "pages.yml"
Cohesion: 0.06
Nodes (32): concurrency, cancel-in-progress, group, environment, runs-on, steps, name, url (+24 more)

### Community 17 - "base"
Cohesion: 0.08
Nodes (26): ASSETCATALOG_COMPILER_APPICON_NAME, ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME, BUNDLE_LOADER, CODE_SIGN_STYLE, CURRENT_PROJECT_VERSION, DEVELOPMENT_TEAM, ENABLE_PREVIEWS, GENERATE_INFOPLIST_FILE (+18 more)

### Community 18 - "LiveCaptureView"
Cohesion: 0.18
Nodes (5): CapturedScanPayload, LiveCaptureView, .body, .isARLockedOverlay, .saveFieldCaptureSheet

### Community 19 - "simd"
Cohesion: 0.31
Nodes (4): CoreGraphics, Foundation, Observation, simd

### Community 20 - "RootNavigationView"
Cohesion: 0.12
Nodes (7): Screen 1: Jobsite Captures (`RootNavigationView`), PointCloudScannerApp, .body, RootNavigationView, ScanRowView, .body, UniformTypeIdentifiers

### Community 21 - "View"
Cohesion: 0.10
Nodes (16): BIMElementInspectorSheet, .apsReadinessSection, .body, .customParametersSection, .disciplineSection, .identitySection, .isGroup, .isWall (+8 more)

### Community 23 - "PointCloudRenderer"
Cohesion: 0.06
Nodes (7): Metal, MetalPointCloudView, Coordinator, MeshUniforms, MetalMeshVertex, PointCloudRenderer, PointUniforms

### Community 24 - "ActivityReport"
Cohesion: 0.11
Nodes (12): ActivityReport, ActivityReportMetric, ActivityReportOutcome, attention, completed, noChange, ActivityReportSheet, .body (+4 more)

### Community 25 - "CoordinateSystemSheet"
Cohesion: 0.12
Nodes (10): Informative / Read-Only Elements, Interactive Controls, Tab 2 — `Datum` (`⌘2`), CoordinateSystemSheet, .body, .controlPointsSection, .crsDefinitionSection, .lmvMatrixSection (+2 more)

### Community 27 - "BIMAuthoringSession"
Cohesion: 0.12
Nodes (4): BIMAuthoringSession, .bimReadinessSummary, .selectedGroup, .selectedGroupID

### Community 28 - "PosedKeyframeGallerySheet"
Cohesion: 0.18
Nodes (11): AEC Field Reality Capture — Screen-by-Screen Operational UI Outline, Companion Architecture & Governance Documentation, Navigation Map (Workflow-Ordered), Screen 2: Live Capture (`LiveCaptureView`), Screen 3: 3D Scan Viewer (`ScanViewerView` + 5 Modular Tab Views), Screen 4: Supporting Sheets, Tab 1: `Hygiene` (`⌘1` — `ScanViewerView+HygieneTab.swift`), Tab 2: `Datum` (`⌘2` — `ScanViewerView+DatumTab.swift`) (+3 more)

### Community 30 - "OverlayLineVertex"
Cohesion: 0.25
Nodes (3): OverlayGeometryBuffers, OverlayLineVertex, SceneOverlayGeometryBuilder

### Community 31 - "IFCSchemaTemplateSheet"
Cohesion: 0.44
Nodes (3): IFCSchemaTemplateEditorView, .body, IFCSchemaTemplateSheet

### Community 32 - "RealityGeometryCore"
Cohesion: 0.25
Nodes (4): RealityGeometryCore, RealityGeometryIFC, RealityGeometryMedia, ScanThumbnailBootstrap

### Community 33 - "DatumTabInspectorView"
Cohesion: 0.33
Nodes (3): DatumTabInspectorView, .body, .toolContent

### Community 34 - "PointCloudScanner"
Cohesion: 0.21
Nodes (4): PointCloudScanner, IFCStandardCatalogTests, Phase2And3Tests, XCTest

### Community 35 - "Interactive Controls"
Cohesion: 0.50
Nodes (3): Informative / Read-Only Elements, Interactive Controls, Screen 1 — Scan Library

### Community 36 - "View"
Cohesion: 0.16
Nodes (7): .previewControls, SelectedBIMElementCardView, .body, UnifiedBIMObjectListView, .body, ViewerAxisSlider, .body

### Community 37 - "Field Reality Capture — Architecture Blueprint"
Cohesion: 0.14
Nodes (12): 1. Two-Unit Workspace Layout, 2. End-to-End Data Flow, 3. Viewer Tab Responsibilities & Landing Logic, 4. `.pcscan` On-Disk Bundle Contract, 5. Governance & Concurrency Boundaries, Field Reality Capture — Architecture Blueprint, LineVertex, color (+4 more)

### Community 38 - "SwiftUI"
Cohesion: 0.27
Nodes (3): MetalKit, SwiftUI, UIKit

### Community 39 - "Shaders.metal"
Cohesion: 0.24
Nodes (9): deviationColor(), heatmapColor(), lineFragmentShader(), LineOut, color, lineVertexShader(), meshVertexShader(), pointVertexShader() (+1 more)

### Community 40 - "UploadQueueSheetView"
Cohesion: 0.14
Nodes (11): Informative / Read-Only Elements, Interactive Controls, Tab 5 — `Deliver` (`⌘5`), 1. `BIMElementInspectorSheet` (Single Element Authoring), 2. `BulkBIMElementInspectorSheet` (Revit-Style `<Varies>` Multi-Edit), 3. `CoordinateSystemSheet` (OGC WKT2 & Helmert Registration), 4. `IFCSchemaTemplateSheet` (Contracted IFC Schema Normalizer), 6. `UploadQueueSheetView` (Background Transfer Manager) (+3 more)

### Community 42 - "HygieneConditioningSession"
Cohesion: 0.10
Nodes (4): HygieneConditioningSession, HygieneTabInspectorView, .captureQualityCard, .meshConditioningCard

### Community 43 - "MeshVertexIn"
Cohesion: 0.33
Nodes (5): MeshVertexIn, color, normal, position, uv

### Community 44 - "MeshOut"
Cohesion: 0.18
Nodes (8): meshFragmentShader(), MeshOut, color, normal, uv, pointFragmentShader(), PointOut, color

### Community 45 - "PointUniforms"
Cohesion: 0.17
Nodes (12): PointUniforms, colorMode, cropEnabled, cropMax, cropMin, hasDeviationBuffer, hasFlagsBuffer, maxElevation (+4 more)

### Community 46 - "ModelTabInspectorView"
Cohesion: 0.09
Nodes (13): AutoClassifyPanelView, .body, IFCConstraintReviewCardView, ModelTabInspectorView, .body, .createNewSection, .mepRunControls, .mepSummarySections (+5 more)

### Community 47 - "LiDARCaptureManager.swift"
Cohesion: 0.25
Nodes (6): ARKit, AVFoundation, CoreImage, os, RoomPlan, SceneKit

### Community 52 - "Tab 4 — `Verify` (`⌘4`)"
Cohesion: 0.22
Nodes (8): Informative / Read-Only Elements, Interactive Controls, Interactive Controls, Interactive Controls, Sub-Mode 1: `Preview`, Sub-Mode 2: `Measure`, Sub-Mode 3: `QA / LOA` (Exact Point-to-Triangle Accuracy & Coverage), Tab 4 — `Verify` (`⌘4`)

### Community 53 - "PointCloudScannerTests"
Cohesion: 0.22
Nodes (9): target, sources, dependencies, platform, settings, sources, type, path (+1 more)

### Community 54 - "PosedKeyframeGallerySheet"
Cohesion: 0.25
Nodes (3): 5. `PosedKeyframeGallerySheet` (Upright Field Photos), PosedKeyframeGallerySheet, .body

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

### Community 66 - "targets"
Cohesion: 0.33
Nodes (6): targets, build, test, schemes, PointCloudScanner, targets

### Community 67 - "options"
Cohesion: 0.33
Nodes (6): iOS, options, bundleIdPrefix, createIntermediateGroups, deploymentTarget, xcodeVersion

### Community 78 - "DocumentUndoController"
Cohesion: 0.08
Nodes (17): Informative / Read-Only Elements, Interactive Controls, Screen 3 — 3D Viewport & HUD, DocumentUndoController, BIMSnapshot, Entry, Payload, bim (+9 more)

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

### Community 88 - "String"
Cohesion: 0.07
Nodes (32): CaptureSessionMode, .id, lidarCloud, roomPlanPass, FieldHelpSheetView, .body, .filteredElements, .filteredPages (+24 more)

### Community 103 - "QAQCPressureTests"
Cohesion: 0.20
Nodes (5): AEC Field Reality Capture (iOS & iPadOS), Build & Verify, Capabilities, Governance & Documentation, QAQCPressureTests

## Knowledge Gaps
- **157 isolated node(s):** `bim`, `pointsAndBIM`, `.holdsPointBuffer`, `.undoCount`, `.redoCount` (+152 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 548 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **16 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `RenderSceneSnapshot` connect `RenderSceneSnapshot` to `ModelTabState`, `Sendable`, `LiveCaptureView`, `simd`, `View`, `PointCloudRenderer`, `OverlayLineVertex`?**
  _High betweenness centrality (0.144) - this node is a cross-community bridge._
- **Are the 32 inferred relationships involving `ScanDocumentSession` (e.g. with `DocumentUndoController` and `.applyBulkBIMPatch()`) actually correct?**
  _`ScanDocumentSession` has 32 INFERRED edges - model-reasoned connections that need verification._
- **What connects `bim`, `pointsAndBIM`, `.holdsPointBuffer` to the rest of the system?**
  _157 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `BulkBIMElementInspectorSheet` be split into smaller, more focused modules?**
  _Cohesion score 0.09745293466223699 - nodes in this community are weakly interconnected._
- **Why does `ScanDocumentSession` connect `ScanDocumentSession` to `ModelTabState`, `IFCTemplateCatalogSession`, `.body`, `ScanLibraryViewModel`, `simd`, `.commitPointSubset`, `ActivityReport`, `.publishError`, `BIMAuthoringSession`, `.classifySelection`, `HygieneConditioningSession`, `ModelTabInspectorView`, `.applyIFCTemplateBody`, `DatumAlignmentSession`, `VerifyTabInspectorView`, `BIMFilterAndCurationTests.swift`, `DocumentUndoController`, `String`?**
  _High betweenness centrality (0.134) - this node is a cross-community bridge._
- **Are the 2 inferred relationships involving `LiDARCaptureManager` (e.g. with `LiveCaptureView` and `.topHUD()`) actually correct?**
  _`LiDARCaptureManager` has 2 INFERRED edges - model-reasoned connections that need verification._
- **Should `SBOM.cdx.json` be split into smaller, more focused modules?**
  _Cohesion score 0.04756871035940803 - nodes in this community are weakly interconnected._