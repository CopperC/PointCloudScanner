# Graph Report - PointCloudScanner  (2026-12-31)

## Corpus Check
- 99 files · ~112,789 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 12 file(s) not represented in the graph (top: .bin 4, (none) 3, .wkt2 1)

## Summary
- 1446 nodes · 2810 edges · 86 communities (54 shown, 32 thin omitted)
- Extraction: 91% EXTRACTED · 9% INFERRED · 0% AMBIGUOUS · INFERRED: 265 edges (avg confidence: 0.86)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `628be2e2`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- ScanLibraryViewModel
- BulkBIMElementInspectorSheet
- SBOM.cdx.json
- String
- RoomPlanHybridBridge
- Identifiable
- UploadDestinationMode
- CaptureFrameFilters
- SpatialAutoClassifierTests
- ScanViewerView
- MockUploadTransport
- LiDARCaptureManager
- .body
- RenderSceneSnapshot
- OrbitCameraController
- State
- pages.yml
- base
- LiveCaptureView
- simd
- Sendable
- View
- PointCloudRenderer
- ActivityReport
- CoordinateSystemSheet
- PointCloudScannerApp
- PosedKeyframeGallerySheet
- Capture & Hardware
- OverlayLineVertex
- .unifiedBIMObjectList
- XCTestCase
- UploadQueueSheetView
- Field Reality Capture — Architecture Blueprint
- SwiftUI
- Shaders.metal
- IFCSchemaTemplateSheet
- MeshOut
- PointUniforms
- .planarModelInspector
- LiDARCaptureManager.swift
- Coordinator
- SpatialRelationshipEngineTests
- SemanticClass
- Tab 4 — `Verify` (`⌘4`)
- PointCloudScannerTests
- PosedKeyframeGallerySheet
- .writeOrthoArtifacts
- Phase4ExporterTests
- IFCandSTEPExporterTests
- Getting Started & Device Tiers
- MeshUniforms
- project.yml
- PointCloudScanner
- MeshVertexIn
- targets
- options
- IFCTemplateAndIndustrialImportTests
- ScanRowView
- UnifiedRealityCaptureTests
- Phase1CoreTests
- SceneTopologyGraphTests
- UploadQueueManager
- WKT2SpatialReferenceTests
- .build
- Screen 3 — 3D Viewport & HUD
- Tab 1 — `Hygiene` (`⌘1`)
- capture_help_screenshots.sh
- .swiftlint.yml
- Identifiable
- generate_sbom.sh
- ScanUploadManifest
- 10-glossary-and-standards.md
- FieldHelpSheetView
- BackgroundUploadSessionDelegate
- Interactive Controls
- .body
- BIMInspectorConfiguration
- UploadJobStatus
- QAQCPressureTests
- BIMFilterAndCurationTests

## God Nodes (most connected - your core abstractions)
1. `ScanLibraryViewModel` - 113 edges
2. `ScanViewerView` - 113 edges
3. `LiDARCaptureManager` - 61 edges
4. `RenderSceneSnapshot` - 47 edges
5. `BulkBIMElementInspectorSheet` - 44 edges
6. `PointCloudRenderer` - 36 edges
7. `BIMElementInspectorSheet` - 32 edges
8. `ScanUploadManifest` - 31 edges
9. `simd` - 28 edges
10. `base` - 28 edges

## Surprising Connections (you probably didn't know these)
- `4. What is the ideal scanning distance?` --references--> `LiveCaptureView`  [INFERRED]
  docs/help/11-faq.md → Sources/UI/Capture/LiveCaptureView.swift
- `B.6 1-Tap Submap Loop-Closure ICP Stitch & Live Coaching HUD` --references--> `LiveCaptureView`  [INFERRED]
  docs/SCAN_CAPTURE_AND_HYGIENE_SPEC.md → Sources/UI/Capture/LiveCaptureView.swift
- `Screen 2: Live Capture (`LiveCaptureView`)` --references--> `LiveCaptureView`  [INFERRED]
  docs/UI_OPERATIONAL_OUTLINE.md → Sources/UI/Capture/LiveCaptureView.swift
- `1. `BIMElementInspectorSheet` (Single Element Authoring)` --references--> `BIMElementInspectorSheet`  [INFERRED]
  docs/help/09-supporting-sheets.md → Sources/UI/Viewer/BIMElementInspectorSheet.swift
- `2. `BulkBIMElementInspectorSheet` (Revit-Style `<Varies>` Multi-Edit)` --references--> `BulkBIMElementInspectorSheet`  [INFERRED]
  docs/help/09-supporting-sheets.md → Sources/UI/Viewer/BulkBIMElementInspectorSheet.swift

