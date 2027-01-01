# Graph Report - PointCloudScanner  (2026-12-31)

## Corpus Check
- 87 files · ~111,969 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 10 file(s) not represented in the graph (top: .bin 4, (none) 2, .wkt2 1)

## Summary
- 1466 nodes · 3166 edges · 87 communities (51 shown, 36 thin omitted)
- Extraction: 89% EXTRACTED · 11% INFERRED · 0% AMBIGUOUS · INFERRED: 364 edges (avg confidence: 0.86)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `d52d3cd4`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- ScanLibraryViewModel
- BulkBIMElementInspectorSheet
- SBOM.cdx.json
- UUID
- RoomPlanHybridBridge
- Identifiable
- ScanBundleStore
- CaptureFrameFilters
- PointCloudRenderer
- ScanViewerView
- LiDARCaptureManager
- MetalPointCloudView
- OrbitCameraController
- BackgroundDepthProcessor
- pages.yml
- base
- LiveCaptureView
- simd
- Sendable
- View
- PointColorMode
- Coordinator
- ActivityReport
- CoordinateSystemSheet
- .body
- ScanUploadPipeline.swift
- PosedKeyframeGallerySheet
- Capture & Hardware
- LineVertex
- .unifiedBIMObjectList
- .build
- XCTestCase
- UploadQueueSheetView
- String
- Field Reality Capture — Architecture Blueprint
- SwiftUI
- Shaders.metal
- ScanUploadManifest
- CaptureTelemetrySnapshot
- UploadJobStatus
- IFCSchemaTemplateSheet
- MeshOut
- PointUniforms
- .planarModelInspector
- LiDARCaptureManager.swift
- BackgroundUploadSessionDelegate
- SpatialRelationshipEngineTests
- build_help_index.py
- SemanticClass
- Tab 4 — `Verify` (`⌘4`)
- PointCloudScannerTests
- .body
- .writeOrthoArtifacts
- Phase4ExporterTests
- IFCandSTEPExporterTests
- Getting Started & Device Tiers
- .qaMetricRow
- MeshUniforms
- project.yml
- PointCloudScanner
- BIMInspectorConfiguration
- MeshVertexIn
- targets
- options
- IFCBIMWallSelectionTests
- IFCTemplateAndIndustrialImportTests
- QAQCPressureTests
- UnifiedRealityCaptureTests
- Phase1CoreTests
- SceneTopologyGraphTests
- SpatialAutoClassifierTests
- WKT2SpatialReferenceTests
- Screen 2 — Live Capture
- Screen 3 — 3D Viewport & HUD
- Tab 1 — `Hygiene` (`⌘1`)
- capture_help_screenshots.sh
- .swiftlint.yml
- BIMFilterAndCurationTests
- generate_sbom.sh
- 10-glossary-and-standards.md

## God Nodes (most connected - your core abstractions)
1. `ScanViewerView` - 115 edges
2. `ScanLibraryViewModel` - 110 edges
3. `ScanBundleStore` - 95 edges
4. `PointCloudRenderer` - 71 edges
5. `LiDARCaptureManager` - 58 edges
6. `MetalPointCloudView` - 45 edges
7. `BulkBIMElementInspectorSheet` - 43 edges
8. `BIMElementInspectorSheet` - 32 edges
9. `ScanUploadManifest` - 31 edges
10. `base` - 28 edges

## Surprising Connections (you probably didn't know these)
- `4. `IFCSchemaTemplateSheet` (Contracted IFC Schema Normalizer)` --references--> `IFCSchemaTemplateSheet`  [INFERRED]
  docs/help/09-supporting-sheets.md → Sources/UI/BIM/IFCSchemaTemplateSheet.swift
- `4. What is the ideal scanning distance?` --references--> `LiveCaptureView`  [INFERRED]
  docs/help/11-faq.md → Sources/UI/Capture/LiveCaptureView.swift
- `B.6 1-Tap Submap Loop-Closure ICP Stitch & Live Coaching HUD` --references--> `LiveCaptureView`  [INFERRED]
  docs/SCAN_CAPTURE_AND_HYGIENE_SPEC.md → Sources/UI/Capture/LiveCaptureView.swift
- `Screen 2: Live Capture (`LiveCaptureView`)` --references--> `LiveCaptureView`  [INFERRED]
  docs/UI_OPERATIONAL_OUTLINE.md → Sources/UI/Capture/LiveCaptureView.swift
- `Screen 1: Jobsite Captures (`RootNavigationView`)` --references--> `RootNavigationView`  [INFERRED]
  docs/UI_OPERATIONAL_OUTLINE.md → Sources/UI/Library/RootNavigationView.swift

