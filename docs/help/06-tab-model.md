---
id: tab-model
title: Tab 3 — Model (⌘3)
screen: 3D Viewer
tab: model
order: 6
keywords: [model, ifc, ifc4, ifc4x3, catalog, sqlite, classify, autoclassify, planar, 3-point, 5-point, 7-point, pipe, conduit, duct, opening, snaps, plumb, parallel, rms, corner, seam, bulk edit, filter, varies, building smart, column, beam]
summary: Author buildingSMART IFC4 elements (26 classes), run 3/5/7-pt planar & MEP selection, 6-stage Auto-Classify, Phase E Plumb/Parallel/Seam RMS snaps, and Revit-style Bulk Editing.
screenshots:
  - assets/ipad-pro-11-m5/model.png
  - assets/ipad-pro-11-m5/model_create.png
  - assets/ipad-pro-11-m5/model_auto.png
  - assets/iphone-18-pro/model.png
  - assets/ipad-mini-a20-pro/model.png
---

# Tab 3 — `Model` (`⌘3`)

**Purpose:** Turn conditioned scan reality into standardized **ISO 10303-21 (`IFC4` + `STEP AP242`)** elements using 26 preconfigured **buildingSMART factory containers**, deterministic relationship physics, and Revit-style bulk parameter authoring.

| iPad Pro (`Select / Edit`) | iPad Pro (`Create New`) | iPad Pro (`Auto-Classify`) |
| :---: | :---: | :---: |
| ![iPad Pro Model](assets/ipad-pro-11-m5/model.png) | ![iPad Pro Create](assets/ipad-pro-11-m5/model_create.png) | ![iPad Pro Auto](assets/ipad-pro-11-m5/model_auto.png) |

---

## Sub-Mode 1: `Select / Edit` (Curation, Phase E Snaps & Bulk Authoring)

### Interactive Controls
| Control | Type | Scope | Operation & Options | Downstream Effect |
| :--- | :--- | :--- | :--- | :--- |
| **IFC Template Banner** | Button | All | Shows active contracted schema (`IFC Template: <Name>`) or opens `IFCSchemaTemplateSheet`. | Normalizes parameter containers and naming rules for new/edited objects. |
| **Browse Full IFC4 & IFC4.3 Standard Library** | Button | All | Opens `IFCStandardCatalogBrowserSheet` backed by bundled `ifc_catalog.sqlite` (`776 IFC4 + 876 IFC4X3_ADD2` entities, `4,728` PredefinedTypes, `1,275` Psets/Qtos, `6,720` standard properties). | Instant offline FTS5 lookup of official buildingSMART classes, inheritance chains, and standard property sets. |
| **Analyze Plumb / Parallel Snaps & Links** *(Phase E)* | Button | When `≥ 1` group exists | Runs `IFCConstraintSolver` to compute the dominant Manhattan building frame (`4θ` circular mean), propose **Plumb (`≤1.5°`)**, **Level (`≤1.5°`)**, **Parallel/Orthogonal (`≤2.5°`)**, **Coplanar (`≤25 mm`)**, and **Base/Top Datum (`≤40 mm`)** snaps, and evaluate **RMS-qualified Corners & Seams (`σ`)**. | Generates reviewable snap proposals without modifying geometry until you approve. |
| **Proposal Checkboxes & Apply Accepted Snaps** | Checkboxes + Primary Button | After Analysis | Toggle individual snaps on/off (defaulting **ON** for `Verified Regularized` and **OFF** for `Preserved As-Built Variance`), then tap **Apply Accepted Snaps**. | Updates element planes non-destructively and writes `ConstraintStatus`, `MeasuredSkewDeg`, `AsIsRMS_mm`, and `RegularizedRMS_mm` into `Pset_ScanToBIMAccuracy`. |
| **Multi-Select & Bulk Edit (`<Varies>`)** | Toggle + Button | All | Select multiple IFC objects in 3D or the list and open `BulkBIMElementInspectorSheet`. | Applies shared Revit types, fire ratings, materials, or `BIM Data Ready` sign-off in one batch. |
| **Multi-Facet Filter & Select All / Delete** | Filter Bar + Actions | All | Filter by IFC class, discipline, readiness status, or infill state; delete unwanted IFC elements while **keeping 100% of raw scan points intact**. | Rapid curation prior to Revit/Forma export. |
| **Selected Element Card → Edit** | Card Button | All | Opens `BIMElementInspectorSheet` for full IFC4 / Revit / APS parameter editing and class reassignment across all **26 buildingSMART classes** (`IfcWall`, `IfcColumn`, `IfcBeam`, `IfcSlab`, `IfcCovering`, `IfcStairFlight`, `IfcCurtainWall`, `IfcPipeSegment`, `IfcDuctSegment`, `IfcFlowTerminal`, `IfcSpace`, etc.). | Persists directly to `groups.json` and emits into `.ifc` / `.stp`. |