## Import Cycles
- None detected.

## Communities (86 total, 32 thin omitted)

### Community 0 - "ScanLibraryViewModel"
Cohesion: 0.05
Nodes (6): ScanLibraryViewModel, .activeIFCTemplate, .bimReadinessSummary, .selectedGroup, .selectedGroupID, .selectedScan

### Community 1 - "BulkBIMElementInspectorSheet"
Cohesion: 0.09
Nodes (15): BulkBIMElementInspectorSheet, .aggregatedMissingCounts, .body, .commonSection, .mepItems, .mepSectionContent, .openingItems, .openingSectionContent (+7 more)

### Community 2 - "SBOM.cdx.json"
Cohesion: 0.04
Nodes (42): A.1 First-Party Internal Swift Package (`RealityGeometryKernel`), A.2 Runtime Dependencies (Apple First-Party OS Frameworks), A.3 Build & Quality Toolchain (Development Only — Not Shipped in App Binary), A.4 Bundled Open-Standards Reference Data, Appendix A: Software Bill of Materials (SBOM), bomFormat, bom-ref, description (+34 more)

### Community 4 - "RoomPlanHybridBridge"
Cohesion: 0.09
Nodes (6): Informative / Read-Only Elements, Interactive Controls, Screen 2 — Live Capture, RoomPlanHybridBridge, .arSession, .isSupported

### Community 5 - "Identifiable"
Cohesion: 0.06
Nodes (33): CaptureSessionMode, .id, lidarCloud, roomPlanPass, InspectViewMode, .id, ifcPreview, mesh (+25 more)

### Community 6 - "UploadDestinationMode"
Cohesion: 0.27
Nodes (6): UploadArtifactManifest, UploadDestinationMode, backgroundHTTP, httpMultipart, .id, mockLocal

### Community 7 - "CaptureFrameFilters"
Cohesion: 0.10
Nodes (15): CaptureFrameFilters, DepthNormalSample, PoseGateDecision, ingest, skipPoseUnchanged, skipVelocityTooFast, PoseMotionSample, RangeCoachingZone (+7 more)

### Community 9 - "ScanViewerView"
Cohesion: 0.06
Nodes (12): .selectedWallGroupForOrtho, .hygieneMeshConditioningCard, .mepRunControls, .mepSummarySections, ScanViewerView, .activeAutoClassifyPreviewIndices, .activeCropBox, .inspectorSidebar (+4 more)

### Community 11 - "LiDARCaptureManager"
Cohesion: 0.09
Nodes (7): LiDARCaptureManager, .activeDisplaySession, .isNearPointBudget, .isRoomPlanSupported, .pointBudgetRatio, .bottomControls, .captureSettingsSheet

### Community 13 - "RenderSceneSnapshot"
Cohesion: 0.07
Nodes (17): MeshDisplayMode, hidden, .id, shaded, textured, wireframe, MetalViewportCallbacks, PointColorMode (+9 more)

### Community 14 - "OrbitCameraController"
Cohesion: 0.09
Nodes (8): RealityGeometryCore, RealityGeometryIFC, RealityGeometryMedia, ScanThumbnailBootstrap, ScanThumbnailRenderer, OrbitCameraController, .eyePosition, .viewMatrix

### Community 15 - "State"
Cohesion: 0.13
Nodes (5): BackgroundDepthProcessor, IngestFrameStats, MeshAnchorSnapshot, State, .configuration

### Community 16 - "pages.yml"
Cohesion: 0.06
Nodes (32): concurrency, cancel-in-progress, group, environment, runs-on, steps, name, url (+24 more)

### Community 17 - "base"
Cohesion: 0.08
Nodes (26): ASSETCATALOG_COMPILER_APPICON_NAME, ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME, BUNDLE_LOADER, CODE_SIGN_STYLE, CURRENT_PROJECT_VERSION, DEVELOPMENT_TEAM, ENABLE_PREVIEWS, GENERATE_INFOPLIST_FILE (+18 more)

### Community 18 - "LiveCaptureView"
Cohesion: 0.12
Nodes (7): CapturedScanPayload, LiveCaptureView, .alertBanners, .body, .isARLockedOverlay, .liveToolButtons, .saveFieldCaptureSheet

### Community 19 - "simd"
Cohesion: 0.19
Nodes (5): CoreGraphics, Foundation, PointCloudScanner, simd, XCTest

### Community 20 - "Sendable"
Cohesion: 0.22
Nodes (11): CryptoKit, BackgroundFileUploadTransport, HTTPMultipartUploadTransport, UploadDestinationConfig, UploadPipelineError, checksumVerificationFailed, .errorDescription, httpFailure (+3 more)

