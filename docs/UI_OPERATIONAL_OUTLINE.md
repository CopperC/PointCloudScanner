# AEC Field Reality Capture — Screen-by-Screen Operational UI Outline

This document inventories every screen, navigation path, workflow tab, interactive control, gesture, and system sheet in **Field Reality Capture** (`PointCloudScanner`, v1.0) across **iPhone (iOS)** and **iPad (iPadOS)**, powered by the standalone local Swift Package **`RealityGeometryKernel`**.

---

## Companion Architecture & Governance Documentation

- [Product Charter](PRODUCT_CHARTER.md) — Mission, AEC personas, standards policy, and hardware tier strategy.
- [Architecture Blueprint](ARCHITECTURE_BLUEPRINT.md) — `RealityGeometryKernel` + `PointCloudScanner` workspace layout, `.pcscan` bundle format, and concurrency/SBOM boundaries.
- [Scan Capture & Hygiene Spec](SCAN_CAPTURE_AND_HYGIENE_SPEC.md) — Live LiDAR/RGB pipeline, immutable `raw_points.bin` rule, and Phase B physics upgrades.
- [Geometry & BIM Engine Spec](../../RealityGeometryKernel/docs/GEOMETRY_AND_BIM_ENGINE_SPEC.md) — Kernel module map, ISO 10303-21 unification, and MIT clean-room `geomapi` roadmap.
- [Appendix A — SBOM](appendices/SBOM_APPENDIX.md) — Unified CycloneDX 1.5 & SPDX 2.3 inventory covering both `PointCloudScanner` and `RealityGeometryKernel`.

---

## Navigation Map (Workflow-Ordered)

```text
RootNavigationView (NavigationSplitView)
├── Sidebar / Root List: Jobsite Captures ("Field Reality Capture")
│   ├── Primary Card: "New Field Capture" ──▶ LiveCaptureView (Full-Screen Cover)
│   │   ├── Capture Settings Sheet ("Capture Settings")
│   │   └── Save Field Capture Sheet (Project, Level, Zone, Trade, Notes, Quality QA)
│   ├── Toolbar Leading: Upload Queue Button ──▶ UploadQueueSheetView (Sheet)
│   ├── Toolbar Trailing: Global Units Toggle ("ft/in" | "m")
│   ├── Toolbar Trailing: IFC Schema Templates Button ──▶ IFCSchemaTemplateSheet
│   ├── Toolbar Trailing (+): Add Menu (Live Scan / Import PLY/XYZ/CSV/LAS/E57/PTS/RCP / Demo & QA/QC Suites)
│   └── Jobsite Captures List ──▶ ScanViewerView
│       ├── 3D Metal Interactive Viewport
│       │   ├── Top HUD: Point Count & Dimensions • CRS Pill • Posed Photos • Quick 3D Ruler Toggle • Fit Camera
│       │   ├── Selected BIM Element Pill (Quick IFC Data / Edit IFC)
│       │   └── Sheets: CoordinateSystemSheet • PosedKeyframeGallerySheet • BIMElementInspectorSheet • BulkBIMElementInspectorSheet
│       └── Adaptive Workflow Inspector (Context-Aware Landing: Hygiene for raw scans, Verify for modeled scans)
│           ├── ⌘1 Tab 1: Hygiene  — Quality Scorecard, Mesh/UV Bake, Vision Tags, Auto-Cleanup, Crop, Reset Raw
│           ├── ⌘2 Tab 2: Datum    — OGC WKT2 CRS, True North, IfcMapConversion, Control Points, Phase C Ref IFC ICP
│           ├── ⌘3 Tab 3: Model    — Select/Edit (Filter, Curation, Bulk Edit) | Create New (3/5/7-pt, MEP) | Auto-Classify
│           ├── ⌘4 Tab 4: Verify   — Preview (IFC+Cloud | IFC | Mesh | Cloud) | Measure | QA/LOA (Phase C USIBD LOA 10-50)
│           └── ⌘5 Tab 5: Deliver  — 10 Pure-Swift Exports, Phase D Orthos (.tfw), Forma Upload Package (v1.6)
```

---

## Screen 1: Jobsite Captures (`RootNavigationView`)

**Source:** `Sources/UI/Library/RootNavigationView.swift`  
Provides New Field Capture card, Upload Queue badge, Global Units toggle (`ft/in` / `m`), IFC Schema Templates library, industrial point cloud imports (`.las`, `.e57`, `.pts`, `.rcp`, `.ply`, `.xyz`, `.csv`), synthetic demo & noisy QA/QC floorplate suites, and swipe-to-delete `.pcscan` rows.

---

## Screen 2: Live Capture (`LiveCaptureView`)

**Source:** `Sources/UI/Capture/LiveCaptureView.swift`  
Simultaneous ARKit Wide (`1×`) RGB + LiDAR depth + `.meshWithClassification` + `RoomPlan` hybrid bridge (device), with torch, coverage mesh, AR/3D Map toggle, AEC profiles (`MEP 1cm`, `Room 2cm`, `Large 4cm`), low-light untextured warning, velocity/flying-pixel gates, `ARAnchor` submaps, free-space ray carving, posed 12 MP keyframes, and `ARWorldMap` save & resume.

---

## Screen 3: 3D Scan Viewer (`ScanViewerView` + 5 Modular Tab Views)

**Sources:** `Sources/UI/Viewer/ScanViewerView.swift` + `ScanViewerView+{Hygiene,Datum,Model,Verify,Deliver}Tab.swift`

