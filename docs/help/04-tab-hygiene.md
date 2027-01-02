---
id: tab-hygiene
title: Tab 1 — Hygiene (⌘1)
screen: 3D Viewer
tab: hygiene
order: 4
keywords: [hygiene, stitch, submap, loop closure, icp, cleanup, ghosts, crop, confidence, outlier, reset raw, mesh, bake uv, vision tags, resume]
summary: Condition raw captures before modeling: Capture Quality Scorecard, Submap Loop-Closure ICP Stitch, Mesh/UV/Vision tools, Survey-Fidelity Auto-Cleanup, Crop, and Reset Raw.
screenshots:
  - assets/ipad-pro-11-m5/hygiene.png
  - assets/iphone-18-pro/hygiene.png
  - assets/ipad-mini-a20-pro/hygiene.png
---

# Tab 1 — `Hygiene` (`⌘1`)

**Purpose:** Condition, stitch, crop, and visually enrich raw capture data *before* modeling — while keeping `raw_points.bin` 100% immutable (**0 raw XYZ coordinates altered**).

| iPad Pro 11-inch (M5) | iPhone 18 Pro | iPad mini (A20 Pro) |
| :---: | :---: | :---: |
| ![iPad Pro Hygiene](assets/ipad-pro-11-m5/hygiene.png) | ![iPhone Hygiene](assets/iphone-18-pro/hygiene.png) | ![iPad mini Hygiene](assets/ipad-mini-a20-pro/hygiene.png) |

---

## Interactive Controls

| Control | Type | Scope | Operation & Options | Downstream Effect |
| :--- | :--- | :--- | :--- | :--- |
| **Run Submap Loop-Closure Stitch** | Button | All | Runs Point-to-Plane ICP + eigen-quaternion pose averaging across `ARAnchor` submaps to collapse double-wall drift. | Updates `edited_points.bin` with Before/After wall RMS readout; `raw_points.bin` stays untouched. |
| **Resume Scan (`ARWorldMap`)** | Button | LiDAR Pro (when WorldMap saved) | Relocalizes into the saved `ARWorldMap` to continue scanning missed alcoves or rooms in the same coordinate frame. | Appends new voxels directly into the existing bundle. |
| **View Mesh** | Button | Scans with `.meshWithClassification` | Jumps to `Verify → Preview` in Mesh display mode. | Lets you inspect reconstructed triangle surfaces immediately. |
| **Bake UV** | Button | Scans with Mesh + Keyframes | Projects upright posed keyframes onto mesh triangles via `MeshTextureBaker`. | Writes `mesh_texture.jpg` for textured OBJ/USDZ export. |
| **Vision Tags** | Button | Scans with Keyframes | Runs `VisionPriorAnalyzer` (fast scene classification + strict OCR `confidence ≥ 0.80`) on keyframes. | Feeds semantic hints (casework, fixtures, doors) into `Auto-Classify`. |
| **Integrity Auto-Cleanup Toggles** | 3 Toggles | All | `Strip Low-Confidence Ghosts`, `Preserve Thin Pipes / Conduits / Edges`, `Protect Classified Groups`. | Configures non-mutating noise removal rules. |
| **Run Integrity Auto-Cleanup** | Button | All | Removes stray ghosts and isolated speckle without smoothing or moving surviving raw XYZ points. | Updates `edited_points.bin` with removed/protected counts. |
| **3D Crop Box Sliders & Direct 3D Handles** *(`CropBoxGripMath`)* | Range Sliders + 3D Grips | All | Interactive X/Y/Z min/max bounds rendered live as a 3D wireframe box with **6 color-coded draggable face handles** (`±X` Vermilion, `±Y` Emerald, `±Z` Cyan) in Metal. Drag any handle directly on the canvas with a finger, trackpad, or Apple Pencil Pro (glowing Sodium Amber while hovered/active), or fine-tune using the numeric sliders. | Clips points outside the box on **Apply Edits**. |
| **Confidence Filter & Outlier Removal** | Picker + Toggle | All | Filters points by LiDAR confidence (`Low`/`Medium`/`High`) and voxel statistical outlier pass. | Cleans residual halo noise before export/modeling. |
| **Authored IFC Element Bounds on Crop** | Segmented Picker | Scans with Classified Groups | Chooses between **`Lock IFC Bounds`** (preserves engineered/snapped wall extents when interior points are cropped) and **`Shrink to Points`** (tightens surviving planar bounds & `Qto_WallBaseQuantities` to remaining inliers). | Prevents accidental loss of authored BIM geometry during late point cleanups. |
| **Apply Edits / Reset Raw** | Action Buttons | All | **Apply Edits** commits current filters to `edited_points.bin`; **Reset Raw** restores immutable `raw_points.bin`. | Guarantees full non-destructive reversibility at any point. |

---

## Informative / Read-Only Elements

| Indicator | Format / Units | What It Shows | Status / Threshold Meaning |
| :--- | :--- | :--- | :--- |
| **Capture Profile Pill** | `MEP 1cm` / `Room 2cm` / `Large 4cm` | Active capture profile used during scanning. | Explains expected point density and physics gates. |
| **RGB / Mesh Eligibility Badge** | `RGB Optimal` / `Low Light (Untextured)` | Ambient lighting verdict recorded during capture. | Green = safe for UV texture baking; Amber = unstructured LiDAR only. |
| **Edge / Flying-Pixel Count** | `N edge filtered` | Count of 4-neighbor depth-discontinuity silhouettes stripped live. | Confirms foreground pipe/doorframe silhouettes were cleaned. |
| **Before / After Stitch RMS** | `XX.X → YY.Y mm` | Wall plane RMS before and after Submap Loop-Closure Stitch. | Confirms measurable drift reduction (e.g. `11.6 → 9.4 mm`). |
