# Graph Report - PointCloudScanner  (2026-12-31)

## Corpus Check
- 92 files · ~112,933 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 11 file(s) not represented in the graph (top: .bin 4, (none) 3, .wkt2 1)

## Summary
- 1506 nodes · 3121 edges · 94 communities (53 shown, 41 thin omitted)
- Extraction: 90% EXTRACTED · 10% INFERRED · 0% AMBIGUOUS · INFERRED: 326 edges (avg confidence: 0.86)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `0d55c3cd`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- ScanLibraryViewModel
- BulkBIMElementInspectorSheet
- SBOM.cdx.json
- UUID
- RoomPlanHybridBridge
- Identifiable
- CaptureFrameFilters
- PointCloudRenderer
- ScanViewerView
- LiDARCaptureManager
- MetalPointCloudView
- OrbitCameraController
- State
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
- .recomputeStructuralTopology
- PosedKeyframeGallerySheet
- Capture & Hardware
- LineVertex
- .unifiedBIMObjectList
- BackgroundDepthProcessor
- XCTestCase
- UploadQueueSheetView
- Field Reality Capture — Architecture Blueprint
- SwiftUI
- Shaders.metal
- URL
- ScanBundleStore
- IFCSchemaTemplateSheet
- MeshOut
- PointUniforms
- .planarModelInspector
- LiDARCaptureManager.swift
- SpatialRelationshipEngineTests
- SemanticClass
- Tab 4 — `Verify` (`⌘4`)
- PointCloudScannerTests
- .body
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
- IFCBIMWallSelectionTests
- IFCTemplateAndIndustrialImportTests
- ScanRowView
- UnifiedRealityCaptureTests
- Phase1CoreTests
- SceneTopologyGraphTests
- SpatialAutoClassifierTests
- WKT2SpatialReferenceTests
- .toggleTorch
- Screen 3 — 3D Viewport & HUD
- Tab 1 — `Hygiene` (`⌘1`)
- capture_help_screenshots.sh
- .swiftlint.yml
- generate_sbom.sh
- 10-glossary-and-standards.md
- Screen 4 — Supporting Modal Sheets
- BIMBulkEditAndReadinessTests
- Interactive Controls
- Interactive Controls

## God Nodes (most connected - your core abstractions)
1. `ScanViewerView` - 115 edges
2. `ScanLibraryViewModel` - 113 edges
3. `ScanBundleStore` - 95 edges
4. `PointCloudRenderer` - 71 edges
5. `LiDARCaptureManager` - 61 edges
6. `MetalPointCloudView` - 45 edges
7. `BulkBIMElementInspectorSheet` - 44 edges
8. `BIMElementInspectorSheet` - 32 edges
9. `ScanUploadManifest` - 31 edges
10. `base` - 28 edges

## Surprising Connections (you probably didn't know these)
- `4. What is the ideal scanning distance?` --references--> `LiveCaptureView`  [INFERRED]
  docs/help/11-faq.md → Sources/UI/Capture/LiveCaptureView.swift
- `B.6 1-Tap Submap Loop-Closure ICP Stitch & Live Coaching HUD` --references--> `LiveCaptureView`  [INFERRED]
  docs/SCAN_CAPTURE_AND_HYGIENE_SPEC.md → Sources/UI/Capture/LiveCaptureView.swift
- `Screen 2: Live Capture (`LiveCaptureView`)` --references--> `LiveCaptureView`  [INFERRED]
  docs/UI_OPERATIONAL_OUTLINE.md → Sources/UI/Capture/LiveCaptureView.swift
- `2. `BulkBIMElementInspectorSheet` (Revit-Style `<Varies>` Multi-Edit)` --references--> `BulkBIMElementInspectorSheet`  [INFERRED]
  docs/help/09-supporting-sheets.md → Sources/UI/Viewer/BulkBIMElementInspectorSheet.swift
- `Tab 3: `Model` (`⌘3` — `ScanViewerView+ModelTab.swift`)` --references--> `BulkBIMElementInspectorSheet`  [INFERRED]
  docs/UI_OPERATIONAL_OUTLINE.md → Sources/UI/Viewer/BulkBIMElementInspectorSheet.swift

## Import Cycles
- None detected.

## Communities (94 total, 41 thin omitted)

### Community 0 - "ScanLibraryViewModel"
Cohesion: 0.05
Nodes (6): ScanLibraryViewModel, .activeIFCTemplate, .bimReadinessSummary, .selectedGroup, .selectedGroupID, .selectedScan