## Import Cycles
- None detected.

## Communities (87 total, 36 thin omitted)

### Community 0 - "ScanLibraryViewModel"
Cohesion: 0.06
Nodes (6): ScanLibraryViewModel, .activeIFCTemplate, .bimReadinessSummary, .selectedGroup, .selectedGroupID, .selectedScan

### Community 1 - "BulkBIMElementInspectorSheet"
Cohesion: 0.08
Nodes (23): Informative / Read-Only Elements, Interactive Controls, Interactive Controls, Interactive Controls, Sub-Mode 1: `Select / Edit` (Curation, Phase E Snaps & Bulk Authoring), Sub-Mode 2: `Create New` (Manual Precision Authoring), Sub-Mode 3: `Auto-Classify` (6-Stage Deterministic Solver), Tab 3 — `Model` (`⌘3`) (+15 more)

### Community 2 - "SBOM.cdx.json"
Cohesion: 0.04
Nodes (41): A.1 First-Party Internal Swift Package (`RealityGeometryKernel`), A.2 Runtime Dependencies (Apple First-Party OS Frameworks), A.3 Build & Quality Toolchain (Development Only — Not Shipped in App Binary), Appendix A: Software Bill of Materials (SBOM), bomFormat, bom-ref, description, name (+33 more)

### Community 3 - "UUID"
Cohesion: 0.10
Nodes (6): BinaryPointIO, ScanStorageError, corruptedPointBuffer, .errorDescription, invalidBinaryHeader, scanNotFound

### Community 4 - "RoomPlanHybridBridge"
Cohesion: 0.06
Nodes (5): ARCameraBackgroundView, Coordinator, RoomPlanHybridBridge, .arSession, .isSupported

### Community 5 - "Identifiable"
Cohesion: 0.07
Nodes (36): FieldHelpSheetView, .body, .filteredElements, .filteredPages, OfflineHelpElement, OfflineHelpIndex, OfflineHelpPage, InspectViewMode (+28 more)

### Community 7 - "CaptureFrameFilters"
Cohesion: 0.11
Nodes (9): CaptureFrameFilters, DepthNormalSample, PoseGateDecision, ingest, skipPoseUnchanged, skipVelocityTooFast, PoseMotionSample, RawSmoothComparison (+1 more)

### Community 9 - "ScanViewerView"
Cohesion: 0.06
Nodes (16): .selectedWallGroupForOrtho, .hygieneMeshConditioningCard, .mepRunControls, .mepSummarySections, ScanViewerView, .activeAutoClassifyPreviewIndices, .activeCropBox, .inspectorSidebar (+8 more)

### Community 11 - "LiDARCaptureManager"
Cohesion: 0.08
Nodes (7): LiDARCaptureManager, .configuration, .isNearPointBudget, .isRoomPlanSupported, .pointBudgetRatio, .bottomControls, .captureSettingsSheet

### Community 14 - "OrbitCameraController"
Cohesion: 0.14
Nodes (4): ScanThumbnailRenderer, OrbitCameraController, .eyePosition, .viewMatrix

### Community 15 - "BackgroundDepthProcessor"
Cohesion: 0.16
Nodes (4): BackgroundDepthProcessor, IngestFrameStats, MeshAnchorSnapshot, State

### Community 16 - "pages.yml"
Cohesion: 0.08
Nodes (25): concurrency, cancel-in-progress, group, environment, runs-on, steps, name, url (+17 more)

### Community 17 - "base"
Cohesion: 0.08
Nodes (26): ASSETCATALOG_COMPILER_APPICON_NAME, ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME, BUNDLE_LOADER, CODE_SIGN_STYLE, CURRENT_PROJECT_VERSION, DEVELOPMENT_TEAM, ENABLE_PREVIEWS, GENERATE_INFOPLIST_FILE (+18 more)

### Community 18 - "LiveCaptureView"
Cohesion: 0.14
Nodes (7): CapturedScanPayload, LiveCaptureView, .alertBanners, .body, .isARLockedOverlay, .liveToolButtons, .saveFieldCaptureSheet

### Community 19 - "simd"
Cohesion: 0.22
Nodes (5): CoreGraphics, Foundation, PointCloudScanner, simd, XCTest

### Community 20 - "Sendable"
Cohesion: 0.19
Nodes (14): ScanUploadPackage, UploadArtifactManifest, UploadDestinationConfig, UploadDestinationMode, backgroundHTTP, httpMultipart, .id, mockLocal (+6 more)

