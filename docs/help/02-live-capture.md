---
id: live-capture
title: Screen 2 — Live Capture
screen: Live Capture
tab: capture
order: 2
keywords: [capture, lidar, rgb, arkit, roomplan, sweet spot, range, hygiene overlay, profile, mep, room, large, low light, worldmap, keyframes]
summary: Simultaneous Dual Camera + LiDAR scanning, Range Sweet-Spot coaching, Live Hygiene Overlay, and profile-tiered Phase B physics settings.
screenshots:
  - assets/ipad-pro-11-m5/capture.png
  - assets/iphone-18-pro/capture.png
---

# Screen 2 — Live Capture

`LiveCaptureView` orchestrates simultaneous **Wide 1× RGB + dToF LiDAR depth + `.meshWithClassification` + `RoomPlan` priors + posed keyframes** on Pro hardware, and provides a safe Demo Capture workflow on Simulator or non-LiDAR devices.

| iPad Pro 11-inch (M5) | iPhone 18 Pro |
| :---: | :---: |
| ![iPad Pro Capture](assets/ipad-pro-11-m5/capture.png) | ![iPhone Capture](assets/iphone-18-pro/capture.png) |

---

## Interactive Controls

| Control | Type | Scope | Operation & Options | Downstream Effect |
| :--- | :--- | :--- | :--- | :--- |
| **Capture Mode (`LiDAR Cloud` / `RoomPlan Pass` / `Object Capture`)** | Segmented Picker | LiDAR + RoomPlan / RealityKit Pro | **`RoomPlan Pass`** *(Stage 1 Envelope)* runs live `RoomCaptureView` + `RoomBuilder`, snapshots `ARWorldMap`, and **auto-authors IFC4 walls, floors, doors, windows, and casework** immediately on save. **`LiDAR Cloud`** *(Stage 2 MEP or standalone)* runs zero-copy `CVMetalTextureCache` + GPU `unprojectLiDARDepth` compute with `planeDetection = []` and can relocalize directly onto a RoomPlan `ARWorldMap` (`Add LiDAR MEP`). **`Object Capture`** runs `ObjectCaptureSession` + `PhotogrammetrySession` (`ObjectCaptureBridge`) sharing a writable `checkpointDirectory` for equipment skids/valves. | Produces either a unified `Envelope + LiDAR MEP` `.pcscan` bundle ready for IFC4/Revit/Forma, or standalone USDZ/checkpoint captures. |
| **Start / Pause / Resume** | Primary Capture Button | LiDAR Pro (or Demo) | Starts or pauses live voxel accumulation and keyframe capture. | Accumulates into `SpatialVoxelGrid` with `cos²θ / d²` Huber surfel weighting. |
| **Finish & Save (Live Readout & Stage 1 → Stage 2 Handoff)** | Action Button + Sheet | All | Tapping **Finish** immediately opens **`CaptureFinalizationHandoffView`** (`CaptureFinalizationState`) showing live step-by-step progress across all 3 capture modes (`ARWorldMap` lock, `RoomBuilder` beautification with a **4 s `Use Live Room Draft Now`** escape hatch, off-main-thread IFC4 shell materialization / voxel extraction). On Stage 1 `RoomPlan Pass` completion, offers **1-tap `Save & Start Stage 2 MEP LiDAR (1cm)`** (staying right in the room and relocalizing directly into the saved `ARWorldMap`), **`Save & Open in 3D IFC Viewer`**, or **`Discard & Rescan`**. | Eliminates silent processing waits and streamlines room envelope → dense MEP capture in one continuous walk. |
| **Cancel / Close** | Toolbar Button | All | Aborts the current capture session without writing a bundle. | Discards temporary buffers cleanly. |
| **Live Hygiene Overlay Toggle** | HUD Pill Toggle | LiDAR Pro | Switches live 3D overlay between **True RGB** (default) and **Convergence Heatmap** (Red = Tentative, Amber = Confirmed, Green = Converged). | Helps field techs visually spot under-scanned walls before leaving the room. |
| **Capture Settings** *(Gear)* | Sheet Button | All | Opens Capture Profile (`MEP 1cm`, `Room 2cm`, `Large 4cm`) and individual Phase B physics overrides (grazing angle, sensor rim mask, raw-vs-smoothed lag gate, auto-stitch on finish). | Controls live filtering density and noise rejection thresholds. |
| **Capture Keyframe** *(Camera)* | HUD Button | LiDAR Pro | Snaps a single-pass **Metric HEIC** keyframe embedding `AVDepthData` (`kCGImageAuxiliaryDataTypeDepth`) and camera-space gravity vector metadata (`.jpg` fallback if needed). | Reusable in `PhotogrammetrySession`, ReCap Photo, GPU `MeshTextureBaker`, ANE `VisionPriorAnalyzer`, and occlusion-aware PoC QA. |

---

## Informative / Read-Only Elements

| Indicator | Format / Units | What It Shows | Status / Threshold Meaning |
| :--- | :--- | :--- | :--- |
| **Range Sweet-Spot Pill** | `0.8–3.0 m` badge | Real-time median target distance to the surface in front of the LiDAR sensor. | **Green (`0.8–3.0 m`)** = optimal accuracy; **Amber (`<0.8 m` or `>3.5 m`)** = move back or step closer. |
| **Live Point & Voxel Counter** | `N pts` | Active fused voxel count in the current session. | Monitors room coverage and memory budget (16 bytes/point). |
| **Lighting / Ambient Lumens Guard** | `RGB Optimal` / `Low Light` | Evaluates ambient lighting for photogrammetry / UV texture baking. | Warns when too dark for textured mesh export while allowing unstructured LiDAR to continue. |
| **Thermal & Motion Gate Status** | Badge / Banner | Alerts if walking too fast (velocity gate) or via `ThermalPowerGovernor` across Low Power / `.fair` (30 FPS, drop mesh classification, torch ≤ 65%) / `.serious` (20 FPS, depth-only, torch ≤ 35%) / `.critical` (auto-pause + emergency voxel snapshot). | Proactively prevents iOS throttling crashes and protects long field walks. |
| **Profile-Tiered Physics Defaults** | Readout | `MEP 1cm`: `72°` grazing / `6%` rim / `3 cm` lag · `Room 2cm`: `75°` / `6%` / `4 cm` · `Large 4cm`: `77°` / `4%` / `6 cm`. | Directly suppresses grazing-angle smear and rim double-walls at capture time. |