### Community 21 - "View"
Cohesion: 0.13
Nodes (11): BIMElementInspectorSheet, .apsReadinessSection, .body, .customParametersSection, .disciplineSection, .isGroup, .isWall, .mepSection (+3 more)

### Community 23 - "PointCloudRenderer"
Cohesion: 0.06
Nodes (8): Metal, MetalKit, MetalPointCloudView, Coordinator, MeshUniforms, MetalMeshVertex, PointCloudRenderer, PointUniforms

### Community 24 - "ActivityReport"
Cohesion: 0.17
Nodes (14): ActivityReport, ActivityReportMetric, ActivityReportOutcome, attention, completed, noChange, ActivityReportSheet, .body (+6 more)

### Community 25 - "CoordinateSystemSheet"
Cohesion: 0.12
Nodes (10): Informative / Read-Only Elements, Interactive Controls, Tab 2 — `Datum` (`⌘2`), CoordinateSystemSheet, .body, .controlPointsSection, .crsDefinitionSection, .lmvMatrixSection (+2 more)

### Community 28 - "PosedKeyframeGallerySheet"
Cohesion: 0.17
Nodes (12): AEC Field Reality Capture — Screen-by-Screen Operational UI Outline, Companion Architecture & Governance Documentation, Navigation Map (Workflow-Ordered), Screen 1: Jobsite Captures (`RootNavigationView`), Screen 2: Live Capture (`LiveCaptureView`), Screen 3: 3D Scan Viewer (`ScanViewerView` + 5 Modular Tab Views), Screen 4: Supporting Sheets, Tab 1: `Hygiene` (`⌘1` — `ScanViewerView+HygieneTab.swift`) (+4 more)

### Community 29 - "Capture & Hardware"
Cohesion: 0.11
Nodes (18): 10. How do I enforce my firm's or client's Revit IFC parameters in the field?, 11. Why does QA show some elements as "Occluded" instead of "Missing"?, 12. How do I import a 2D Metric Orthophoto into Revit, AutoCAD, or Civil 3D at true 1:1 scale?, 13. Does the Help System work offline on a jobsite?, 1. Which iPhones and iPads can run live LiDAR scanning?, 2. What can I do on an iPad mini or standard iPad without LiDAR?, 3. Why did Live Capture show a "Low Light (Untextured)" warning?, 4. What is the ideal scanning distance? (+10 more)

### Community 30 - "OverlayLineVertex"
Cohesion: 0.25
Nodes (3): OverlayGeometryBuffers, OverlayLineVertex, SceneOverlayGeometryBuilder

### Community 31 - ".unifiedBIMObjectList"
Cohesion: 0.18
Nodes (3): .planarSelectionControls, .viewportCanvas, .verifyPreviewControls

### Community 34 - "XCTestCase"
Cohesion: 0.07
Nodes (7): BIMBulkEditAndReadinessTests, IFCBIMWallSelectionTests, IFCStandardCatalogTests, Phase2And3Tests, Phase5And6Tests, PhaseBStructuralAndOpeningsTests, PhaseCMEPAndFieldCaptureTests

### Community 35 - "UploadQueueSheetView"
Cohesion: 0.11
Nodes (14): Informative / Read-Only Elements, Interactive Controls, Screen 1 — Scan Library, Informative / Read-Only Elements, Interactive Controls, Tab 5 — `Deliver` (`⌘5`), 1. `BIMElementInspectorSheet` (Single Element Authoring), 2. `BulkBIMElementInspectorSheet` (Revit-Style `<Varies>` Multi-Edit) (+6 more)

### Community 37 - "Field Reality Capture — Architecture Blueprint"
Cohesion: 0.14
Nodes (12): 1. Two-Unit Workspace Layout, 2. End-to-End Data Flow, 3. Viewer Tab Responsibilities & Landing Logic, 4. `.pcscan` On-Disk Bundle Contract, 5. Governance & Concurrency Boundaries, Field Reality Capture — Architecture Blueprint, LineVertex, color (+4 more)

### Community 39 - "Shaders.metal"
Cohesion: 0.24
Nodes (9): deviationColor(), heatmapColor(), lineFragmentShader(), LineOut, color, lineVertexShader(), meshVertexShader(), pointVertexShader() (+1 more)

### Community 43 - "IFCSchemaTemplateSheet"
Cohesion: 0.24
Nodes (5): IFCSchemaTemplateEditorView, .body, IFCSchemaTemplateSheet, .body, UniformTypeIdentifiers

