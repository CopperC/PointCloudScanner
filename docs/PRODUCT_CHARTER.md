# Field Reality Capture — Product Charter

## 1. Mission & Product Identity

**Field Reality Capture** (`PointCloudScanner`) is a native universal **iPhone (iOS)** and **iPad (iPadOS)** AEC spatial capture and pre-export BIM data authoring platform.

Its purpose is to turn handheld LiDAR/RGB walks into **survey-faithful, georeferenced, IFC4-structured reality assets** ready for direct consumption by **Autodesk Forma Data Management**, **Revit**, **AEC Data Model**, **Civil 3D**, **Fusion**, and **Inventor** — eliminating days of manual office cleanup and rework.

---

## 2. Target AEC Field Personas

| Persona | Primary Field Job | Key Tabs Used |
| :--- | :--- | :--- |
| **Field Technician / Surveyor** | Fast, low-drift existing-conditions capture in mechanical rooms, suites, and remodels | **Capture → Hygiene → Datum** |
| **VDC / BIM Coordinator** | Classify geometry, bind contracted IFC schema templates, curate/bulk-edit parameters, verify LOA | **Datum → Model → Verify** |
| **MEP / Trade Installer** | Capture overhead pipes, conduits, ducts, parallel banks, wall/slab penetrations, and punch lists | **Capture → Model → Verify → Deliver** |
| **GC / Project Engineer** | Measure clearances, review posed field photos, inspect deviation QA, and upload packages to Forma | **Verify → Deliver** |

---

## 3. Workflow-First Design Principle

Every interaction follows one intentional linear chain:

```text
Capture → Hygiene → Datum → Model → Verify → Deliver
```

1. **Capture** — Acquire the cleanest possible physics-filtered LiDAR + RGB + posed keyframes.
2. **Hygiene** — Condition, stitch, crop, and bake raw data *before* modeling (0 raw XYZ altered).
3. **Datum** — Anchor the scan in an explicit **OGC WKT2 (`ISO 19162:2019`)** CRS and align to 3D reference IFC geometry.
4. **Model** — Turn conditioned reality into curated **ISO 10303-21 (`IFC4` + `STEP AP242`)** elements using contracted schema templates.
5. **Verify** — Prove accuracy (visual overlays, **USIBD LOA 10–50**, occlusion-aware PoC, 3D measure, APS readiness) prior to release.
6. **Deliver** — Export 10 pure-Swift formats, true-scale 2D metric orthophotos, and SHA-256-verified upload packages.

---

## 4. Non-Negotiable Standards & Governance Commitments

- **Zero External Runtime Dependencies:** 100% pure Swift 6 + Apple native SDKs (`simd`, `Accelerate`, `Metal`, `ARKit`, `RoomPlan`, `Vision`). Full SBOM kept under [docs/appendices/SBOM_APPENDIX.md](appendices/SBOM_APPENDIX.md).
- **ISO 10303-21 Unification:** `IFC4` (`.ifc`) and `STEP AP242` (`.stp`) share one nested `BIMAssemblyTree` and `+Normal` extrusion convention.
- **Strict buildingSMART IFC4 / Revit / CSI Nomenclature:** Every classification, auto-classified label, and UI picker uses standardized AEC naming (e.g., `Casework` = `IfcFurniture [USERDEFINED] - Casework CW-01`, never informal slang).
- **Survey-Fidelity Invariant:** Cleanup filters remove noise points only — **surviving raw XYZ coordinates are never smoothed or altered**, and `raw_points.bin` stays immutable for `Reset Raw`.

---

## 5. Hardware Tier Strategy (`iOS / iPadOS 18.0+`)

| Tier | Hardware | Supported Capabilities |
| :--- | :--- | :--- |
| **Tier 1 — Pro Field Capture** | iPhone 12 Pro – 18 Pro Max, iPad Pro (2020 – M5) | Full LiDAR + 12 MP RGB simultaneous capture, `.meshWithClassification`, `RoomPlan` priors, `ARWorldMap` resume, modeling, QA, export |
| **Tier 2 — Authoring & Review** | iPad Air, standard iPad, iPad mini 6/7 (no LiDAR) | Adaptive split-screen workspace, 3rd-party `.las`/`.e57`/`.pts`/`.rcp`/`.ply` import, IFC schema template management, bulk BIM data authoring, QA, export |
| **Tier 3 — QA/QC Simulator** | Xcode iOS/iPadOS Simulator | Synthetic rooms + `12m × 9m` noisy ~220k Commercial Floorplate stress suite, full export & unit test verification |
