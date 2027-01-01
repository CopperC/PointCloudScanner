---
id: viewer-hud
title: Screen 3 — 3D Viewport & HUD
screen: 3D Viewer
tab: viewer
order: 3
keywords: [hud, viewport, metal, undo, redo, ruler, measure, fit, shading, color, height, confidence, class, deviation, heatmap, sidebar, shortcuts]
summary: Interactive 60 FPS Metal 3D viewport, top HUD status pills, Undo/Redo stack (⌘Z / ⇧⌘Z), 1-Tap Quick 3D Ruler, Fit button, and 5 shading modes including Deviation Heatmap.
screenshots:
  - assets/ipad-pro-11-m5/verify_preview.png
  - assets/iphone-18-pro/hygiene.png
---

# Screen 3 — 3D Viewport & HUD

The **3D Metal Viewport** renders 2M+ points at 60 FPS alongside IFC wireframes, reconstructed meshes, measurement callouts, holistic topology edges, and posed camera frustums.

---

## Interactive Controls

| Control | Type | Scope | Operation & Options | Downstream Effect |
| :--- | :--- | :--- | :--- | :--- |
| **Undo / Redo** *(Curved Arrows / `⌘Z` & `⇧⌘Z`)* | HUD Capsule / Shortcut | All Tabs | Reverts or reapplies BIM authoring edits, CRS alignments, and point filters via RLE-compressed deltas (`DocumentUndoController`, up to 20 BIM steps and 3 point-buffer snapshots). | Immediately updates Metal buffers and persists restored state to the `.pcscan` bundle. |
| **1-Tap Quick 3D Ruler** *(Yellow/Gray Ruler)* | HUD Button | All Tabs | Toggles point-to-point 3D raycast measurement directly from *any* workflow tab without losing authoring context. | Tapping two 3D points creates a persistent `Measurement3D` callout saved to `measurements.json`. |
| **Fit to Screen** *(Magnifying Glass / `⌘F`)* | HUD Button / Shortcut | All | Smoothly resets orbit camera bounds to frame the entire active point cloud. | Non-destructive viewport reset. |
| **Inspector Sidebar Toggle** *(Top-Right / `⌘I`)* | Toolbar Button | iPad / Regular Width | Shows or hides the right-hand workflow Inspector panel for full-screen 3D inspection. | Maximizes canvas area on iPad Pro & iPad mini. |
| **Workflow Tab Bar (`⌘1`–`⌘5`)** | Segmented Tab Bar | All | Switches linearly across **`Hygiene` → `Datum` → `Model` → `Verify` → `Deliver`**. | Context-aware landing: opens `Hygiene` for raw scans (`0` IFC elements) and `Verify` for authored scans (`≥ 1` element). |
| **3D Point / Object Tap** | Canvas Gesture | All | In `Select / Edit`, taps select an IFC element; in `Create New`, taps place 3/5/7-pt planar seeds; in `Datum`, taps pick survey control points. | Highlights core (cyan) / fringe (magenta) points in Metal `flagsBuffer`. |

---

## Informative / Read-Only Elements

| Indicator | Format / Units | What It Shows | Status / Threshold Meaning |
| :--- | :--- | :--- | :--- |
| **Point Count & Bounds Pill** | `N pts · W × D × H` | Live count of displayed points and 3D bounding dimensions in active units. | Reflects active crop/cleanup edits. |
| **CRS / Datum Pill** | `ENGCRS · Aligned` / `EPSG:XXXX` | Active OGC WKT2 Coordinate Reference System badge. | **Green** = WKT2 valid & aligned; **Amber** = local unaligned origin. |
| **Keyframes Pill** | Camera icon + `N` | Number of posed `2016×1512` field photos attached to this scan (tap to open gallery). | Required for UV texture baking, Vision priors, and occlusion-aware PoC QA. |
| **3D Measurement Callouts** | Yellow floating pills | Projected screen-space distance labels (`ft/in` or `m`) pinned to 3D measurement midpoints. | Updates live as you orbit/zoom. |
| **Point Shading Modes (5)** | `Color`, `Height`, `Confidence`, `Class`, `Deviation` | GPU vertex-shader color modes. **`Class`** supports 64 buildingSMART classes (6-bit); **`Deviation`** colors points against Reference IFC (`≤15 mm` green, `15–50` yellow, `50–100` amber, `>100 mm` red). | Instant visual verification without re-uploading vertex coordinates. |