### Community 44 - "MeshOut"
Cohesion: 0.18
Nodes (8): meshFragmentShader(), MeshOut, color, normal, uv, pointFragmentShader(), PointOut, color

### Community 45 - "PointUniforms"
Cohesion: 0.17
Nodes (12): PointUniforms, colorMode, cropEnabled, cropMax, cropMin, hasDeviationBuffer, hasFlagsBuffer, maxElevation (+4 more)

### Community 47 - "LiDARCaptureManager.swift"
Cohesion: 0.20
Nodes (7): ARKit, AVFoundation, CoreImage, Observation, os, RoomPlan, SceneKit

### Community 51 - "SemanticClass"
Cohesion: 0.40
Nodes (4): .identitySection, .allPreviewItemsReadyForSignOff, SemanticClass, .swiftUIColor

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

### Community 75 - "UploadQueueManager"
Cohesion: 0.52
Nodes (3): UploadJob, UploadQueueManager, .activeCount

### Community 77 - ".build"
Cohesion: 0.19
Nodes (4): MultipartFileBuilder, ScanUploadPackage, PackageInput, .totalByteCount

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

### Community 82 - "Identifiable"
Cohesion: 0.11
Nodes (18): IFCStandardCatalogStore, .isAvailable, IFCStandardEntityRecord, .id, IFCStandardPredefinedType, .id, IFCStandardPropertyRecord, .id (+10 more)

### Community 88 - "FieldHelpSheetView"
Cohesion: 0.33
Nodes (7): FieldHelpSheetView, .body, .filteredElements, .filteredPages, OfflineHelpElement, OfflineHelpIndex, OfflineHelpPage

### Community 91 - "Interactive Controls"
Cohesion: 0.22
Nodes (8): Informative / Read-Only Elements, Interactive Controls, Interactive Controls, Interactive Controls, Sub-Mode 1: `Select / Edit` (Curation, Phase E Snaps & Bulk Authoring), Sub-Mode 2: `Create New` (Manual Precision Authoring), Sub-Mode 3: `Auto-Classify` (6-Stage Deterministic Solver), Tab 3 — `Model` (`⌘3`)

### Community 102 - "UploadJobStatus"
Cohesion: 0.33
Nodes (5): UploadJobStatus, completed, failed, packaging, uploading

## Knowledge Gaps
- **157 isolated node(s):** `SQLite3`, `.id`, `.id`, `.id`, `.id` (+152 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 567 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **32 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `ScanViewerView` connect `ScanViewerView` to `ScanLibraryViewModel`, `String`, `Identifiable`, `.body`, `RenderSceneSnapshot`, `simd`, `View`, `ActivityReport`, `ScanLibraryViewModel`, `PosedKeyframeGallerySheet`, `.unifiedBIMObjectList`, `UploadQueueSheetView`, `.bimFilterControls`, `SwiftUI`, `.planarModelInspector`, `SemanticClass`, `.writeOrthoArtifacts`, `.qaMetricRow`, `.body`?**
  _High betweenness centrality (0.181) - this node is a cross-community bridge._
- **Are the 7 inferred relationships involving `ScanLibraryViewModel` (e.g. with `PointCloudScannerApp` and `.body`) actually correct?**
  _`ScanLibraryViewModel` has 7 INFERRED edges - model-reasoned connections that need verification._
- **What connects `SQLite3`, `.id`, `.id` to the rest of the system?**
  _157 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `ScanLibraryViewModel` be split into smaller, more focused modules?**
  _Cohesion score 0.05121951219512195 - nodes in this community are weakly interconnected._
- **Why does `ScanLibraryViewModel` connect `ScanLibraryViewModel` to `ScanViewerView`, `.body`, `simd`, `PointCloudScannerApp`, `ScanLibraryViewModel`, `.unifiedBIMObjectList`, `.replaceMetadata`, `IFCSchemaTemplateSheet`, `LiDARCaptureManager.swift`, `.updateSpatialReference`, `.applyIFCTemplate`, `UploadQueueManager`, `.body`?**
  _High betweenness centrality (0.127) - this node is a cross-community bridge._
- **Are the 3 inferred relationships involving `ScanViewerView` (e.g. with `Interactive Controls` and `Screen 3: 3D Scan Viewer (`ScanViewerView` + 5 Modular Tab Views)`) actually correct?**
  _`ScanViewerView` has 3 INFERRED edges - model-reasoned connections that need verification._
- **Should `BulkBIMElementInspectorSheet` be split into smaller, more focused modules?**
  _Cohesion score 0.09408033826638477 - nodes in this community are weakly interconnected._