---
id: getting-started
title: Getting Started & Device Tiers
screen: Overview
tab: overview
order: 0
keywords: [hardware, lidar, iphone, ipad, ipad mini, gestures, shortcuts, workflow, overview]
summary: Hardware tier support, 3D viewport gestures, iPad keyboard shortcuts, and the 6-stage Capture-to-Deliver workflow.
screenshots:
  - assets/ipad-pro-11-m5/library.png
  - assets/iphone-18-pro/library.png
  - assets/ipad-mini-a20-pro/library.png
---

# Getting Started & Device Tiers

**Field Reality Capture (`PointCloudScanner`)** is a native universal **iOS / iPadOS 18.0+** spatial capture and pre-export **IFC4 / STEP AP242** BIM authoring platform built for AEC field technicians, surveyors, VDC coordinators, and MEP installers.

---

## 1. End-to-End Field Workflow

```text
Capture → Hygiene → Datum → Model → Verify → Deliver
```

1. **Capture** — Acquire physics-filtered LiDAR + 12 MP RGB + posed keyframes (`.pcscan` bundle).
2. **Hygiene (`⌘1`)** — Inspect capture quality, run 1-tap Submap Loop-Closure Stitch, clean noise (0 raw XYZ mutated), crop, and bake mesh textures.
3. **Datum (`⌘2`)** — Anchor in OGC WKT2 (`ISO 19162:2019`), pick survey control points, and align to a 3D Reference IFC via PCA + Point-to-Plane ICP.
4. **Model (`⌘3`)** — Author standardized buildingSMART IFC4 elements (26 factory classes), run Phase E Plumb/Parallel/Seam snaps with RMS cross-check, and bulk-edit Revit parameters.
5. **Verify (`⌘4`)** — Preview IFC + Cloud + Mesh, measure in `ft/in` or `m`, run exact point-to-triangle USIBD LOA 10–50 & Occlusion-Aware PoC QA, and inspect the 3D Deviation Heatmap.
6. **Deliver (`⌘5`)** — Export 10 pure-Swift formats (`IFC4`, `STEP AP242`, `E57`, `LAS 1.4`, `PLY`, `USDZ`, `OBJ`, `XYZ`, `CSV`), generate true-scale 2D metric orthophotos (`.png`/`.pgw`/`.wkt2`), and package SHA-256 verified uploads.

---

## 2. Supported Apple Device Classes

| Device Class | Example Hardware | Primary Role | Layout Behavior |
| :--- | :--- | :--- | :--- |
| **Tier 1 — Pro LiDAR Handheld** | iPhone 12 Pro – 18 Pro Max | Live Dual Camera + LiDAR field capture, quick hygiene & punch lists | Compact portrait layout with bottom tool dock |
| **Tier 1 — Pro Tablet** | iPad Pro (2020 – M5) | Full field capture + docked 3D split-view authoring & QA | `NavigationSplitView` + side-by-side 3D canvas & Inspector (`≥ 680 pt` detail width) |
| **Tier 2 — Authoring Tablet** | iPad mini (6 / A17 / A20 Pro), iPad Air, standard iPad | Portable BIM data authoring, 3rd-party `.las`/`.e57`/`.rcp` review, bulk IFC editing | Adaptive layout with 1-tap **Import Cloud** & **IFC Templates** |

---

## 3. 3D Viewport Gestures & iPad Keyboard Shortcuts

### Touch & Trackpad Gestures
| Gesture | Action |
| :--- | :--- |
| **1-Finger Drag** | Orbit camera around target |
| **2-Finger Drag** | Pan / translate camera target |
| **Pinch / Trackpad Scroll** | Zoom in / out |
| **Double-Tap** | Fit entire scan into viewport |
| **Single-Tap** | Pick 3D point (Ruler / Plane / Control Point) or select IFC element |

### iPad Hardware Keyboard Shortcuts
| Shortcut | Action |
| :--- | :--- |
| **`⌘1`** | Switch to Tab 1: **Hygiene** |
| **`⌘2`** | Switch to Tab 2: **Datum** |
| **`⌘3`** | Switch to Tab 3: **Model** |
| **`⌘4`** | Switch to Tab 4: **Verify** |
| **`⌘5`** | Switch to Tab 5: **Deliver** |
| **`⌘F`** | Fit point cloud to viewport |
| **`⌘I`** | Toggle right Inspector sidebar |
| **`⌘T`** | Open Contracted IFC Schema Templates |
