---
id: faq
title: Frequently Asked Questions (FAQ)
screen: FAQ
tab: faq
order: 11
keywords: [faq, questions, troubleshooting, lidar, ipad mini, drift, rms, double wall, revit, forma, loa, missing, occluded, offline, orthophoto, cad]
summary: Answers to the most common field capture, scan hygiene, RMS/corner snap, CRS/WKT2, Revit/Forma IFC4, USIBD LOA, and offline workflow questions.
screenshots: []
---

# Frequently Asked Questions (FAQ)

## Capture & Hardware

### 1. Which iPhones and iPads can run live LiDAR scanning?
Any **iOS / iPadOS 18.0+** Pro device with a hardware LiDAR scanner (**iPhone 12 Pro – 18 Pro Max** and **iPad Pro 2020 – M5**) supports full simultaneous Dual Camera + LiDAR + `.meshWithClassification` + `RoomPlan` capture.

### 2. What can I do on an iPad mini or standard iPad without LiDAR?
Non-LiDAR iPads (including **iPad mini 6 / A17 / A20 Pro** and **iPad Air**) run the full **BIM authoring & QA workspace**: import 3rd-party `.las`, `.e57`, `.pts`, `.rcp`, `.rcs`, `.ply`, or `.xyz` scans, load contracted IFC schema templates, run Auto-Classify & Phase E snaps, bulk-edit Revit parameters, run USIBD LOA QA, generate metric orthophotos, and export all 10 formats.

### 3. Why did Live Capture show a "Low Light (Untextured)" warning?
LiDAR uses active infrared pulses and keeps working in dark mechanical rooms, but the RGB camera needs adequate illumination for sharp UV mesh textures and Vision tags. You can continue scanning unstructured LiDAR geometry, or add work lighting if you need textured OBJ/USDZ exports.

### 4. What is the ideal scanning distance?
Watch the **Range Sweet-Spot pill (`0.8–3.0 m`)** in `LiveCaptureView`. Staying between 0.8 m and 3.0 m while facing walls roughly perpendicular maximizes `cos²θ / d²` surfel weight and minimizes grazing-angle noise.

---

## Scan Hygiene, Drift & RMS

### 5. Does Auto-Cleanup or Submap Stitch alter my original raw scan?
**Never.** `raw_points.bin` is immutable. Integrity Auto-Cleanup only filters unreliable noise points without moving surviving XYZ coordinates, and Submap Loop-Closure Stitch writes recoverable pose adjustments to `edited_points.bin`. Tapping **Reset Raw** in Tab 1 (`Hygiene`) always restores the untouched raw capture.

### 6. Why does my room show a slight double-wall after walking a full loop?
Handheld ARKit tracking accumulates small yaw/translation drift over long loops. Open **Tab 1 (`Hygiene`)** and tap **Run Submap Loop-Closure Stitch** — Point-to-Plane ICP + eigen-quaternion averaging aligns overlapping `ARAnchor` submaps and displays the Before/After wall RMS improvement.

### 7. What is the difference between a wall's centroid plane and its RMS?
Think of a top-down cross-section of a wall as a fuzzy chalk line: the **best-fit plane (centroid)** is the centerline down the middle (signed mean = `0`), while **RMS** is the *thickness/fuzziness* of the cloud around that centerline. Low RMS (`≤ 10 mm`) means a tight, trustworthy surface.

---

## IFC4 Authoring, Phase E Snaps & Revit / Forma

### 8. Will Phase E Plumb/Parallel Snaps hide a real leaning wall or structural jog?
**No.** Every proposed snap is cross-checked against the raw point cloud's exact wall-face inliers (`compareFaceRMS`). If snapping increases RMS beyond `12 mm` (or a coplanar merge spikes joint RMS), the solver flags it as **`Preserved As-Built Variance`** (unchecked by default) instead of flattening reality.

### 9. What do "Observed Tight", "Anticipated (Occluded)", and "Soft / Drifted" mean on corners and seams?
Every Wall↔Wall corner (`IfcRelConnectsPathElements`) and Wall/Column↔Floor/Ceiling/Beam seam (`IfcRelConnectsElements`) computes propagated uncertainty $\sigma = \sqrt{\text{RMS}_1^2 + \text{RMS}_2^2} / \sin\theta$ plus a `9 cm` scan-band check:
- **Observed Tight (Green):** Crisp scan points confirm both sides of the corner/seam.
- **Anticipated (Occluded) (Cyan):** Furniture, cabinetry, or trim blocks the actual crease, but both parent planes are crisp (`RMS ≤ 15 mm`) and extrapolate cleanly.
- **Soft / Drifted (Orange):** Bullnose corner, cove base, clutter, or scan drift — review manually before mitering.

### 10. How do I enforce my firm's or client's Revit IFC parameters in the field?
Import a sample `.ifc` exported from your Revit template via **IFC Templates** (`⌘T`). The app normalizes its class rules and required infill fields into an active `IFCSchemaTemplate` so field technicians populate the exact parameters Revit and Autodesk Forma expect.

---

## Accuracy QA, Orthophotos & Offline Use

### 11. Why does QA show some elements as "Occluded" instead of "Missing"?
Using your scan's posed keyframes and Möller–Trumbore raycasting against the 3D Reference IFC mesh, `DeviationLOAEngine` separates elements the camera **never had line-of-sight to** (`Occluded` — purple) from elements that were clearly visible yet absent in the point cloud (`Truly Missing` — red).

### 12. How do I import a 2D Metric Orthophoto into Revit, AutoCAD, or Civil 3D at true 1:1 scale?
In **Tab 5 (`Deliver`)**, pick your GSD (`5`, `10`, or `20 mm/px`), tap **Floor Plan** or **Wall Elev.**, and share both the **`.png`** and **`.pgw`** world file (plus `.wkt2` CRS sidecar) into the same folder. AutoCAD/Civil 3D (`MAPIINSERT`) and GIS tools automatically read the 6-line `.pgw` file to place the image at exact metric coordinates and scale.

### 13. Does the Help System work offline on a jobsite?
**Yes.** The bundled `help_index.json` powers the in-app **`?` Help Sheet** completely offline — automatically filtering to your active workflow tab (`Hygiene`, `Datum`, `Model`, `Verify`, `Deliver`) — while the exact same Markdown + screenshots stage cleanly for external hosting on **GitHub Pages**.
