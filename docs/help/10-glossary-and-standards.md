---
id: glossary-and-standards
title: Glossary & Engineering Standards
screen: Reference
tab: glossary
order: 10
keywords: [glossary, rms, sigma, corner, loa, usibd, poc, wkt2, ifc4, step, ap242, iso 10303, buildingsmart, forma, revit, surfel, huber, icp]
summary: Reference definitions for RMS, σ_corner / σ_seam, USIBD LOA 10-50, Occlusion-Aware PoC, OGC WKT2, ISO 10303-21 (IFC4 + STEP AP242), and Survey-Fidelity invariants.
screenshots: []
---

# Glossary & Engineering Standards

| Term / Standard | Exact Meaning in Field Reality Capture |
| :--- | :--- |
| **Survey-Fidelity Invariant** | `raw_points.bin` is immutable and never smoothed or altered. Cleanup filters only remove unreliable points; `Reset Raw` always restores the original capture. |
| **RMS (Root Mean Square)** | Measures the *spread / fuzziness* of scan points perpendicular to a fitted surface plane: $\text{RMS} = \sqrt{\frac{1}{N}\sum d_i^2}$. Low RMS (`≤ 10 mm`) = crisp wall; high RMS (`> 30 mm`) = noisy or drifted band. |
| **Best-Fit Centroid Plane** | The centerline running down the middle of the fuzzy point band where signed residuals (`+d` and `-d`) average to `0`. |
| **$\sigma_{\text{corner}}$ / $\sigma_{\text{seam}}$** | Propagated analytical intersection uncertainty between two planes meeting at dihedral angle $\theta$: $\sigma = \sqrt{\text{RMS}_1^2 + \text{RMS}_2^2} / \sin\theta$. Qualifies corners and floor/ceiling seams as **Observed Tight**, **Anticipated (Occluded)**, or **Soft / Drifted**. |
| **USIBD LOA 10–50** | U.S. Institute of Building Documentation Level of Accuracy standard at 95% confidence: **LOA 50** (`≤ 1 mm`), **LOA 40** (`≤ 5 mm`), **LOA 30** (`≤ 15 mm`), **LOA 20** (`≤ 50 mm`), **LOA 10** (`≤ 100 mm`). Evaluated using exact analytical point-to-triangle distance. |
| **Occlusion-Aware PoC** | Percentage of Coverage on a Reference IFC mesh combined with Möller–Trumbore raycasting from posed keyframes to separate **Truly Missing** elements from **Occluded (Never Seen)** elements. |
| **ISO 10303-21 (`IFC4` & `STEP AP242`)** | Unified EXPRESS/STEP serialization standard shared by our `IFC4Exporter` (`.ifc` for Revit/Forma/Civil 3D) and `STEPAP242Exporter` (`.stp` for Fusion/Inventor) via a single `BIMAssemblyTree`. |
| **OGC WKT2 (`ISO 19162:2019`)** | First-class Well-Known Text v2 coordinate reference string carried in every `.pcscan`, `IfcMapConversion`, `LAS 1.4` VLR 2112, and `.wkt2` orthophoto sidecar. |
| **GSD (Ground Sampling Distance)** | Metric pixel scale (`5 mm/px`, `10 mm/px`, `20 mm/px`) encoded in 6-line `.pgw` / `.tfw` world files for true-scale CAD/Revit underlays. |
| **Huber Surfel Voxel** | Phase B live accumulator tracking running unit normal `n_avg` and variance, rejecting backface bleed (`dot < 0.35`) and damping outlier drift while weighting head-on passes by `cos²θ / d²`. |
