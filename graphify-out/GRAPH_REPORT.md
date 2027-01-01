# Graph Report - PointCloudScanner  (2026-12-31)

## Corpus Check
- 90 files · ~103,035 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 12 file(s) not represented in the graph (top: .bin 4, (none) 3, .wkt2 1)

## Summary
- 1391 nodes · 2803 edges · 89 communities (73 shown, 16 thin omitted)
- Extraction: 87% EXTRACTED · 13% INFERRED · 0% AMBIGUOUS · INFERRED: 352 edges (avg confidence: 0.86)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `8039f0a6`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- ScanDocumentSession
- BulkBIMElementInspectorSheet
- component
- BackgroundDepthProcessor
- RoomPlanHybridBridge
- VerifyTabState
- .resolveBIMProfile
- CaptureFrameFilters
- ModelTabState
- .body
- Capture & Hardware
- LiDARCaptureManager
- ScanLibraryViewModel
- RenderSceneSnapshot
- OrbitCameraController
- UploadQueueManager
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
- BIMAuthoringSession
- PosedKeyframeGallerySheet
- Identifiable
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
- BackgroundUploadSessionDelegate
- MeshOut
- PointUniforms
- PlanarSelectionInspectorView
- LiDARCaptureManager.swift
- Coordinator
- Interactive Controls
- .stopCapture
- SBOM.cdx.json
- Tab 4 — `Verify` (`⌘4`)
- PointCloudScannerTests
- PosedKeyframeGallerySheet
- DeliverTabInspectorView
- DatumAlignmentSession
- float4
- 3. Phase B Locked Physics Upgrades (Next Milestone)
- Getting Started & Device Tiers
- VerifyTabInspectorView
- MeshUniforms
- project.yml
- PointCloudScanner
- UploadPipelineError
- .fitPlanarSelection
- targets
- options
- UploadDestinationMode
- Field Reality Capture — Architecture Blueprint
- Field Reality Capture — Product Charter
- UploadJobStatus
- Appendix A: Software Bill of Materials (SBOM)
- BIMFilterAndCurationTests.swift
- Tab 5 — `Deliver` (`⌘5`)
- Scan Capture & Hygiene Specification
- .analyzeIFCConstraints
- Screen 3 — 3D Viewport & HUD
- Tab 1 — `Hygiene` (`⌘1`)
- capture_help_screenshots.sh
- .swiftlint.yml
- IFCEntityDetailView
- generate_sbom.sh
- MockUploadTransport
- 10-glossary-and-standards.md
- String
- QAQCPressureTests

## God Nodes (most connected - your core abstractions)
1. `BIMAuthoringSession` - 67 edges
2. `LiDARCaptureManager` - 61 edges
3. `ScanDocumentSession` - 59 edges
4. `RenderSceneSnapshot` - 47 edges
5. `BulkBIMElementInspectorSheet` - 44 edges
6. `ModelTabState` - 38 edges
7. `PointCloudRenderer` - 36 edges
8. `BIMElementInspectorSheet` - 32 edges
9. `HygieneConditioningSession` - 28 edges
10. `base` - 28 edges

## Surprising Connections (you probably didn't know these)
- `4. `IFCSchemaTemplateSheet` (Contracted IFC Schema Normalizer)` --references--> `IFCSchemaTemplateSheet`  [INFERRED]
  docs/help/09-supporting-sheets.md → Sources/UI/BIM/IFCSchemaTemplateSheet.swift
- `2. `BulkBIMElementInspectorSheet` (Revit-Style `<Varies>` Multi-Edit)` --references--> `BulkBIMElementInspectorSheet`  [INFERRED]
  docs/help/09-supporting-sheets.md → Sources/UI/Viewer/BulkBIMElementInspectorSheet.swift
- `Tab 3: `Model` (`⌘3` — `ScanViewerView+ModelTab.swift`)` --references--> `BulkBIMElementInspectorSheet`  [INFERRED]
  docs/UI_OPERATIONAL_OUTLINE.md → Sources/UI/Viewer/BulkBIMElementInspectorSheet.swift
- `3. `CoordinateSystemSheet` (OGC WKT2 & Helmert Registration)` --references--> `CoordinateSystemSheet`  [INFERRED]
  docs/help/09-supporting-sheets.md → Sources/UI/Viewer/CoordinateSystemSheet.swift
- `4. What is the ideal scanning distance?` --references--> `LiveCaptureView`  [INFERRED]
  docs/help/11-faq.md → Sources/UI/Capture/LiveCaptureView.swift

## Import Cycles
- None detected.