### Community 21 - "View"
Cohesion: 0.15
Nodes (11): BIMElementInspectorSheet, .apsReadinessSection, .body, .customParametersSection, .disciplineSection, .isGroup, .isWall, .mepSection (+3 more)

### Community 22 - "PointColorMode"
Cohesion: 0.10
Nodes (18): Metal, MetalKit, MeshDisplayMode, hidden, .id, shaded, textured, wireframe (+10 more)

### Community 24 - "ActivityReport"
Cohesion: 0.16
Nodes (12): ActivityReport, ActivityReportMetric, ActivityReportOutcome, attention, completed, noChange, ActivityReportSheet, .body (+4 more)

### Community 25 - "CoordinateSystemSheet"
Cohesion: 0.12
Nodes (10): Informative / Read-Only Elements, Interactive Controls, Tab 2 — `Datum` (`⌘2`), CoordinateSystemSheet, .body, .controlPointsSection, .crsDefinitionSection, .lmvMatrixSection (+2 more)

### Community 26 - ".body"
Cohesion: 0.11
Nodes (9): Informative / Read-Only Elements, Interactive Controls, Screen 1 — Scan Library, PointCloudScannerApp, .body, RootNavigationView, .body, ScanRowView (+1 more)

### Community 27 - "ScanUploadPipeline.swift"
Cohesion: 0.17
Nodes (9): CryptoKit, BackgroundFileUploadTransport, HTTPMultipartUploadTransport, MockUploadTransport, MultipartFileBuilder, UploadJob, UploadQueueManager, .activeCount (+1 more)

### Community 28 - "PosedKeyframeGallerySheet"
Cohesion: 0.10
Nodes (15): 5. `PosedKeyframeGallerySheet` (Upright Field Photos), AEC Field Reality Capture — Screen-by-Screen Operational UI Outline, Companion Architecture & Governance Documentation, Navigation Map (Workflow-Ordered), Screen 1: Jobsite Captures (`RootNavigationView`), Screen 2: Live Capture (`LiveCaptureView`), Screen 3: 3D Scan Viewer (`ScanViewerView` + 5 Modular Tab Views), Screen 4: Supporting Sheets (+7 more)

### Community 29 - "Capture & Hardware"
Cohesion: 0.11
Nodes (18): 10. How do I enforce my firm's or client's Revit IFC parameters in the field?, 11. Why does QA show some elements as "Occluded" instead of "Missing"?, 12. How do I import a 2D Metric Orthophoto into Revit, AutoCAD, or Civil 3D at true 1:1 scale?, 13. Does the Help System work offline on a jobsite?, 1. Which iPhones and iPads can run live LiDAR scanning?, 2. What can I do on an iPad mini or standard iPad without LiDAR?, 3. Why did Live Capture show a "Low Light (Untextured)" warning?, 4. What is the ideal scanning distance? (+10 more)

### Community 31 - ".unifiedBIMObjectList"
Cohesion: 0.23
Nodes (3): .planarSelectionControls, .viewportCanvas, .verifyPreviewControls

### Community 34 - "XCTestCase"
Cohesion: 0.12
Nodes (5): BIMBulkEditAndReadinessTests, Phase2And3Tests, Phase5And6Tests, PhaseBStructuralAndOpeningsTests, PhaseCMEPAndFieldCaptureTests

### Community 35 - "UploadQueueSheetView"
Cohesion: 0.14
Nodes (11): Informative / Read-Only Elements, Interactive Controls, Tab 5 — `Deliver` (`⌘5`), 1. `BIMElementInspectorSheet` (Single Element Authoring), 2. `BulkBIMElementInspectorSheet` (Revit-Style `<Varies>` Multi-Edit), 3. `CoordinateSystemSheet` (OGC WKT2 & Helmert Registration), 4. `IFCSchemaTemplateSheet` (Contracted IFC Schema Normalizer), 6. `UploadQueueSheetView` (Background Transfer Manager) (+3 more)

### Community 37 - "Field Reality Capture — Architecture Blueprint"
Cohesion: 0.14
Nodes (12): 1. Two-Unit Workspace Layout, 2. End-to-End Data Flow, 3. Viewer Tab Responsibilities & Landing Logic, 4. `.pcscan` On-Disk Bundle Contract, 5. Governance & Concurrency Boundaries, Field Reality Capture — Architecture Blueprint, LineVertex, color (+4 more)

### Community 38 - "SwiftUI"
Cohesion: 0.17
Nodes (3): SwiftUI, UIKit, UniformTypeIdentifiers

### Community 39 - "Shaders.metal"
Cohesion: 0.24
Nodes (9): deviationColor(), heatmapColor(), lineFragmentShader(), LineOut, color, lineVertexShader(), meshVertexShader(), pointVertexShader() (+1 more)

