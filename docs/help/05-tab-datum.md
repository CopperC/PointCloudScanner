---
id: tab-datum
title: Tab 2 — Datum (⌘2)
screen: 3D Viewer
tab: datum
order: 5
keywords: [datum, crs, wkt2, epsg, true north, ifcmapconversion, control points, helmert, reference ifc, icp, alignment, templates]
summary: Anchor scans in OGC WKT2 (ISO 19162:2019), pick survey control points for Helmert registration, and import/align 3D Reference IFC geometry via ICP.
screenshots:
  - assets/ipad-pro-11-m5/datum.png
  - assets/iphone-18-pro/datum.png
  - assets/ipad-mini-a20-pro/datum.png
---

# Tab 2 — `Datum` (`⌘2`)

**Purpose:** Make coordinate systems a first-class citizen of every scan and IFC export so models drop straight onto project datums in **Revit, Civil 3D, and Autodesk Forma Large Model Viewer**.

| iPad Pro 11-inch (M5) | iPhone 18 Pro | iPad mini (A20 Pro) |
| :---: | :---: | :---: |
| ![iPad Pro Datum](assets/ipad-pro-11-m5/datum.png) | ![iPhone Datum](assets/iphone-18-pro/datum.png) | ![iPad mini Datum](assets/ipad-mini-a20-pro/datum.png) |

---

## Interactive Controls

| Control | Type | Scope | Operation & Options | Downstream Effect |
| :--- | :--- | :--- | :--- | :--- |
| **Configure CRS & Datum** | Button | All | Opens `CoordinateSystemSheet` to pick `ENGCRS` or EPSG `PROJCRS` presets, edit True North azimuth, `IfcMapConversion` Eastings/Northings/OrthogonalHeight/Scale, and inspect WKT2 text. | Embedded in IFC4 (`IfcMapConversion` + `Pset_GeoreferencingWKT2`), LAS VLR 2112, and `.wkt2` orthophoto sidecars. |
| **Pick Control Point in 3D** | Toggle Button | All | Arms 3D viewport tap-to-pick mode so you can tap surveyed benchmarks or grid intersections directly on the cloud. | Appends a `SurveyControlPoint` for closed-form 2D+Z Helmert registration. |
| **Attach Reference IFC** | Button | All | Opens Files picker for a `.ifc` model; runs unified pure-Swift parsing (`ReferenceIFCGeometryParser.importUnified`) extracting **both** the contracted `IFCSchemaTemplate` **and** world-space 3D geometry (`IfcLocalPlacement`, `IfcExtrudedAreaSolid`, `IfcFacetedBrep`, `IfcTriangulatedFaceSet`). | Saves `reference_bim.json` and unlocks Scan-to-BIM ICP Auto-Alignment and Tab 4 LOA QA. |
| **Auto-Align Scan to Reference IFC** | Button | When Ref IFC attached | Runs coarse PCA / footprint alignment + fine Point-to-Plane ICP (`ScanToBIMAlignmentEngine`) snapping the scan onto the reference BIM coordinate frame. | Transforms `edited_points.bin` (with Before/After RMS & shift readout; `raw_points.bin` stays untouched). |
| **Templates Shortcut** | Button | All | Opens `IFCSchemaTemplateSheet` to manage or switch active contracted IFC schemas. | Synchronizes required Revit parameter containers. |

---

## Informative / Read-Only Elements

| Indicator | Format / Units | What It Shows | Status / Threshold Meaning |
| :--- | :--- | :--- | :--- |
| **CRS Preset & `LoGeoRef` Badge** | `ENGCRS` / `EPSG:XXXX`, `LoGeoRef20`–`50` | Active georeferencing fidelity level per buildingSMART `LoGeoRef`. | `LoGeoRef20` = local/origin; `LoGeoRef40/50` = full projected CRS + `IfcMapConversion`. |
| **WKT2 Valid Indicator** | Green checkmark / Red alert | Live validation of OGC ISO 19162:2019 WKT2 syntax (`WKT2Validator`). | Guarantees downstream Civil 3D / Forma parsers won't reject CRS metadata. |
| **Map Conversion Readout** | Azimuth `°`, Eastings, Northings, Orthogonal Height, Scale | Exact `IfcMapConversion` parameters written to IFC4 exports. | Displayed in active CRS linear unit (`m` or `ftUS`). |
| **Control Points & Helmert RMS** | `N pts`, `RMS X.X mm` | Number of picked survey benchmarks and 3D Helmert fit residual. | Lower RMS (`< 10 mm`) confirms tight survey tie-in. |
| **Reference IFC Summary** | Filename, `N` elements, `M` triangles, ICP Before/After RMS | Confirms loaded 3D reference geometry and alignment improvement. | Green `Improved` badge when ICP reduced scan-to-BIM RMS. |