## Communities (89 total, 16 thin omitted)

### Community 1 - "BulkBIMElementInspectorSheet"
Cohesion: 0.10
Nodes (15): BulkBIMElementInspectorSheet, .aggregatedMissingCounts, .body, .commonSection, .mepItems, .mepSectionContent, .openingItems, .openingSectionContent (+7 more)

### Community 2 - "component"
Cohesion: 0.20
Nodes (10): bom-ref, description, name, properties, type, version, metadata, component (+2 more)

### Community 3 - "BackgroundDepthProcessor"
Cohesion: 0.16
Nodes (4): BackgroundDepthProcessor, IngestFrameStats, MeshAnchorSnapshot, State

### Community 4 - "RoomPlanHybridBridge"
Cohesion: 0.09
Nodes (6): Informative / Read-Only Elements, Interactive Controls, Screen 2 — Live Capture, RoomPlanHybridBridge, .arSession, .isSupported

### Community 5 - "VerifyTabState"
Cohesion: 0.16
Nodes (5): ViewerRenderSnapshotBuilder, SnapshotInput, HygieneTabState, .cropBox, VerifyTabState

### Community 7 - "CaptureFrameFilters"
Cohesion: 0.11
Nodes (9): CaptureFrameFilters, DepthNormalSample, PoseGateDecision, ingest, skipPoseUnchanged, skipVelocityTooFast, PoseMotionSample, RawSmoothComparison (+1 more)

### Community 8 - "ModelTabState"
Cohesion: 0.14
Nodes (5): AutoClassifyPanelView, .body, .body, ModelTabState, .activeAutoClassifyPreviewIndices

### Community 9 - ".body"
Cohesion: 0.15
Nodes (5): ScanViewerView, .body, .inspectorSidebar, .iPadKeyboardShortcuts, DeliverTabState

### Community 10 - "Capture & Hardware"
Cohesion: 0.11
Nodes (18): 10. How do I enforce my firm's or client's Revit IFC parameters in the field?, 11. Why does QA show some elements as "Occluded" instead of "Missing"?, 12. How do I import a 2D Metric Orthophoto into Revit, AutoCAD, or Civil 3D at true 1:1 scale?, 13. Does the Help System work offline on a jobsite?, 1. Which iPhones and iPads can run live LiDAR scanning?, 2. What can I do on an iPad mini or standard iPad without LiDAR?, 3. Why did Live Capture show a "Low Light (Untextured)" warning?, 4. What is the ideal scanning distance? (+10 more)

### Community 11 - "LiDARCaptureManager"
Cohesion: 0.09
Nodes (6): LiDARCaptureManager, .activeDisplaySession, .configuration, .isNearPointBudget, .isRoomPlanSupported, .pointBudgetRatio

### Community 12 - "ScanLibraryViewModel"
Cohesion: 0.06
Nodes (16): Screen 1: Jobsite Captures (`RootNavigationView`), PointCloudScannerApp, .body, IFCSchemaTemplateEditorView, .body, IFCSchemaTemplateSheet, .body, IFCTemplateCatalogSession (+8 more)

### Community 13 - "RenderSceneSnapshot"
Cohesion: 0.07
Nodes (17): MeshDisplayMode, hidden, .id, shaded, textured, wireframe, MetalViewportCallbacks, PointColorMode (+9 more)

### Community 14 - "OrbitCameraController"
Cohesion: 0.11
Nodes (5): ScanThumbnailRenderer, OrbitCameraController, .eyePosition, .viewMatrix, PhaseCMEPAndFieldCaptureTests

### Community 15 - "UploadQueueManager"
Cohesion: 0.15
Nodes (4): UploadJob, UploadQueueManager, .activeCount, Phase5And6Tests

### Community 16 - "pages.yml"
Cohesion: 0.06
Nodes (32): concurrency, cancel-in-progress, group, environment, runs-on, steps, name, url (+24 more)

### Community 17 - "base"
Cohesion: 0.08
Nodes (26): ASSETCATALOG_COMPILER_APPICON_NAME, ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME, BUNDLE_LOADER, CODE_SIGN_STYLE, CURRENT_PROJECT_VERSION, DEVELOPMENT_TEAM, ENABLE_PREVIEWS, GENERATE_INFOPLIST_FILE (+18 more)

### Community 18 - "LiveCaptureView"
Cohesion: 0.14
Nodes (7): CapturedScanPayload, LiveCaptureView, .alertBanners, .body, .isARLockedOverlay, .liveToolButtons, .saveFieldCaptureSheet

