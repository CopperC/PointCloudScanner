# Scan Capture & Hygiene Specification

## 1. Survey-Fidelity Invariant

> **Immutable Raw Record:** `raw_points.bin` is NEVER modified by cleanup, cropping, coarsening, or post-capture submap stitching. Every automated hygiene stage either (a) filters out low-reliability samples without mutating surviving XYZ coordinates (`IntegrityAutoCleaner`), or (b) records recoverable pose adjustments in `edited_points.bin` with one-tap `Reset Raw`.

---

## 2. Live Capture Pipeline (Implemented in Phase 0 / Unified Capture)

Located in `Sources/Capture/LiDARCaptureManager.swift`, `Sources/Capture/CaptureFrameFilters.swift`, and `RealityGeometryCore/02_Hygiene/SpatialVoxelGrid.swift`:

- **Simultaneous Dual-Sensor Capture:** ARKit Wide `1×` RGB + dToF LiDAR depth (`sceneDepth` / `smoothedSceneDepth`) + `.meshWithClassification` on LiDAR Pro hardware.
- **Velocity & Pose-Delta Gates:** Skips frames exceeding linear/angular motion thresholds (preventing smear) and skips redundant stationary frames until heartbeat interval.
- **4-Neighbor Flying-Pixel Rejection:** Strips depth-discontinuity silhouettes along foreground pipes, conduits, and doorframes.
- **Thermal Stride Scaling:** Automatically relaxes depth stride under `.serious`/`.critical` thermal states.
- **Inverse-Distance Confidence Weighting:** `w = confidenceFactor / max(0.25, depth)²`.
- **Free-Space Ray Carving:** Erodes stale/tentative front-layer ghost voxels strictly inside empty air corridors during live overscanning.
- **`ARAnchor` Submaps & Observation Hygiene:** Tags voxels to `2 m`-spaced `ARAnchor` submaps for live loop-closure realignment and classifies voxels `Tentative → Confirmed → Converged`.
- **Low-Light Untextured Guard:** Warns when ambient lumens drop below RGB threshold and flags `CaptureQualitySummary.isTexturedMeshEligible`.
- **Upright EXIF Posed Keyframes & `ARWorldMap` Resume:** Preserves exact sensor pixel coordinates for UV texture baking while rendering upright in UI.

---

## 3. Phase B Locked Physics Upgrades (Next Milestone)

These 6 upgrades are approved for **Phase B**, targeting the `65–107 mm` wall/floor RMS observed on the first real `iPhone 17 Pro Max` field scan (`FieldScans/C2D90946-154B-467A-89D4-F7D12BFC7A14.pcscan`):

### B.1 Profile-Tiered Physics Gates (ON by default, individually overridable)

| Profile | Max Grazing Angle (`cos θ` floor) | Sensor Rim Mask | Raw vs. Smooth Temporal Lag Gate |
| :--- | :---: | :---: | :---: |
| **`MEP 1cm`** | `> 72°` (`cos θ < 0.309`) | `6%` border | `max(0.03 m, 0.02 · d)` |
| **`Room 2cm`** | `> 75°` (`cos θ < 0.259`) | `6%` border | `max(0.04 m, 0.025 · d)` |
| **`Large 4cm`** | `> 77°` (`cos θ < 0.225`) | `4%` border | `max(0.06 m, 0.03 · d)` |

### B.2 `cos²θ / d²` Incidence Weighting
Estimate local surface normal `n = normalize(∂P/∂u × ∂P/∂v)` from depth-map 4-neighbors; weight surviving samples by `w = confFactor · cos²θ / max(0.25, d)²` so head-on perpendicular passes dominate oblique grazing passes.

### B.3 Raw vs. Smoothed Depth Disagreement Gate
Compare `frame.sceneDepth` against `frame.smoothedSceneDepth` per pixel to suppress temporal edge drag and multipath glass/mirror artifacts (reject when difference exceeds profile lag gate or when raw confidence is `0` while smoothed remains `≥ 1`).

### B.4 Depth-Map Sensor Rim Vignette Mask
Mask out the outer border (`4–6%` per profile) where lens distortion and upsampling extrapolation widen room-edge double-walls, plus radial center-preference factor `1 - 0.35 · r²`.

### B.5 Huber / Normal-Consistent Surfel Voxel Accumulator
Extend `VoxelAccumulator` with running unit normal `n_avg` and Welford variance `M2`. Once `Confirmed`:
- Reject backface/opposite-wall bleed (`dot(n_new, n_avg) < 0.35`).
- Apply Huber weight decay when incoming residual exceeds `1.5 × voxelSize`.

### B.6 1-Tap Submap Loop-Closure ICP Stitch & Live Coaching HUD
- Preserve untouched `raw_points.bin`.
- Expose **Submap Loop-Closure ICP Stitch** as a 1-tap action in **Tab 1 (`Hygiene`)** with Before/After wall RMS readout and `Reset Raw` (plus opt-in Auto-Stitch on Finish).
- Add a compact **Range Sweet-Spot (`0.8–3.0 m`)** indicator and a **1-tap Live Hygiene Overlay toggle** (`True RGB` default ↔ Convergence Red/Amber/Green) in `LiveCaptureView`.
