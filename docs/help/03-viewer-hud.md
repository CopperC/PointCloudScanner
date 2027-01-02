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
| **Fit to Screen** *(Magnifying Glass / `⌘F` / `H`)* | HUD Button / Shortcut | All | Smoothly resets orbit camera bounds to frame the entire active point cloud in isometric perspective. | Non-destructive viewport reset. |
| **3D Rotating ViewCube, True North Compass & Ortho Toggle** *(`ViewCubeOverlayView`)* | Floating Canvas HUD | All | **iPad:** Interactive `86 pt` OGC WKT2 `N/E/S/W` compass ring + live rotating 3D cube (tap `TOP/BOT/FRT/BCK/LFT/RGT` to snap to true orthographic view, drag to orbit) + **Home** + **`ORTHO`/`PERSP`** pill. **iPhone:** Ultra-compact `44 pt` mini-cube menu + Home pill. | Speeds plan/elevation QA while preserving phone viewport real estate. |
| **`[3D \| Split \| 2D]` Floating Mode Pill** *(`SonosSegmentedPill`)* | Top-Center Canvas Control | All | Switches cleanly between interactive **3D** orbit, dual-pane **Split** (3D + synchronized **2D Ortho Plan** separated by a hairline metric readout), and full **2D** top-down orthographic plan. | Enables instant plan/elevation QA while keeping true-color RGB points untouched. |
| **3-Detent Draggable Sonos Sheet** *(`SonosBottomSheetContainer`)* | Bottom Sheet (iPhone) | iPhone / Compact Width | Grabber-controlled rounded sheet with **Peek** (status + primary CTA), **Half** (workbench tabs + controls), and **Expanded** (full authoring stack) detents; drags never conflict with 3D orbit gestures. | Maximizes usable 3D canvas real estate on portrait phones. |
| **Overflow Viewer Menu (`•••`)** | Toolbar Menu | All | Consolidates **Appearance** (`Auto`, `HPS Dark`, `Daylight`), **Units** (`ft/in` or `m`), **Datum & CRS**, **Posed Field Photos**, **IFC Schema Templates**, **buildingSMART IFC Catalog**, and **Field Help** (`⌘/`). | Keeps the top bar minimal and leaves the 3D canvas uncluttered. |
| **System Auto / HPS Dark / Daylight Theme** *(`AppAppearanceTheme`)* | Menu Option | Library & Viewer | Defaults to **`Auto`** (Light Sonos `#F7F7F7` / `#111111` by day, Night HPS `#0B0C0E` / `#F59E0B` UI chrome at night). Raw RGB points, meshes, thumbnails, and photos stay strictly color-neutral, and 3D overlays use neutral drafting cyan/steel/white colors. | Optimizes field legibility without tinting reality-capture geometry. |
| **Apple Pencil Pro Precision Mode, Hover Reticle & Quick Palette** *(`PencilQuickPaletteView`)* | Hardware Stack | iPad / Pencil Pro | In CAD Precision Mode, **Finger = Orbit/Pan** and **Apple Pencil = Precision 3D Pick/Measure/Crop**. Hover shows a live cyan snap reticle + `(X, Y, Z · AFF)` readout. **Pencil Pro Squeeze** opens the floating Quick Palette; **Double-Tap** toggles the Quick 3D Ruler. | Prevents accidental orbits when picking points or dragging crop handles on site. |
| **Trackpad / Mouse & Magic Keyboard Controls** | Indirect Pointer / Keyboard | iPadOS | Right-click any IFC element for a native context menu (**Edit IFC**, **Focus**, **Flip Normal**, **Detect Openings**, **Remove**). `Option+Drag`/`Option+Scroll` pans, `Shift+Scroll` orbits. Shortcuts: `⌘1`–`⌘5` tabs, `H` Home, `O` Ortho/Persp, `Space` Quick Ruler, `1/2/3/7` standard views, `Esc` cancel, `Delete` remove selected IFC (disabled while modal sheets are open). | Desktop-grade CAD speed on Magic Keyboard & mouse setups. |
| **Inspector Sidebar Toggle** *(Top-Right / `⌘I`)* | Toolbar Button | iPad / Regular Width | Shows or hides the right-hand workflow Inspector panel for full-screen 3D inspection. | Maximizes canvas area on iPad Pro & iPad mini. |
| **Workflow Tab Bar (`⌘1`–`⌘5`) & Operational Status Strip** | Status Tab Bar + Ribbon | All | Replaces plain tabs with **`WorkflowTabBarView`** (`Hygiene` → `Datum` → `Model` → `Verify` → `Deliver`) displaying live health dots/spinners (green = ready, amber = needs action, spinning = background job) plus **`OperationalStatusStripView`** showing capture stage (`Envelope`, `Envelope + MEP`, `LiDAR`, `DEMO`), `X/Y BIM Ready`, and a 1-tap Next Action pill (`Add LiDAR MEP`, `Classify IFC`, `Infill N`, `Align Datum`, `Deliver`). | Communicates end-to-end operational readiness and launches Stage 2 relocalized MEP capture in one tap. |
| **3D Point / Object Tap** | Canvas Gesture | All | In `Select / Edit`, taps select an IFC element; in `Create New`, taps place 3/5/7-pt planar seeds; in `Datum`, taps pick survey control points. | Highlights core (cyan) / fringe (magenta) points in Metal `flagsBuffer`. |

---

## Informative / Read-Only Elements

| Indicator | Format / Units | What It Shows | Status / Threshold Meaning |
| :--- | :--- | :--- | :--- |
| **Point Count & Bounds Pill** | `N pts · W × D × H` | Live count of displayed points and 3D bounding dimensions in active units. | Reflects active crop/cleanup edits. |
| **CRS / Datum Pill** | `ENGCRS · Aligned` / `EPSG:XXXX` | Active OGC WKT2 Coordinate Reference System badge. | **Green** = WKT2 valid & aligned; **Amber** = local unaligned origin. |
| **Keyframes Pill** | Camera icon + `N` | Number of posed `2016×1512` field photos attached to this scan (tap to open gallery). | Required for UV texture baking, Vision priors, and occlusion-aware PoC QA. |
| **3D Measurement Callouts** | Neutral high-contrast pills | Projected screen-space distance labels (`ft/in` or `m`) pinned to 3D measurement midpoints with crisp inverse ink (`#1A1A1A` on light paper, `#F0F0F0` in dark studio). | Updates live as you orbit/zoom without amber tint bleed. |
| **Point Shading Modes (5)** | `Color`, `Height`, `Confidence`, `Class`, `Deviation` | GPU vertex-shader color modes. **`Class`** supports 64 buildingSMART classes (6-bit); **`Deviation`** colors points against Reference IFC (`≤15 mm` green, `15–50` yellow, `50–100` amber, `>100 mm` red). | Instant visual verification without re-uploading vertex coordinates. |
