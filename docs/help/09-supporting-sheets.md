---
id: supporting-sheets
title: Screen 4 — Supporting Modal Sheets
screen: Supporting Sheets
tab: sheets
order: 9
keywords: [sheets, inspector, bulk edit, varies, crs, coordinate system, wkt2, templates, schema, keyframes, photos, upload queue]
summary: Deep dive into the 6 modal sheets: Single & Bulk BIM Element Inspectors, Coordinate System (WKT2/Helmert), IFC Schema Templates, Keyframe Gallery, and Upload Queue.
screenshots:
  - assets/ipad-pro-11-m5/sheet_crs.png
  - assets/ipad-pro-11-m5/sheet_templates.png
  - assets/ipad-pro-11-m5/sheet_upload.png
---

# Screen 4 — Supporting Modal Sheets

| CRS & Datum (`CoordinateSystemSheet`) | IFC Templates (`IFCSchemaTemplateSheet`) | Upload Queue (`UploadQueueSheetView`) |
| :---: | :---: | :---: |
| ![CRS Sheet](assets/ipad-pro-11-m5/sheet_crs.png) | ![Templates Sheet](assets/ipad-pro-11-m5/sheet_templates.png) | ![Upload Sheet](assets/ipad-pro-11-m5/sheet_upload.png) |

---

## 1. `BIMElementInspectorSheet` (Single Element Authoring)
- **Interactive Controls:** 2-line Class Reassignment Menu (26 buildingSMART IFC4 classes), **catalog-driven `PredefinedType` menu for every IFC entity** (from `ifc_catalog.sqlite`), **3-tier standardized dropdown pickers (`StandardizedFieldPickerRow`)** across `ObjectType`, Building, Storey, Zone, Fire Rating, Acoustic Rating, Materials, MEP Systems/Schedules, Constraints, and Firestop (**Project Template** → **buildingSMART Standard** → **NA `IBC/UL/ASTM/STC` or Metric `EI/Rw` Industry Presets** + optional `Custom…`), Wall Assembly Preset Picker, `Location Line`, `APS Automation Readiness`, and the 3-step **`StandardIFCPropertyComposerView`** (`Pset_*` → typed Property → standardized/boolean Value).
- **Informative Elements:** Deterministic 22-char `IfcGloballyUniqueId`, computed `Qto_*BaseQuantities` (Length, Height, Area, Volume), and `Pset_ScanToBIMAccuracy` provenance (`ConstraintStatus`, `AsIsRMS_mm`, `RegularizedRMS_mm`).

## 2. `BulkBIMElementInspectorSheet` (Revit-Style `<Varies>` Multi-Edit)
- **Interactive Controls:** Multi-selection summary header, discipline-grouped editors pairing `<Varies>` distinct-value counts with the same **3-tier standardized picklists** (including bulk **`PredefinedType`** whenever all selected items share an `ifcEntity`), batch **`BIM Data Ready`** toggle, shared `StandardIFCPropertyComposerView` staging, and `Apply to N Elements`.
- **Informative Elements:** Per-class breakdown counts and batch missing-data hints.

## 3. `CoordinateSystemSheet` (OGC WKT2 & Helmert Registration)
- **Interactive Controls:** Preset Picker (`Local Engineering ENGCRS`, `WGS 84 / UTM`, `NAD83 State Plane ftUS`), True North Azimuth editor, `IfcMapConversion` offsets (`Eastings`, `Northings`, `OrthogonalHeight`, `Scale`), Survey Control Points table (edit target E/N/Z, `Solve Helmert Registration`), and raw WKT2 text viewer.
- **Informative Elements:** Live `WKT2Validator` badge, `LoGeoRef` level (`20`–`50`), and 3D Helmert RMS residual (`mm`).

## 4. `IFCSchemaTemplateSheet` (Contracted IFC Schema Normalizer)
- **Interactive Controls:** `Import .ifc Template` (extracts naming rules, property sets, and required infill fields from a contracted Revit `.ifc` export), Activate / Deactivate template, `Apply Template to Current Scan`, and Delete template.
- **Informative Elements:** Rule count per IFC class, target schema (`IFC4` / `IFC4.3` / `IFC2x3`), and active green checkmark badge.

## 5. `PosedKeyframeGallerySheet` (Upright Field Photos)
- **Interactive Controls:** Thumbnail grid of upright EXIF-corrected `2016×1512` keyframes, full-screen photo inspection, and `Share Photo`.
- **Informative Elements:** Timestamp, camera pose position `(X, Y, Z)`, and keyframe count.

## 6. `UploadQueueSheetView` (Background Transfer Manager)
- **Interactive Controls:** `Retry Failed`, `Clear Completed`, and package inspection.
- **Informative Elements:** Per-job progress bar, included export formats, manifest schema version (`v1.6`), total payload size, and SHA-256 verification status.