### Community 1 - "BulkBIMElementInspectorSheet"
Cohesion: 0.10
Nodes (15): BulkBIMElementInspectorSheet, .aggregatedMissingCounts, .body, .commonSection, .mepItems, .mepSectionContent, .openingItems, .openingSectionContent (+7 more)

### Community 2 - "SBOM.cdx.json"
Cohesion: 0.04
Nodes (41): A.1 First-Party Internal Swift Package (`RealityGeometryKernel`), A.2 Runtime Dependencies (Apple First-Party OS Frameworks), A.3 Build & Quality Toolchain (Development Only — Not Shipped in App Binary), Appendix A: Software Bill of Materials (SBOM), bomFormat, bom-ref, description, name (+33 more)

### Community 3 - "UUID"
Cohesion: 0.15
Nodes (5): ScanStorageError, corruptedPointBuffer, .errorDescription, invalidBinaryHeader, scanNotFound

### Community 4 - "RoomPlanHybridBridge"
Cohesion: 0.05
Nodes (8): Informative / Read-Only Elements, Interactive Controls, Screen 2 — Live Capture, ARCameraBackgroundView, Coordinator, RoomPlanHybridBridge, .arSession, .isSupported

### Community 5 - "Identifiable"
Cohesion: 0.06
Nodes (40): CaptureSessionMode, .id, lidarCloud, roomPlanPass, FieldHelpSheetView, .body, .filteredElements, .filteredPages (+32 more)

### Community 7 - "CaptureFrameFilters"
Cohesion: 0.09
Nodes (15): CaptureFrameFilters, DepthNormalSample, PoseGateDecision, ingest, skipPoseUnchanged, skipVelocityTooFast, PoseMotionSample, RangeCoachingZone (+7 more)

### Community 9 - "ScanViewerView"
Cohesion: 0.06
Nodes (15): .selectedWallGroupForOrtho, .hygieneMeshConditioningCard, .mepSummarySections, ScanViewerView, .activeAutoClassifyPreviewIndices, .activeCropBox, .inspectorSidebar, .iPadKeyboardShortcuts (+7 more)

### Community 11 - "LiDARCaptureManager"
Cohesion: 0.10
Nodes (7): LiDARCaptureManager, .activeDisplaySession, .isNearPointBudget, .isRoomPlanSupported, .pointBudgetRatio, .bottomControls, .captureSettingsSheet

### Community 14 - "OrbitCameraController"
Cohesion: 0.13
Nodes (4): ScanThumbnailRenderer, OrbitCameraController, .eyePosition, .viewMatrix

### Community 15 - "State"
Cohesion: 0.20
Nodes (3): MeshAnchorSnapshot, State, CaptureTelemetrySnapshot

### Community 16 - "pages.yml"
Cohesion: 0.06
Nodes (30): concurrency, cancel-in-progress, group, environment, runs-on, steps, name, url (+22 more)

### Community 17 - "base"
Cohesion: 0.08
Nodes (26): ASSETCATALOG_COMPILER_APPICON_NAME, ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME, BUNDLE_LOADER, CODE_SIGN_STYLE, CURRENT_PROJECT_VERSION, DEVELOPMENT_TEAM, ENABLE_PREVIEWS, GENERATE_INFOPLIST_FILE (+18 more)

### Community 18 - "LiveCaptureView"
Cohesion: 0.18
Nodes (5): CapturedScanPayload, LiveCaptureView, .body, .isARLockedOverlay, .saveFieldCaptureSheet

### Community 19 - "simd"
Cohesion: 0.22
Nodes (5): CoreGraphics, Foundation, PointCloudScanner, simd, XCTest

### Community 20 - "Sendable"
Cohesion: 0.05
Nodes (32): CryptoKit, BackgroundFileUploadTransport, BackgroundUploadSessionDelegate, HTTPMultipartUploadTransport, MockUploadTransport, MultipartFileBuilder, ScanUploadManifest, ScanUploadPackage (+24 more)

### Community 21 - "View"
Cohesion: 0.08
Nodes (20): Informative / Read-Only Elements, Interactive Controls, Interactive Controls, Interactive Controls, Sub-Mode 1: `Select / Edit` (Curation, Phase E Snaps & Bulk Authoring), Sub-Mode 2: `Create New` (Manual Precision Authoring), Sub-Mode 3: `Auto-Classify` (6-Stage Deterministic Solver), Tab 3 — `Model` (`⌘3`) (+12 more)

