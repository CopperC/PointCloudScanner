# Hardware & Compute Optimization Roadmap

**Status:** All 3 Sprints Implemented & Verified  
**Primary Objective:** **Field Scan → Survey-Grade Geometry → Standardized IFC4 / IFC4X3 Objects & Parameters → Autodesk Forma / Revit + CAD-Agnostic Deliverables** (`IFC`, `STEP AP242`, `LAS`, `E57`, `USDZ`, `WKT2`)

Every item below maps a concrete Apple silicon optimization (ARKit, RealityKit / Object Capture, Metal, Neural Engine, Concurrency, Thermal/Power) directly to cleaner Scan-to-BIM geometry, richer automated IFC parameter infill, longer field endurance, and portable deliverables across Autodesk Forma, Revit, Civil 3D, Fusion/Inventor, and OpenBIM tools.

---

## Sprint 1 — P0 Immediate Stability, Precision & Field-Session Endurance

**Status:** Implemented & Verified  
**Estimated Effort:** ~1–2 hours (zero breaking changes)

| # | Optimization | Target Files | Concrete Change | AEC / IFC / Forma Deliverable Payoff |
| :-: | :--- | :--- | :--- | :--- |
| 1.1 | **Off-Main-Thread Export, Upload, Hygiene, Datum & Save** | `Sources/Upload/ScanUploadPipeline.swift`, `Sources/UI/Viewer/ScanViewerView+DeliverTab.swift`, `Sources/UI/Library/ScanLibraryViewModel+Hygiene.swift`, `Sources/UI/Library/ScanLibraryViewModel+DatumAndQA.swift`, `Sources/UI/Library/ScanLibraryViewModel.swift` | Offload `ScanUploadPackage.build`, Deliver exports/orthophotos, Integrity Auto-Cleanup, Submap Loop-Closure Stitch, Scan-to-BIM ICP alignment, Deviation/LOA QA, and `saveCapturedScan` off `@MainActor` via `Task.detached` or a dedicated background compute actor. | Eliminates multi-second UI freezes and watchdog crash risk when saving 400k–600k point scans, batch-authoring 50+ IFC elements, or packaging multi-format Forma / LAS / IFC / STEP deliverables. |
| 1.2 | **Demand-Driven Metal Viewport & Lock-Shared AR Camera Matrix** | `Sources/Rendering/MetalPointCloudView.swift`, `Sources/Rendering/PointCloudRenderer.swift`, `Sources/Capture/LiDARCaptureManager.swift` | Set `isPaused = true` and `enableSetNeedsDisplay = true` in `MetalPointCloudView` for offline `ScanViewerView`; gate `flagsBuffer` / `overlayLineBuffer` rebuilds with a dirty-hash; replace `@Observable liveARViewProjectionMatrix` (60 Hz SwiftUI churn) with an `OSAllocatedUnfairLock`-backed `SharedARCameraMatrix` read directly inside `draw(in:)`. | Stops idle 60 FPS GPU burn while editing Revit/IFC parameters, preserves battery on jobsite iPads/iPhones, and removes 60 Hz `@MainActor` frame overhead during live capture. |
| 1.3 | **ARKit Sensor Hygiene & Unflattened Scene Geometry** | `Sources/Capture/LiDARCaptureManager.swift`, `Sources/Capture/ARCameraBackgroundView.swift` | Set `config.planeDetection = []` (stops ARKit from flattening non-planar wall/MEP/trim detail into `ARMeshAnchor`); insert `.sceneDepth` alongside `.smoothedSceneDepth` only when `enableRawSmoothDisagreementGate` is enabled; harvest `ARMeshAnchor`s once on `stopCapture()`; early-out hidden `ARSCNView` wireframe rebuilds; eliminate the per-pixel `var neighbors: [Float] = []` heap allocation in `ingest(frame:)`. | Preserves sharp edges, pipe silhouettes, beveled jambs, and trim in Scene Geometry — producing lower wall RMS, fewer bad IFC extrusions, and more accurate Auto-Classify / Phase E constraint snaps. |
| 1.4 | **`ThermalPowerGovernor` (Tiered Degradation & Safety Snapshot)** | `Sources/Capture/LiDARCaptureManager.swift`, `Sources/Capture/CaptureFrameFilters.swift`, `Sources/UI/Capture/LiveCaptureView.swift` | Observe `ProcessInfo.thermalStateDidChangeNotification` and `NSProcessInfoPowerStateDidChange` with tiered mitigation: **`.fair`** / Low Power Mode (30 FPS, `stride ≥ 2`, `.mesh` dropping classification, torch ≤ `0.65`, auto-shutter `×1.5`, hide wireframe); **`.serious`** (20 FPS, `stride ≥ 3`, depth-only `sceneReconstruction = []`, torch ≤ `0.35`, manual shutter only, amber banner); **`.critical`** (auto-pause `ARSession`, torch off, emergency voxel snapshot to disk, red cooldown banner). | Prevents iOS from abruptly throttling GPU/ANE clocks mid-walk so field technicians can scan hot mechanical rooms for 15–20 minutes without dropped frames, drift, or lost scan data. |

---

## Sprint 2 — P1 Metal Zero-Copy Compute & Metric Photogrammetry Keyframes

**Status:** Implemented & Verified  
**Estimated Effort:** ~1–2 days