- **Context-Aware Default Landing:** Opens **`Hygiene`** when a scan has `0` classified IFC objects (fresh capture/import) and **`Verify`** when `>= 1` IFC object already exists.
- **1-Tap Quick 3D Ruler Toggle:** Yellow ruler button in the top-right 3D HUD allows point-to-point measuring from any tab without switching context.
- **Keyboard Shortcuts (iPad):** `⌘1` Hygiene, `⌘2` Datum, `⌘3` Model, `⌘4` Verify, `⌘5` Deliver, `⌘F` Fit, `⌘T` IFC Templates, `⌘I` Toggle Inspector Sidebar.

### Tab 1: `Hygiene` (`⌘1` — `ScanViewerView+HygieneTab.swift`)
- **Capture Quality Scorecard:** Profile, RGB/Mesh eligibility, filtered flying pixels, ray-carved/loop-closure counts, and `ARWorldMap` **Resume** trigger. *(Phase B adds 1-tap Submap Loop-Closure ICP Stitch with Before/After wall RMS.)*
- **Mesh & Visual Conditioning:** One-tap **View Mesh**, **Bake UV** (`mesh_texture.jpg`), and **Vision Tags** (`VisionPriorAnalyzer`).
- **Survey-Fidelity Integrity Auto-Cleanup:** Strips ghosts and isolated speckle while protecting thin pipes/conduits/edges and classified points (**0 raw XYZ coordinates altered**).
- **3D Crop Box, Confidence & Statistical Outlier Filters:** With `Apply Edits` and `Reset Raw` (restoring immutable `raw_points.bin`).

### Tab 2: `Datum` (`⌘2` — `ScanViewerView+DatumTab.swift`)
- **OGC WKT2 CRS Card:** Live `ENGCRS`/`EPSG` badge, `LoGeoRef` level, `WKT2 Valid` indicator, True North azimuth, `IfcMapConversion` offsets, scale, and **Configure CRS & Datum** sheet button.
- **Survey Control Points Card:** Control point count, Helmert 3D RMS residual (`mm`), and **Pick Control Point in 3D** trigger.
- **3D Reference IFC & Auto-Alignment Card (Phase C):** Unified `.ifc` import extracting schema rules + 3D geometry (`IfcLocalPlacement`, `IfcExtrudedAreaSolid`, `IfcFacetedBrep`, `IfcTriangulatedFaceSet`), 1-tap PCA + Point-to-Plane ICP auto-alignment, and shortcut to **IFC Schema Templates**.

### Tab 3: `Model` (`⌘3` — `ScanViewerView+ModelTab.swift`)
- Preserves the full **Relate / Authoring** workflow: **`Select / Edit`** (multi-facet `BIMFilterEngine`, non-destructive scope curation keeping 100% of raw points, multi-select + Revit-style `<Varies>` `BulkBIMElementInspectorSheet`, missing-data hints, manual `BIM Data Ready` sign-off), **`Create New`** (3/5/7-pt conditioned planar selection with open-edge limits & `+Normal` wall extrusion, Pipe/Conduit cylinder fit, Rectangular Duct fit, Wall Opening detection), and **`Auto-Classify`** (6-stage deterministic `SpatialAutoClassifier` fusing `SceneTopologyGraph` + Neural Priors with strict IFC4 nomenclature).

### Tab 4: `Verify` (`⌘4` — `ScanViewerView+VerifyTab.swift`)
- **Sub-mode Picker:** **`Preview` | `Measure` | `QA / LOA`**.
  - **`Preview`:** `IFC + Cloud | IFC Preview | Mesh | Cloud`, Mesh shading (`Shaded | Textured | Wireframe`), Neural Prior badges, APS Automation Readiness summary (`IFC`, `Ready`, `Infill`), selected read-only IFC element card (`Edit` jumps to `Model`), unified IFC list, and collapsible `Point Cloud Display` (Shading, Point Size, Confidence, Floor Grid, Holistic Topology Edges).
  - **`Measure`:** Global-synced `m` / `ft/in` measurement list, cancel pending point, delete.
  - **`QA / LOA`:** Live BIM element & APS readiness counts, Capture Integrity attestation, **USIBD LOA 10–50** grading + Occlusion-Aware PoC + `Pset_ScanToBIMAccuracy` IFC4 export, CSV report share, and **Deviation Heatmap** Metal shading toggle (green/yellow/amber/red).

### Tab 5: `Deliver` (`⌘5` — `ScanViewerView+DeliverTab.swift`)
- Single-file export + `ShareLink` with SHA-256 verification for all **10 pure-Swift formats** (`PLY` Binary/ASCII, `LAS 1.4` VLR 2112, `E57`, `USDZ`, `OBJ+MTL`, `XYZ`, `CSV`, **`IFC4` `.ifc`**, **`STEP AP242` `.stp`**), **True-Scale 2D Metric Orthophotos** (`5/10/20 mm/px` floor-plan cut & wall elevation `.png` + `.pgw`/`.tfw` + `.wkt2` + projected IFC wall linework), and **Package & Upload to Next Stage** (`manifest.json` v1.6).

---

## Screen 4: Supporting Sheets

- **`BIMElementInspectorSheet`** — Full IFC4/Revit/APS element authoring, `Pset_WallCommon`, `Qto_WallBaseQuantities`, custom Shared Parameters.
- **`BulkBIMElementInspectorSheet`** — Revit-style multi-selection bulk editor with `<Varies>` pickers and discipline sections.
- **`CoordinateSystemSheet`** — Full WKT2 editor, EPSG presets, `IfcMapConversion`, True North, and Helmert control-point solver.
- **`IFCSchemaTemplateSheet`** — Contracted Revit/3rd-party `.ifc` schema template manager.
- **`PosedKeyframeGallerySheet`** — High-res posed field photos with camera pose metadata.
- **`UploadQueueSheetView`** — Local SHA-256 mock pipeline, background `URLSession`, and custom HTTP multipart uploads.
