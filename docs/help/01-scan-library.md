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

The **Scan Library** (`RootNavigationView`) is the home screen on iPhone and the persistent left sidebar on iPad (`NavigationSplitView`).

| iPad Pro 11-inch (M5) | iPhone 18 Pro | iPad mini (A20 Pro) |
| :---: | :---: | :---: |
| ![iPad Pro Library](assets/ipad-pro-11-m5/library.png) | ![iPhone Library](assets/iphone-18-pro/library.png) | ![iPad mini Library](assets/ipad-mini-a20-pro/library.png) |

---

## Interactive Controls

| Control | Type | Scope | Operation & Options | Downstream Effect |
| :--- | :--- | :--- | :--- | :--- |
| **New Field Capture** | Primary Card Button | All (LiDAR or Demo) | Opens `LiveCaptureView` full-screen for simultaneous Dual Camera + LiDAR capture (or Simulator/Demo fallback on non-LiDAR devices). | Creates a new immutable `.pcscan` bundle on finish. |
| **Import Cloud** | Button | All (highlighted for iPad mini) | Opens iOS Files picker for `.las`, `.e57`, `.pts`, `.rcp`, `.rcs`, `.ply`, `.xyz`, `.csv`. | Imports external reality capture into a `.pcscan` bundle with WKT2 CRS preserved. |
| **IFC Templates** | Button / Toolbar Icon | All | Opens `IFCSchemaTemplateSheet` to load or activate a contracted Revit/BIM `.ifc` schema template. | Normalizes parameter containers and naming rules for all authored elements. |
| **Upload Queue** *(Cloud Icon)* | Toolbar Button | All | Opens `UploadQueueSheetView` showing queued/completed SHA-256 upload packages. | Tracks background transfers to Forma / next-stage storage. |
| **Units Toggle (`ft/in` / `m`)** | Toolbar Button | All | Switches global AEC measurement & dimension display between US Imperial (`ft/in`) and Metric (`m`/`mm`). | Updates all HUD callouts, dimensions, and measurement lists immediately (internal storage stays metric). |
| **`+` Menu** | Toolbar Menu | All | Quick access to **Import Cloud**, **Manage IFC Templates**, or **Generate Synthetic Room / QA/QC Commercial Floorplate** demo scans. | Populates test or field bundles without leaving the library. |
| **Scan Row** | List Selection | All | Opens the scan in `ScanViewerView` (lands on `Hygiene` if 0 IFC objects, or `Verify` if `≥ 1` IFC object exists). | Loads `edited_points.bin`, IFC elements, CRS, and mesh. |
| **Swipe Left → Delete** | Swipe Action | All | Permanently deletes the `.pcscan` bundle directory from Documents storage. | Frees device storage immediately. |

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