| # | Optimization | Target Files | Concrete Change | AEC / IFC / Forma Deliverable Payoff |
| :-: | :--- | :--- | :--- | :--- |
| 2.1 | **Single Zero-Copy `CVMetalTextureCache` View + `unprojectLiDARDepth` Compute Shader** | `Sources/Capture/LiDARCaptureManager.swift`, `Sources/Capture/ARCameraBackgroundView.swift`, `Sources/Rendering/Shaders.metal`, `Sources/Rendering/PointCloudRenderer.swift` | Replace dual `ARSCNView` + transparent `MTKView` with a single `MTKView` rendering `ARFrame.capturedImage` zero-copy via `CVMetalTextureCache` (BT.709 YCbCr→RGB). Run depth unprojection, rim mask, confidence, raw/smooth temporal guard, 4-neighbor flying-pixel filter, normal/`cosIncidence` estimation, and YCbCr sampling inside an `MTLComputeCommandEncoder` kernel emitting compacted `WorldSample` structs into a `.storageModeShared` buffer. | Eliminates `ARFrame` retention across async CPU queues (zero camera buffer-pool starvation), halves full-screen compositor fill rate, and frees ~8–12× CPU headroom for denser 1 cm MEP capture of pipes, conduits, and hangers. |
| 2.2 | **Single-Pass Metric HEIC Keyframes (Depth + Gravity Auxiliary Data)** | `Sources/Capture/LiDARCaptureManager.swift` | Upgrade `captureKeyframePhoto` from double-encoded 8-bit JPEG (`ciContext.jpegRepresentation` + `applyEXIFOrientation`) to single-pass **`UTType.heic`** via `CGImageDestination`, embedding `AVDepthData` (`kCGImageAuxiliaryDataTypeDepth`) and gravity metadata derived from `frame.camera.transform` whenever `frame.sceneDepth` is available (retaining `.jpg` fallback only when exporting to legacy consumers). | Every posed field photo carries native real-world metric scale and gravity orientation — reusable directly in `PhotogrammetrySession`, Autodesk ReCap Photo, Forma pipelines, and third-party photogrammetry tools without custom JSON sidecars. |

---

## Sprint 3 — P1/P2 Equipment Object Capture (`STEP`/MCAD Bridge), GPU UV Baker & ANE Pinning

**Status:** Implemented & Verified  
**Estimated Effort:** ~2–3 days

| # | Optimization | Target Files | Concrete Change | AEC / IFC / Forma Deliverable Payoff |
| :-: | :--- | :--- | :--- | :--- |
| 3.1 | **`CaptureSessionMode.objectCapture` (`ObjectCaptureSession` + `PhotogrammetrySession`)** | `Sources/Capture/LiDARCaptureManager.swift`, `Sources/UI/Capture/LiveCaptureView.swift` (plus new `ObjectCaptureBridge.swift`) | Add an Object Capture mode passing a shared writable `checkpointDirectory` to both `ObjectCaptureSession.Configuration` and `PhotogrammetrySession.Configuration`, toggling `isOverCaptureEnabled` for macOS/cloud offload vs. respecting `maximumNumberOfInputImages` on-device, gating capture via async `feedback` and `cameraTracking` streams, and calling `pause()` / `resume()` when inactive. Also remove the dead `enableRoomPlanHybrid` toggle in `LiveCaptureView.swift`. | Produces watertight, millimeter-accurate textured `USDZ` / `OBJ` models for mechanical skids, pumps, valves, and electrical switchgear — bridging room-scale LiDAR IFC elements to manufactured MCAD (`STEP AP242` / Fusion / Inventor) components anchored to the same OGC `WKT2` CRS. |
| 3.2 | **GPU Render-to-Texture `MeshTextureBaker`** | `Sources/RealityGeometryMedia/MeshTextureBaker.swift` *(or app Metal helper)* | Replace CPU software rasterization (up to 40k triangles pixel-by-pixel) with an offscreen Metal render-to-texture pass into a `1024×1024` `MTLTexture` sampling bound keyframe `MTLTexture`s. | Cuts UV texture baking from seconds to `<30 ms`, making textured mesh deliverables practical on-site in the field before upload to Forma or OpenBIM viewers. |
| 3.3 | **Thumbnail-Decoded, ANE-Pinned `VisionPriorAnalyzer`** | `RealityGeometryKernel/Sources/RealityGeometryMedia/VisionPriorAnalyzer.swift` | Replace full 12 MP `CGImageSourceCreateImageAtIndex` decode with `CGImageSourceCreateThumbnailAtIndex` (`kCGImageSourceThumbnailMaxPixelSize: 1024`, ~10× lower RAM) and pin Vision requests (`VNGenerateImageFeaturePrintRequest`, `VNClassifyImageRequest`) to `.neuralEngine` via `setComputeDevice(_:for:)` on iOS 17+ / macOS 14+. | Faster, lower-memory on-device OCR/tag extraction and equipment/casework recognition — populating more IFC attributes automatically so elements reach **"BIM Data Ready"** before entering Forma Data Management or APS Revit automation. |

---

## Related Tagged Future Items

- **MCAD / `STEP AP242` ↔ `IFC4` Parametric Unification:** Keep manufactured assemblies (fasteners, plates, valves, door hardware) and AEC spatial elements (`IfcWall`, `IfcDoor`, `IfcPipeSegment`) aligned on one shared organizational & coordinate standard (`OGC WKT2`).
- **Forma Data Management / Autodesk Platform Services (APS) Direct Cloud Connector:** Native cloud handoff carrying verified `IFC4` / `IFC4X3_ADD2` models, `crs.wkt2`, metric HEIC keyframes, and SHA-256 manifests so APS automations can author native Revit elements and feed the AEC Data Model.