### Community 22 - "PointColorMode"
Cohesion: 0.10
Nodes (17): Metal, MeshDisplayMode, hidden, .id, shaded, textured, wireframe, MeshUniforms (+9 more)

### Community 24 - "ActivityReport"
Cohesion: 0.17
Nodes (14): ActivityReport, ActivityReportMetric, ActivityReportOutcome, attention, completed, noChange, ActivityReportSheet, .body (+6 more)

### Community 25 - "CoordinateSystemSheet"
Cohesion: 0.16
Nodes (7): CoordinateSystemSheet, .body, .controlPointsSection, .crsDefinitionSection, .lmvMatrixSection, .mapConversionSection, .validation

### Community 26 - ".body"
Cohesion: 0.20
Nodes (4): PointCloudScannerApp, .body, RootNavigationView, .body

### Community 28 - "PosedKeyframeGallerySheet"
Cohesion: 0.17
Nodes (12): AEC Field Reality Capture — Screen-by-Screen Operational UI Outline, Companion Architecture & Governance Documentation, Navigation Map (Workflow-Ordered), Screen 1: Jobsite Captures (`RootNavigationView`), Screen 2: Live Capture (`LiveCaptureView`), Screen 3: 3D Scan Viewer (`ScanViewerView` + 5 Modular Tab Views), Screen 4: Supporting Sheets, Tab 1: `Hygiene` (`⌘1` — `ScanViewerView+HygieneTab.swift`) (+4 more)

### Community 29 - "Capture & Hardware"
Cohesion: 0.11
Nodes (18): 10. How do I enforce my firm's or client's Revit IFC parameters in the field?, 11. Why does QA show some elements as "Occluded" instead of "Missing"?, 12. How do I import a 2D Metric Orthophoto into Revit, AutoCAD, or Civil 3D at true 1:1 scale?, 13. Does the Help System work offline on a jobsite?, 1. Which iPhones and iPads can run live LiDAR scanning?, 2. What can I do on an iPad mini or standard iPad without LiDAR?, 3. Why did Live Capture show a "Low Light (Untextured)" warning?, 4. What is the ideal scanning distance? (+10 more)

### Community 31 - ".unifiedBIMObjectList"
Cohesion: 0.23
Nodes (3): .planarSelectionControls, .viewportCanvas, .verifyPreviewControls

### Community 33 - "BackgroundDepthProcessor"
Cohesion: 0.18
Nodes (3): BackgroundDepthProcessor, IngestFrameStats, .configuration

### Community 34 - "XCTestCase"
Cohesion: 0.09
Nodes (6): BIMFilterAndCurationTests, Phase2And3Tests, Phase5And6Tests, PhaseBStructuralAndOpeningsTests, PhaseCMEPAndFieldCaptureTests, QAQCPressureTests

### Community 35 - "UploadQueueSheetView"
Cohesion: 0.22
Nodes (6): Informative / Read-Only Elements, Interactive Controls, Tab 5 — `Deliver` (`⌘5`), 6. `UploadQueueSheetView` (Background Transfer Manager), UploadQueueSheetView, .body

### Community 37 - "Field Reality Capture — Architecture Blueprint"
Cohesion: 0.14
Nodes (12): 1. Two-Unit Workspace Layout, 2. End-to-End Data Flow, 3. Viewer Tab Responsibilities & Landing Logic, 4. `.pcscan` On-Disk Bundle Contract, 5. Governance & Concurrency Boundaries, Field Reality Capture — Architecture Blueprint, LineVertex, color (+4 more)

### Community 38 - "SwiftUI"
Cohesion: 0.18
Nodes (3): MetalKit, SwiftUI, UIKit

### Community 39 - "Shaders.metal"
Cohesion: 0.24
Nodes (9): deviationColor(), heatmapColor(), lineFragmentShader(), LineOut, color, lineVertexShader(), meshVertexShader(), pointVertexShader() (+1 more)

### Community 43 - "IFCSchemaTemplateSheet"
Cohesion: 0.33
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

### Community 51 - "SemanticClass"
Cohesion: 0.14
Nodes (7): RealityGeometryCore, RealityGeometryIFC, RealityGeometryMedia, .identitySection, .allPreviewItemsReadyForSignOff, SemanticClass, .swiftUIColor