### Community 19 - "simd"
Cohesion: 0.28
Nodes (4): CoreGraphics, Foundation, Observation, simd

### Community 20 - "Sendable"
Cohesion: 0.25
Nodes (7): CryptoKit, BackgroundFileUploadTransport, HTTPMultipartUploadTransport, MultipartFileBuilder, UploadDestinationConfig, UploadReceipt, UploadTransport

### Community 21 - "View"
Cohesion: 0.09
Nodes (16): BIMElementInspectorSheet, .apsReadinessSection, .body, .customParametersSection, .disciplineSection, .identitySection, .isGroup, .isWall (+8 more)

### Community 22 - "ViewerToolTab"
Cohesion: 0.25
Nodes (8): ViewerToolTab, datum, deliver, hygiene, .id, model, .systemImage, verify

### Community 23 - "PointCloudRenderer"
Cohesion: 0.06
Nodes (7): Metal, MetalPointCloudView, Coordinator, MeshUniforms, MetalMeshVertex, PointCloudRenderer, PointUniforms

### Community 24 - "ActivityReport"
Cohesion: 0.19
Nodes (10): ActivityReport, ActivityReportMetric, ActivityReportOutcome, attention, completed, noChange, ActivityReportSheet, .body (+2 more)

### Community 25 - "CoordinateSystemSheet"
Cohesion: 0.15
Nodes (7): CoordinateSystemSheet, .body, .controlPointsSection, .crsDefinitionSection, .lmvMatrixSection, .mapConversionSection, .validation

### Community 27 - "BIMAuthoringSession"
Cohesion: 0.09
Nodes (4): BIMAuthoringSession, .bimReadinessSummary, .selectedGroup, .selectedGroupID

### Community 28 - "PosedKeyframeGallerySheet"
Cohesion: 0.18
Nodes (11): AEC Field Reality Capture — Screen-by-Screen Operational UI Outline, Companion Architecture & Governance Documentation, Navigation Map (Workflow-Ordered), Screen 2: Live Capture (`LiveCaptureView`), Screen 3: 3D Scan Viewer (`ScanViewerView` + 5 Modular Tab Views), Screen 4: Supporting Sheets, Tab 1: `Hygiene` (`⌘1` — `ScanViewerView+HygieneTab.swift`), Tab 2: `Datum` (`⌘2` — `ScanViewerView+DatumTab.swift`) (+3 more)

### Community 29 - "Identifiable"
Cohesion: 0.31
Nodes (7): FieldHelpSheetView, .body, .filteredElements, .filteredPages, OfflineHelpElement, OfflineHelpIndex, OfflineHelpPage

### Community 30 - "OverlayLineVertex"
Cohesion: 0.25
Nodes (3): OverlayGeometryBuffers, OverlayLineVertex, SceneOverlayGeometryBuilder

### Community 31 - "ModelTabInspectorView"
Cohesion: 0.28
Nodes (5): ModelTabInspectorView, .createNewSection, .mepRunControls, .mepSummarySections, .structuralTopologySummarySections

### Community 32 - "RealityGeometryCore"
Cohesion: 0.25
Nodes (4): RealityGeometryCore, RealityGeometryIFC, RealityGeometryMedia, ScanThumbnailBootstrap

### Community 34 - "PointCloudScanner"
Cohesion: 0.21
Nodes (4): PointCloudScanner, IFCStandardCatalogTests, Phase2And3Tests, XCTest

### Community 35 - "UploadQueueSheetView"
Cohesion: 0.25
Nodes (5): Informative / Read-Only Elements, Interactive Controls, Screen 1 — Scan Library, UploadQueueSheetView, .body

### Community 36 - "View"
Cohesion: 0.17
Nodes (7): .selectEditSection, SelectedBIMElementCardView, .body, UnifiedBIMObjectListView, .body, ViewerAxisSlider, .body

### Community 37 - "Field Reality Capture — Architecture Blueprint"
Cohesion: 0.15
Nodes (12): 4. `.pcscan` On-Disk Bundle Contract, LineVertex, color, position, MeshVertexIn, color, normal, position (+4 more)

### Community 38 - "SwiftUI"
Cohesion: 0.29
Nodes (3): MetalKit, SwiftUI, UIKit

### Community 39 - "Shaders.metal"
Cohesion: 0.33
Nodes (6): deviationColor(), heatmapColor(), lineVertexShader(), meshVertexShader(), pointVertexShader(), semanticClassColor()

