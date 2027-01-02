---
id: scan-library
title: Screen 1 — Scan Library
screen: Scan Library
tab: library
order: 1
keywords: [library, new scan, import, las, e57, rcp, ply, xyz, templates, upload queue, units, ft/in, metric, delete]
summary: Manage saved .pcscan bundles, start live captures, import 3rd-party point clouds, switch global units, and open upload or IFC template sheets.
screenshots:
  - assets/ipad-pro-11-m5/library.png
  - assets/iphone-18-pro/library.png
  - assets/ipad-mini-a20-pro/library.png
---

# Screen 1 — Scan Library

The **Scan Library** (`RootNavigationView`) uses a clean **Sonos-inspired Swiss-industrial Workbench** layout on both iPhone (`NavigationStack`) and iPad (`NavigationSplitView`). In **Daylight** mode it renders matte off-white (`#F7F7F7`) with hairline cards and `#111111` primary accents; in **Night HPS** dark mode it switches strictly UI chrome to **High-Pressure Sodium (`#F59E0B`)** over matte charcoal (`#0B0C0E`). Point clouds, meshes, thumbnails, and captured photos always stay 100% true-color neutral.

| iPad Pro 11-inch (M5) | iPhone 18 Pro | iPad mini (A20 Pro) |
| :---: | :---: | :---: |
| ![iPad Pro Library](assets/ipad-pro-11-m5/library.png) | ![iPhone Library](assets/iphone-18-pro/library.png) | ![iPad mini Library](assets/ipad-mini-a20-pro/library.png) |

---

## Interactive Controls

| Control | Type | Scope | Operation & Options | Downstream Effect |
| :--- | :--- | :--- | :--- | :--- |
| **Scan Space** | Action Tile Card | All (LiDAR or Demo) | Opens `LiveCaptureView` full-screen for simultaneous Dual Camera + LiDAR, RoomPlan Pass, or Object Capture (or Simulator/Demo fallback). | Creates a new immutable `.pcscan` bundle on finish. |
| **Import Cloud** | Action Tile Card | All (highlighted for iPad mini) | Opens iOS Files picker for `.las`, `.e57`, `.pts`, `.rcp`, `.rcs`, `.ply`, `.xyz`, `.csv`. | Imports external reality capture into a `.pcscan` bundle with WKT2 CRS preserved. |
| **IFC Schema Templates** | Key/Value Card | All | Opens `IFCSchemaTemplateSheet` to load or activate a contracted Revit/BIM `.ifc` schema template. | Normalizes parameter containers and naming rules for all authored elements. |
| **Upload Queue** *(Cloud Icon)* | Toolbar Button | All | Opens `UploadQueueSheetView` showing queued/completed SHA-256 upload packages. | Tracks background transfers to Forma / next-stage storage. |
| **Appearance & Units Menu** | Toolbar Menu | All | Switches theme (`Auto` default: Light Daylight / Night HPS Dark, `HPS Dark`, `Daylight`) and measurement units (`ft/in` or `m`/`mm`). | Updates UI chrome and callouts immediately without tinting point clouds or photos. |
| **`+` Menu** | Toolbar Menu | All | Quick access to **New Live Scan**, **Import Cloud**, **Import Revit IFC Schema Template (.ifc)**, **Manage IFC Templates**, or synthetic demo scans. | Populates test or field bundles without leaving the Workbench. |
| **Saved Capture Row** | Hairline Row | All | Opens the scan in `ScanViewerView` (lands on `Hygiene` if 0 IFC objects, or `Verify` if `≥ 1` IFC object exists). Long-press / context menu supports Delete. | Loads `edited_points.bin`, IFC elements, CRS, and mesh. |
| **Floating Active Capture Bar** | Bottom Pill (`SonosFloatingActiveBar`) | All | High-contrast floating pill pinned at the bottom showing the active/latest capture name, stage badge, point count, and **Open ↗**. | Jumps directly back into the active capture in one tap. |

---

## Informative / Read-Only Elements

| Indicator | Format / Units | What It Shows | Status / Threshold Meaning |
| :--- | :--- | :--- | :--- |
| **Jobsite Captures Count** | Integer `(N)` | Total `.pcscan` bundles stored locally on device. | Always reflects on-device Documents container. |
| **Scan Thumbnail** | PNG preview | Auto-rendered 3D isometric preview of the point cloud. | Regenerated when edits or hygiene filters are applied. |
| **Point Count & Bounds** | `N pts · W × D × H` | Active edited point count and 3D bounding box in active units (`ft` or `m`). | Confirms physical scale at a glance. |
| **Capture Source Badges** | `Envelope` / `Envelope + MEP` / `LiDAR` / `Imported` / `DEMO` | Identifies the scan's capture pipeline stage plus a green checkmark when `WKT2` CRS is aligned. | Purple `Envelope` = Stage 1 RoomPlan shell; Teal `Envelope + MEP` = merged with Stage 2 LiDAR MEP; Green `LiDAR` = direct sensor capture; Blue `DEMO` = synthetic QA fixture. |
| **Upload Queue Badge** | Integer | Count of active/queued upload jobs on the cloud toolbar button. | Hidden when queue is empty. |
| **Active Template Tint** | Green highlight | Turns the **IFC Templates** button green (`Template On`) when a contracted schema is active. | Signals that authored elements inherit the contracted schema. |