### Community 52 - "Tab 4 — `Verify` (`⌘4`)"
Cohesion: 0.22
Nodes (8): Informative / Read-Only Elements, Interactive Controls, Interactive Controls, Interactive Controls, Sub-Mode 1: `Preview`, Sub-Mode 2: `Measure`, Sub-Mode 3: `QA / LOA` (Exact Point-to-Triangle Accuracy & Coverage), Tab 4 — `Verify` (`⌘4`)

### Community 53 - "PointCloudScannerTests"
Cohesion: 0.22
Nodes (9): target, sources, dependencies, platform, settings, sources, type, path (+1 more)

### Community 54 - ".body"
Cohesion: 0.12
Nodes (4): 5. `PosedKeyframeGallerySheet` (Upright Field Photos), PosedKeyframeGallerySheet, .body, .body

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

### Community 71 - "ScanRowView"
Cohesion: 0.25
Nodes (3): ScanRowView, .body, UniformTypeIdentifiers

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

### Community 88 - "Screen 4 — Supporting Modal Sheets"
Cohesion: 0.33
Nodes (5): 1. `BIMElementInspectorSheet` (Single Element Authoring), 2. `BulkBIMElementInspectorSheet` (Revit-Style `<Varies>` Multi-Edit), 3. `CoordinateSystemSheet` (OGC WKT2 & Helmert Registration), 4. `IFCSchemaTemplateSheet` (Contracted IFC Schema Normalizer), Screen 4 — Supporting Modal Sheets

### Community 90 - "Interactive Controls"
Cohesion: 0.50
Nodes (3): Informative / Read-Only Elements, Interactive Controls, Screen 1 — Scan Library

### Community 91 - "Interactive Controls"
Cohesion: 0.50
Nodes (3): Informative / Read-Only Elements, Interactive Controls, Tab 2 — `Datum` (`⌘2`)

## Knowledge Gaps
- **159 isolated node(s):** `SceneKit`, `AVFoundation`, `CoreImage`, `lidarCloud`, `roomPlanPass` (+154 more)
  These have ≤1 connection - possible missing edges or undocumented components. (Counts symbols only; 568 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **41 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `ScanLibraryViewModel` connect `ScanLibraryViewModel` to `ScanViewerView`, `.saveNewScan`, `simd`, `Sendable`, `.body`, `.recomputeStructuralTopology`, `.unifiedBIMObjectList`, `.selectScan`, `ScanBundleStore`, `.replaceMetadata`, `IFCSchemaTemplateSheet`, `LiDARCaptureManager.swift`, `.hostedOpeningArea`, `SemanticClass`, `.body`, `.updateSpatialReference`, `.applyIFCTemplate`, `.classifySelection`?**
  _High betweenness centrality (0.189) - this node is a cross-community bridge._
- **Are the 3 inferred relationships involving `ScanViewerView` (e.g. with `Interactive Controls` and `Screen 3: 3D Scan Viewer (`ScanViewerView` + 5 Modular Tab Views)`) actually correct?**
  _`ScanViewerView` has 3 INFERRED edges - model-reasoned connections that need verification._
- **What connects `SceneKit`, `AVFoundation`, `CoreImage` to the rest of the system?**
  _159 weakly-connected nodes found - possible documentation gaps or missing edges._
- **Should `ScanLibraryViewModel` be split into smaller, more focused modules?**
  _Cohesion score 0.05263157894736842 - nodes in this community are weakly interconnected._
- **Why does `ScanViewerView` connect `ScanViewerView` to `ScanLibraryViewModel`, `Identifiable`, `PointColorMode`, `ActivityReport`, `.body`, `.recomputeStructuralTopology`, `PosedKeyframeGallerySheet`, `.unifiedBIMObjectList`, `String`, `SwiftUI`, `.planarModelInspector`, `.hostedOpeningArea`, `SemanticClass`, `.body`, `.writeOrthoArtifacts`, `.qaMetricRow`, `Interactive Controls`?**
  _High betweenness centrality (0.173) - this node is a cross-community bridge._
- **Are the 7 inferred relationships involving `ScanLibraryViewModel` (e.g. with `PointCloudScannerApp` and `.body`) actually correct?**
  _`ScanLibraryViewModel` has 7 INFERRED edges - model-reasoned connections that need verification._
- **Should `BulkBIMElementInspectorSheet` be split into smaller, more focused modules?**
  _Cohesion score 0.09745293466223699 - nodes in this community are weakly interconnected._