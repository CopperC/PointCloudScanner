# Field Reality Capture — Architecture Blueprint

## 1. Two-Unit Workspace Layout

```text
/Users/copperchadwick/Documents/AppDev/
├── RealityGeometryKernel/          # Standalone local Swift Package (Swift 6, zero external deps)
│   ├── Package.swift               # Platforms: .iOS(.v18), .macOS(.v15), .visionOS(.v2)
│   ├── Sources/
│   │   ├── RealityGeometryCore/    # Pure Swift: 01_Models → 06_SyntheticQA
│   │   ├── RealityGeometryIFC/     # ISO 10303-21 IFC4/STEP AP242 + LAS/E57/PLY/USDZ/OBJ/PTS/RCP
│   │   └── RealityGeometryMedia/   # CoreGraphics/ImageIO/Vision: MeshTextureBaker, VisionPriorAnalyzer
│   ├── Tests/                      # < 1s headless macOS `swift test`
│   └── docs/GEOMETRY_AND_BIM_ENGINE_SPEC.md
│
└── PointCloudScanner/              # Thin universal iOS/iPadOS App Shell
    ├── project.yml                 # Links `../RealityGeometryKernel`
    ├── Sources/
    │   ├── App/                    # PointCloudScannerApp, KernelExports (`@_exported import`)
    │   ├── Capture/                # LiDARCaptureManager, CaptureFrameFilters, ARCameraBackgroundView, RoomPlanHybridBridge
    │   ├── Core/Storage/           # ScanBundleStore, ScanThumbnailRenderer (UIKit)
    │   ├── Rendering/              # MetalPointCloudView, PointCloudRenderer, OrbitCameraController, Shaders.metal
    │   ├── Upload/                 # ScanUploadPipeline (background URLSession, manifest v1.6)
    │   └── UI/
    │       ├── Library/            # RootNavigationView, ScanLibraryViewModel
    │       ├── Capture/            # LiveCaptureView
    │       ├── BIM/                # IFCSchemaTemplateSheet
    │       ├── Export/             # UploadQueueSheetView
    │       └── Viewer/             # ScanViewerView + 5 modular workflow tabs:
    │           ├── ScanViewerView+HygieneTab.swift
    │           ├── ScanViewerView+DatumTab.swift
    │           ├── ScanViewerView+ModelTab.swift
    │           ├── ScanViewerView+VerifyTab.swift
    │           ├── ScanViewerView+DeliverTab.swift
    │           ├── PointClassification+SwiftUI.swift
    │           └── Sheets/ (existing inspector/CRS/keyframe sheets)
    ├── Tests/                      # 81 iPadOS Simulator unit tests
    ├── scripts/generate_sbom.sh    # CycloneDX 1.5 + SPDX 2.3 + SBOM_APPENDIX.md
    └── docs/                       # Governance, Charter, Specs, Operational Outline
```

---

## 2. End-to-End Data Flow

```mermaid
flowchart LR
    CAP["Capture\n(ARKit LiDAR + RGB\n+ ARMesh + RoomPlan)"] --> HYG["Tab 1: Hygiene\n(Quality, Auto-Clean,\nCrop, Submap Stitch, Mesh Bake)"]
    HYG --> DAT["Tab 2: Datum\n(OGC WKT2, True North,\nControl Pts, Ref IFC ICP)"]
    DAT --> MOD["Tab 3: Model\n(Topology Graph, 3/5/7-pt,\nMEP, Auto-Classify, Bulk IFC)"]
    MOD --> VER["Tab 4: Verify\n(Preview, Measure, LOA 10-50,\nPoC, APS Readiness)"]
    VER --> DEL["Tab 5: Deliver\n(10 Formats, Orthos .tfw,\nForma Upload Package)"]
```

---

## 3. Viewer Tab Responsibilities & Landing Logic

- **Context-Aware Default Landing:** Opens **`Hygiene`** when a scan has `0` classified IFC objects (fresh raw capture or new import), and opens **`Verify`** when `>= 1` IFC object already exists.
- **1-Tap HUD Ruler Toggle:** Available in the 3D viewport HUD from any tab without interrupting authoring context.
- **Keyboard Shortcuts (iPad):** `⌘1 Hygiene`, `⌘2 Datum`, `⌘3 Model`, `⌘4 Verify`, `⌘5 Deliver`, `⌘F Fit`, `⌘T IFC Templates`, `⌘I Toggle Inspector`.

---

## 4. `.pcscan` On-Disk Bundle Contract

Each capture is stored as an isolated directory bundle (`<UUID>.pcscan/`):
- `metadata.json` — `ScanMetadata` (`jobsite`, `spatialReference`, `captureQuality`, point counts, bounds).
- `raw_points.bin` — Immutable raw `PointVertex` array (**never overwritten** by Hygiene/Cleanup/Stitch).
- `edited_points.bin` — Current conditioned point cloud.
- `labels.bin` / `group_ids.bin` — Per-point `SemanticClass` and group ownership indices.
- `groups.json`, `openings.json`, `mep_runs.json`, `penetrations.json`, `suppressed_penetrations.json`.
- `topology.json` — Cached holistic `SceneTopologyGraph`.
- `mesh.bin` / `mesh_texture.jpg` — Reconstructed `.meshWithClassification` mesh and baked UV atlas.
- `roomplan_priors.json`, `worldmap.arworldmap`, `keyframes/` (`keyframes.json` + posed JPEGs), `thumbnail.png`.

---

## 5. Governance & Concurrency Boundaries

- **Swift 6 Strict Concurrency:** `SWIFT_STRICT_CONCURRENCY: complete` enabled in both `RealityGeometryKernel` and `PointCloudScanner`.
- **Zero Third-Party Runtime Packages:** Enforced by `scripts/generate_sbom.sh` (counts `Package.resolved` pins and marks `RealityGeometryKernel` as `first-party-internal-swiftpm`).
- **Lint & Format Gates:** Identical `.swiftformat` and `.swiftlint.yml` enforced in both repos (`0` violations, `0` warnings).
