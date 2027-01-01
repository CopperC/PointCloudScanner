---
id: tab-verify
title: Tab 4 — Verify (⌘4)
screen: 3D Viewer
tab: verify
order: 7
keywords: [verify, preview, measure, qa, loa, usibd, poc, coverage, occlusion, deviation, heatmap, csv, aps readiness, pset_scantobimaccuracy]
summary: Preview exportable IFC geometry, manage 3D measurements, run exact point-to-triangle USIBD LOA 10-50 & Occlusion-Aware PoC QA, and inspect the 3D Deviation Heatmap.
screenshots:
  - assets/ipad-pro-11-m5/verify_preview.png
  - assets/ipad-pro-11-m5/verify_measure.png
  - assets/ipad-pro-11-m5/verify_qa.png
  - assets/iphone-18-pro/verify_preview.png
  - assets/iphone-18-pro/verify_qa.png
---

# Tab 4 — `Verify` (`⌘4`)

**Purpose:** Visually inspect what will be exported, verify dimensions, and prove engineering accuracy (**USIBD LOA 10–50** + **Occlusion-Aware PoC** + **3D Deviation Heatmap**) prior to release.

| `Preview` | `Measure` | `QA / LOA` |
| :---: | :---: | :---: |
| ![Verify Preview](assets/ipad-pro-11-m5/verify_preview.png) | ![Verify Measure](assets/ipad-pro-11-m5/verify_measure.png) | ![Verify QA](assets/ipad-pro-11-m5/verify_qa.png) |

---

## Sub-Mode 1: `Preview`

### Interactive Controls
| Control | Type | Scope | Operation & Options | Downstream Effect |
| :--- | :--- | :--- | :--- | :--- |
| **Display Mode Picker** | Segmented (`IFC + Cloud` / `IFC Preview` / `Mesh` / `Cloud`) | All | Switches between combined overlay, BIM-only export preview, reconstructed triangle mesh, or raw cloud. | Lets you audit spatial alignment between points and IFC solids. |
| **Mesh Shading Picker** | Segmented (`Shaded` / `Textured` / `Wireframe`) | `Mesh` mode | Toggles untextured shaded mesh, baked UV `mesh_texture.jpg`, or wireframe triangles. | Verifies UV texture quality before OBJ/USDZ export. |
| **Point Cloud Display Drawer** | Collapsible Controls | All | Adjust Point Shading (`Color`, `Height`, `Confidence`, `Class`, `Deviation`), Point Size slider, Min Confidence, Floor Grid, and Holistic Topology Edges overlay. | Customizes 3D visual clarity without altering data. |
| **Read-Only Element Card → Edit** | Button | When element selected | Inspects IFC parameters safely in read-only mode; tapping **Edit** jumps directly to Tab 3 (`Model`). | Prevents accidental edits during QA sign-off. |

---

## Sub-Mode 2: `Measure`

### Interactive Controls
| Control | Type | Scope | Operation & Options | Downstream Effect |
| :--- | :--- | :--- | :--- | :--- |
| **Pick 3D Points** | Viewport Tap | `Measure` or Quick Ruler | Tap two 3D points to record exact Euclidean distance in `ft/in` or `m`. | Saved in `measurements.json` and included in upload manifests. |
| **Cancel Pending / Delete Row** | Buttons | All | Cancels a half-placed measurement or deletes a saved measurement. | Keeps callouts tidy for field screenshots. |

---

## Sub-Mode 3: `QA / LOA` (Exact Point-to-Triangle Accuracy & Coverage)

### Interactive Controls
| Control | Type | Scope | Operation & Options | Downstream Effect |
| :--- | :--- | :--- | :--- | :--- |
| **Trade Tolerance Picker** | Segmented (`USIBD` / `±5 mm` / `±1/2"` / `±15 mm`) | When Ref IFC attached | Uses official **USIBD LOA 10–50** brackets at 95% confidence or applies a custom trade punch-list tolerance. | Controls element pass/fail grading (`Verified` vs. `Out-of-Tolerance`). |
| **Run Scan-vs-BIM LOA & PoC QA** | Primary Button | When Ref IFC attached | Runs `DeviationLOAEngine.evaluate` using **exact analytical point-to-triangle distance** (Ericson §5.1.5) and Möller–Trumbore camera-ray occlusion testing against posed keyframes. | Saves `qa_report.json`, embeds `Pset_ScanToBIMAccuracy` into IFC4 exports, and generates a shareable CSV report. |
| **Show / Exit Deviation Heatmap** | Button | When Ref IFC attached | Computes compact 1-byte/point exact deviations and activates Metal's 5th **`Deviation`** shading mode. | Colors every point live in 3D: **Green `≤15 mm`**, **Yellow `15–50 mm`**, **Amber `50–100 mm`**, **Red `>100 mm`**, Slate = unmatched. |
| **Share LOA CSV Report** | `ShareLink` | After QA Run | Exports per-element `GlobalId`, `RMS`, `P95`, `LOA`, `PoC%`, and `Status` as CSV. | Ready for Excel, BIM 360, or QA submittals. |

### Informative / Read-Only Elements
| Indicator | Format / Units | What It Shows | Status / Threshold Meaning |
| :--- | :--- | :--- | :--- |
| **APS Automation Readiness** | `IFC` / `Ready` / `Infill` counts | Breakdown of elements ready for automated Revit/APS authoring vs. needing office infill. | Tracks pre-upload data completeness. |
| **Overall LOA Pill** | `LOA 50` .. `LOA 10` / `Below LOA 10` | Achieved USIBD accuracy grade at 95% confidence (`LOA 50 ≤ 1 mm`, `LOA 40 ≤ 5 mm`, `LOA 30 ≤ 15 mm`, `LOA 20 ≤ 50 mm`, `LOA 10 ≤ 100 mm`). | Honest full-face metric with zero sample-gap optimism. |
| **Global RMS / P95 & PoC%** | `XX.X / YY.Y mm`, `ZZ%` | Root-mean-square error, 95th-percentile error, and Percentage of Coverage. | Separates **Verified** (Green), **Out-of-Tolerance** (Orange), **Occluded** (Purple — blocked from camera), and **Truly Missing** (Red). |