### Community 40 - "Screen 4 — Supporting Modal Sheets"
Cohesion: 0.29
Nodes (6): 1. `BIMElementInspectorSheet` (Single Element Authoring), 2. `BulkBIMElementInspectorSheet` (Revit-Style `<Varies>` Multi-Edit), 3. `CoordinateSystemSheet` (OGC WKT2 & Helmert Registration), 4. `IFCSchemaTemplateSheet` (Contracted IFC Schema Normalizer), 6. `UploadQueueSheetView` (Background Transfer Manager), Screen 4 — Supporting Modal Sheets

### Community 41 - "RangeCoachingZone"
Cohesion: 0.33
Nodes (6): RangeCoachingZone, far, .label, optimal, tooClose, unknown

### Community 42 - "HygieneConditioningSession"
Cohesion: 0.08
Nodes (5): HygieneConditioningSession, HygieneTabInspectorView, .body, .captureQualityCard, .meshConditioningCard

### Community 44 - "MeshOut"
Cohesion: 0.29
Nodes (5): meshFragmentShader(), MeshOut, color, normal, uv

### Community 45 - "PointUniforms"
Cohesion: 0.17
Nodes (12): PointUniforms, colorMode, cropEnabled, cropMax, cropMin, hasDeviationBuffer, hasFlagsBuffer, maxElevation (+4 more)

### Community 46 - "PlanarSelectionInspectorView"
Cohesion: 0.18
Nodes (5): IFCConstraintReviewCardView, PlanarSelectionFitHelper, PlanarSelectionInspectorView, .body, planeLayerChip()

### Community 47 - "LiDARCaptureManager.swift"
Cohesion: 0.25
Nodes (6): ARKit, AVFoundation, CoreImage, os, RoomPlan, SceneKit

### Community 49 - "Interactive Controls"
Cohesion: 0.50
Nodes (3): Informative / Read-Only Elements, Interactive Controls, Tab 2 — `Datum` (`⌘2`)

### Community 51 - "SBOM.cdx.json"
Cohesion: 0.25
Nodes (7): bomFormat, components, dependencies, $schema, serialNumber, specVersion, version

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
Nodes (4): DeliverTabInspectorView, .body, .selectedWallGroupForOrtho, .toolContent

### Community 57 - "float4"
Cohesion: 0.25
Nodes (6): lineFragmentShader(), LineOut, color, pointFragmentShader(), PointOut, color

### Community 58 - "3. Phase B Locked Physics Upgrades (Next Milestone)"
Cohesion: 0.29
Nodes (7): 3. Phase B Locked Physics Upgrades (Next Milestone), B.1 Profile-Tiered Physics Gates (ON by default, individually overridable), B.2 `cos²θ / d²` Incidence Weighting, B.3 Raw vs. Smoothed Depth Disagreement Gate, B.4 Depth-Map Sensor Rim Vignette Mask, B.5 Huber / Normal-Consistent Surfel Voxel Accumulator, B.6 1-Tap Submap Loop-Closure ICP Stitch & Live Coaching HUD

### Community 59 - "Getting Started & Device Tiers"
Cohesion: 0.29
Nodes (6): 1. End-to-End Field Workflow, 2. Supported Apple Device Classes, 3. 3D Viewport Gestures & iPad Keyboard Shortcuts, Getting Started & Device Tiers, iPad Hardware Keyboard Shortcuts, Touch & Trackpad Gestures

### Community 60 - "VerifyTabInspectorView"
Cohesion: 0.19
Nodes (4): VerifyTabInspectorView, .body, .previewControls, .qaLOAControls

### Community 61 - "MeshUniforms"
Cohesion: 0.29
Nodes (6): MeshUniforms, isWireframe, maxElevation, minElevation, useTexture, viewProjectionMatrix

### Community 62 - "project.yml"
Cohesion: 0.29
Nodes (6): name, packages, RealityGeometryKernel, path, settings, targets

### Community 63 - "PointCloudScanner"
Cohesion: 0.29
Nodes (7): package, product, dependencies, platform, settings, type, PointCloudScanner

### Community 64 - "UploadPipelineError"
Cohesion: 0.29
Nodes (5): UploadPipelineError, checksumVerificationFailed, .errorDescription, httpFailure, invalidEndpointURL

### Community 66 - "targets"
Cohesion: 0.33
Nodes (6): targets, build, test, schemes, PointCloudScanner, targets

### Community 67 - "options"
Cohesion: 0.33
Nodes (6): iOS, options, bundleIdPrefix, createIntermediateGroups, deploymentTarget, xcodeVersion

### Community 68 - "UploadDestinationMode"
Cohesion: 0.33
Nodes (5): UploadDestinationMode, backgroundHTTP, httpMultipart, .id, mockLocal