### Community 42 - "UploadJobStatus"
Cohesion: 0.15
Nodes (11): RangeCoachingZone, far, .label, optimal, tooClose, unknown, UploadJobStatus, completed (+3 more)

### Community 43 - "IFCSchemaTemplateSheet"
Cohesion: 0.28
Nodes (4): IFCSchemaTemplateEditorView, .body, IFCSchemaTemplateSheet, .body

### Community 44 - "MeshOut"
Cohesion: 0.18
Nodes (8): meshFragmentShader(), MeshOut, color, normal, uv, pointFragmentShader(), PointOut, color

### Community 45 - "PointUniforms"
Cohesion: 0.17
Nodes (12): PointUniforms, colorMode, cropEnabled, cropMax, cropMin, hasDeviationBuffer, hasFlagsBuffer, maxElevation (+4 more)

### Community 47 - "LiDARCaptureManager.swift"
Cohesion: 0.20
Nodes (7): ARKit, AVFoundation, CoreImage, Observation, os, RoomPlan, SceneKit

### Community 50 - "build_help_index.py"
Cohesion: 0.31
Nodes (3): extract_elements(), main(), parse_frontmatter()

### Community 51 - "SemanticClass"
Cohesion: 0.20
Nodes (7): RealityGeometryCore, RealityGeometryIFC, RealityGeometryMedia, .identitySection, .allPreviewItemsReadyForSignOff, SemanticClass, .swiftUIColor

### Community 52 - "Tab 4 — `Verify` (`⌘4`)"
Cohesion: 0.22
Nodes (8): Informative / Read-Only Elements, Interactive Controls, Interactive Controls, Interactive Controls, Sub-Mode 1: `Preview`, Sub-Mode 2: `Measure`, Sub-Mode 3: `QA / LOA` (Exact Point-to-Triangle Accuracy & Coverage), Tab 4 — `Verify` (`⌘4`)

### Community 53 - "PointCloudScannerTests"
Cohesion: 0.22
Nodes (9): target, sources, dependencies, platform, settings, sources, type, path (+1 more)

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

### Community 77 - "Screen 2 — Live Capture"
Cohesion: 0.50
Nodes (3): Informative / Read-Only Elements, Interactive Controls, Screen 2 — Live Capture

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

## Knowledge Gaps
- **155 isolated node(s):** `RealityGeometryIFC`, `RealityGeometryMedia`, `SceneKit`, `ingest`, `skipVelocityTooFast` (+150 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 535 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **36 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `ScanLibraryViewModel` connect `ScanLibraryViewModel` to `ScanBundleStore`, `ScanViewerView`, `.saveGroups`, `.saveCapturedScan`, `.body`, `ScanUploadPipeline.swift`, `.unifiedBIMObjectList`, `.selectScan`, `IFCSchemaTemplateSheet`, `LiDARCaptureManager.swift`, `.body`, `.handleViewportTap`?**
  _High betweenness centrality (0.138) - this node is a cross-community bridge._
- **Are the 3 inferred relationships involving `ScanViewerView` (e.g. with `Interactive Controls` and `Screen 3: 3D Scan Viewer (`ScanViewerView` + 5 Modular Tab Views)`) actually correct?**
  _`ScanViewerView` has 3 INFERRED edges - model-reasoned connections that need verification._
- **What connects `RealityGeometryIFC`, `RealityGeometryMedia`, `SceneKit` to the rest of the system?**
  _155 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `ScanLibraryViewModel` be split into smaller, more focused modules?**
  _Cohesion score 0.05536723163841808 - nodes in this community are weakly interconnected._
- **Why does `ScanViewerView` connect `ScanViewerView` to `ScanLibraryViewModel`, `Identifiable`, `.saveGroups`, `View`, `PointColorMode`, `ActivityReport`, `.body`, `PosedKeyframeGallerySheet`, `.unifiedBIMObjectList`, `String`, `SwiftUI`, `.planarModelInspector`, `SemanticClass`, `.body`, `.writeOrthoArtifacts`, `.handleViewportTap`, `.qaMetricRow`?**
  _High betweenness centrality (0.134) - this node is a cross-community bridge._
- **Are the 7 inferred relationships involving `ScanLibraryViewModel` (e.g. with `PointCloudScannerApp` and `.body`) actually correct?**
  _`ScanLibraryViewModel` has 7 INFERRED edges - model-reasoned connections that need verification._
- **Should `BulkBIMElementInspectorSheet` be split into smaller, more focused modules?**
  _Cohesion score 0.08244680851063829 - nodes in this community are weakly interconnected._