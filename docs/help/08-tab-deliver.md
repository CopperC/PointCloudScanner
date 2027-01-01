---
id: tab-deliver
title: Tab 5 — Deliver (⌘5)
screen: 3D Viewer
tab: deliver
order: 8
keywords: [deliver, export, ifc4, step, ap242, e57, las, ply, usdz, obj, xyz, csv, orthophoto, pgw, tfw, wkt2, sha-256, upload, forma, revit, fusion]
summary: Export 10 pure-Swift CAD/BIM/GIS formats with SHA-256 checksums, generate true-scale 2D metric orthophotos (.png/.pgw/.wkt2), and package uploads for Forma / next-stage pipelines.
screenshots:
  - assets/ipad-pro-11-m5/deliver.png
  - assets/iphone-18-pro/deliver.png
  - assets/ipad-mini-a20-pro/deliver.png
---

# Tab 5 — `Deliver` (`⌘5`)

**Purpose:** Hand off verified, georeferenced reality assets and standardized IFC4/STEP BIM data to **Revit, Civil 3D, AutoCAD, Fusion, Inventor, Plant 3D, and Autodesk Forma**.

| iPad Pro 11-inch (M5) | iPhone 18 Pro | iPad mini (A20 Pro) |
| :---: | :---: | :---: |
| ![iPad Pro Deliver](assets/ipad-pro-11-m5/deliver.png) | ![iPhone Deliver](assets/iphone-18-pro/deliver.png) | ![iPad mini Deliver](assets/ipad-mini-a20-pro/deliver.png) |

---

## Interactive Controls

| Control | Type | Scope | Operation & Options | Downstream Effect |
| :--- | :--- | :--- | :--- | :--- |
| **Format Checkboxes & Export Buttons (10 Formats)** | Checkboxes + `Export` | All | Select formats for upload packaging or tap `Export` for immediate single-file export: **PLY (Binary/ASCII)**, **LAS 1.4** (VLR 2112 WKT2), **E57** (ASTM E2807 CRC32), **USDZ**, **OBJ + MTL**, **XYZ**, **CSV**, **IFC4 (`.ifc`)**, and **STEP AP242 (`.stp`)**. | Streams pure-Swift files to disk with SHA-256 verification. `IFC4` and `STEP AP242` share one `BIMAssemblyTree`, emit `+Normal` extrusions, `IfcMapConversion`, `Pset_ScanToBIMAccuracy`, and explicit `IfcRelConnectsPathElements` / `IfcRelConnectsElements` / `IfcRelSpaceBoundary`. |
| **Share / Save to Files** | `ShareLink` | After Single Export | Opens native iOS/iPadOS Share Sheet (AirDrop, Files, iCloud Drive, email, Autodesk Docs). | Delivers verified artifact immediately. |
| **Orthophoto GSD Picker** | Segmented (`5 mm/px` / `10 mm/px` / `20 mm/px`) | All | Sets Ground Sampling Distance for true-scale 2D metric orthophotos. | Controls pixel resolution vs. file size (capped safely at `2048 px` per axis). |
| **Project IFC Wall Linework** | Toggle | All | Overlays crisp cyan projected `IfcWall` vector lines onto the rasterized RGB orthophoto. | Ideal for tracing and verifying wall alignment in Revit/AutoCAD/Civil 3D. |
| **Floor Plan / Wall Elev. Buttons** | Buttons | All (`Wall Elev.` enabled when a planar wall is selected) | Runs `MetricOrthophotoEngine` to render top-down floor-plan cut slices or wall-local `(U, V)` elevations. | Writes `.png`, 6-line Esri/CAD world file (`.pgw`), and `.wkt2` CRS sidecar with **Share PNG** & **Share .pgw** buttons. |
| **Package & Upload to Next Stage (`N`)** | Primary Button | All | Bundles all checked formats + `manifest.json` (`v1.6`, SHA-256 checksums, WKT2 CRS, measurements, keyframes) into `BackgroundUploadManager` and opens `UploadQueueSheetView`. | Resumable background transfer that survives app backgrounding. |

---

## Informative / Read-Only Elements

| Indicator | Format / Units | What It Shows | Status / Threshold Meaning |
| :--- | :--- | :--- | :--- |
| **Exported File Card & SHA-256** | Filename, size, 16-char SHA-256 prefix | Confirms export integrity and byte size. | Verifiable chain-of-custody for governance and Forma ingestion. |
| **Orthophoto Summary Readout** | `W×H px · XX mm/px · N pts` | Effective GSD, image dimensions, and plotted point count. | Confirms true-scale world-file calibration before importing into CAD. |