### Community 69 - "Field Reality Capture — Architecture Blueprint"
Cohesion: 0.33
Nodes (5): 1. Two-Unit Workspace Layout, 2. End-to-End Data Flow, 3. Viewer Tab Responsibilities & Landing Logic, 5. Governance & Concurrency Boundaries, Field Reality Capture — Architecture Blueprint

### Community 70 - "Field Reality Capture — Product Charter"
Cohesion: 0.33
Nodes (6): 1. Mission & Product Identity, 2. Target AEC Field Personas, 3. Workflow-First Design Principle, 4. Non-Negotiable Standards & Governance Commitments, 5. Hardware Tier Strategy (`iOS / iPadOS 18.0+`), Field Reality Capture — Product Charter

### Community 71 - "UploadJobStatus"
Cohesion: 0.33
Nodes (5): UploadJobStatus, completed, failed, packaging, uploading

### Community 72 - "Appendix A: Software Bill of Materials (SBOM)"
Cohesion: 0.40
Nodes (5): A.1 First-Party Internal Swift Package (`RealityGeometryKernel`), A.2 Runtime Dependencies (Apple First-Party OS Frameworks), A.3 Build & Quality Toolchain (Development Only — Not Shipped in App Binary), A.4 Bundled Open-Standards Reference Data, Appendix A: Software Bill of Materials (SBOM)

### Community 75 - "Tab 5 — `Deliver` (`⌘5`)"
Cohesion: 0.50
Nodes (3): Informative / Read-Only Elements, Interactive Controls, Tab 5 — `Deliver` (`⌘5`)

### Community 76 - "Scan Capture & Hygiene Specification"
Cohesion: 0.50
Nodes (3): 1. Survey-Fidelity Invariant, 2. Live Capture Pipeline (Implemented in Phase 0 / Unified Capture), Scan Capture & Hygiene Specification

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

### Community 88 - "String"
Cohesion: 0.08
Nodes (26): CaptureSessionMode, .id, lidarCloud, roomPlanPass, CaptureTelemetrySnapshot, InspectViewMode, .id, ifcPreview (+18 more)

### Community 103 - "QAQCPressureTests"
Cohesion: 0.20
Nodes (5): AEC Field Reality Capture (iOS & iPadOS), Build & Verify, Capabilities, Governance & Documentation, QAQCPressureTests

## Knowledge Gaps
- **153 isolated node(s):** `.body`, `.activeTemplate`, `.body`, `.selectedGroupID`, `.selectedGroup` (+148 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 532 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **16 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `LiveCaptureView` connect `LiveCaptureView` to `RoomPlanHybridBridge`, `.body`, `Capture & Hardware`, `LiDARCaptureManager`, `ScanLibraryViewModel`, `RenderSceneSnapshot`, `PosedKeyframeGallerySheet`, `UploadQueueSheetView`, `View`, `SwiftUI`, `.stopCapture`, `3. Phase B Locked Physics Upgrades (Next Milestone)`?**
  _High betweenness centrality (0.124) - this node is a cross-community bridge._
- **Are the 2 inferred relationships involving `LiDARCaptureManager` (e.g. with `LiveCaptureView` and `.topHUD()`) actually correct?**
  _`LiDARCaptureManager` has 2 INFERRED edges - model-reasoned connections that need verification._
- **What connects `.body`, `.activeTemplate`, `.body` to the rest of the system?**
  _153 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `BulkBIMElementInspectorSheet` be split into smaller, more focused modules?**
  _Cohesion score 0.09745293466223699 - nodes in this community are weakly interconnected._
- **Why does `ScanDocumentSession` connect `ScanDocumentSession` to `VerifyTabState`, `.body`, `ScanLibraryViewModel`, `simd`, `.publishError`, `BIMAuthoringSession`, `Identifiable`, `HygieneConditioningSession`, `DeliverTabInspectorView`, `DatumAlignmentSession`, `VerifyTabInspectorView`, `.fitPlanarSelection`?**
  _High betweenness centrality (0.120) - this node is a cross-community bridge._
- **Are the 29 inferred relationships involving `ScanDocumentSession` (e.g. with `.applyBulkBIMPatch()` and `.applyIFCConstraintProposals()`) actually correct?**
  _`ScanDocumentSession` has 29 INFERRED edges - model-reasoned connections that need verification._
- **Should `RoomPlanHybridBridge` be split into smaller, more focused modules?**
  _Cohesion score 0.09359605911330049 - nodes in this community are weakly interconnected._