### Informative / Read-Only Elements
| Indicator | Format / Units | What It Shows | Status / Threshold Meaning |
| :--- | :--- | :--- | :--- |
| **Snap Verification Badge** | `Verified` (Green) / `Variance` (Amber) | Result of cross-checking proposed snap against raw-cloud wall-face inliers (`ΔRMS ≤ 12 mm`). | **Green** = scan noise safely regularized; **Amber** = real structural lean/bow or wall jog preserved. |
| **RMS-Qualified Corners & Seams** | `A ∩ B · σ XXmm · Badge` | Analytical intersection uncertainty $\sigma = \sqrt{\text{RMS}_1^2 + \text{RMS}_2^2} / \sin\theta$ across Wall↔Wall corners and Wall/Column↔Floor/Ceiling/Beam seams. | **Observed Tight** (Green), **Anticipated (Occluded)** (Cyan), **Soft / Drifted** (Orange). |
| **Missing-Data Hints** | Amber tags | Lists required Revit/IFC fields still empty (e.g., `Fire Rating`, `Structural Material`). | Clears automatically when filled or bulk-edited. |

---

## Sub-Mode 2: `Create New` (Manual Precision Authoring)

### Interactive Controls
| Control | Type | Scope | Operation & Options | Downstream Effect |
| :--- | :--- | :--- | :--- | :--- |
| **Primitive Picker** | Segmented (`Plane` / `Pipe / Conduit` / `Duct`) | All | Switches between planar surfaces, cylindrical MEP runs (Kåsa circle fit), and rectangular ducts. | Sets the geometric solver for 3D seed picks. |
| **Planar Pick Mode (`3-Pt` / `5-Pt` / `7-Pt`)** | Segmented | `Plane` mode | **3-Pt** = zero-depth plane; **5-Pt** = 3 inner coplanar points define Central Plane (`CP`) + 2 outer points define parallel Auxiliary Planes (`AP1`/`AP2`); **7-Pt** = +2 confidence planes confirming slab depth. | Captures wall/slab depth with manual override slider, Inner/Outer/Invert selection, and open-edge limits. |
| **Class Picker (26 IFC4 Classes) & Wall Preset** | Picker | All | Choose any buildingSMART IFC4 factory container; Walls include Revit presets (`Generic - 6"`, `8" CMU`, `4 7/8" Partition`, etc.) with `+Normal` extrusion away from the scanned face. | Creates a standardized IFC4 element on **Classify & Group**. |
| **Detect Wall Openings** | Action Button | When wall selected | Automatically finds rectangular voids inside the wall plane and classifies them as `IfcDoor` or `IfcWindow` with `IfcRelVoidsElement` + `IfcRelFillsElement`. | Cuts true openings in IFC4/STEP exports. |

---

## Sub-Mode 3: `Auto-Classify` (6-Stage Deterministic Solver)

### Interactive Controls
| Control | Type | Scope | Operation & Options | Downstream Effect |
| :--- | :--- | :--- | :--- | :--- |
| **Run Auto-Classify** | Primary Button | All | Fuses holistic `SceneTopologyGraph` (bulk Voxel-PCA patches, dihedral edges, concave contours) + `RoomPlan` / `Vision` neural priors to propose walls, floors, ceilings, casework (`IfcFurniture [USERDEFINED]`), openings, and MEP runs. | Stages reviewable candidates with point coverage readout. |
| **Preview / Accept / Delete Candidates** | List Controls | After Run | Highlight any candidate in 3D, delete false positives, and commit accepted candidates into standardized IFC4 groups. | Rapidly populates an entire room in seconds. |
