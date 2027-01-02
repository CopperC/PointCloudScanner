# Appendix A: Software Bill of Materials (SBOM)

*Last Generated:* `2027-01-02T06:28:32Z`  
*Application:* `PointCloudScanner` (`com.appdev.PointCloudScanner`, v1.0.0, iOS/iPadOS 18.0+)  
*Internal Geometry Kernel:* `RealityGeometryKernel` (`RealityGeometryCore`, `RealityGeometryIFC`, `RealityGeometryMedia`)  
*Third-Party Runtime Dependencies:* **0** (100% pure-Swift in-house exporters and geometry engine; Apple system SDKs only)

Machine-readable governance artifacts (kept separate from application source code):
- **CycloneDX 1.5 JSON:** [SBOM.cdx.json](sbom/SBOM.cdx.json)
- **SPDX 2.3 JSON:** [SBOM.spdx.json](sbom/SBOM.spdx.json)
- **Regeneration Script:** `scripts/generate_sbom.sh`

---

## A.1 First-Party Internal Swift Package (`RealityGeometryKernel`)

| Module | Version | Supplier | Scope | Purpose |
| :--- | :--- | :--- | :--- | :--- |
| `RealityGeometryCore` | `1.0.0` | AppDev (First-Party) | Local SwiftPM (`RealityGeometryKernel`) | Pure-Swift models, .pcscan bundle storage, voxel hygiene, WKT2/Helmert datum, topology graph, planar/MEP/auto-classify engines, synthetic QA |
| `RealityGeometryIFC` | `1.0.0` | AppDev (First-Party) | Local SwiftPM (`RealityGeometryKernel`) | Pure-Swift ISO 10303-21 IFC4 & STEP AP242 exporters, buildingSMART SQLite catalog validator, SHA-256 Forma/APS deliverable packager, and LAS 1.4, E57, PLY, USDZ, OBJ, XYZ, CSV, PTS, RCP I/O |
| `RealityGeometryMedia` | `1.0.0` | AppDev (First-Party) | Local SwiftPM (`RealityGeometryKernel`) | Cross-Apple (CoreGraphics/ImageIO/Vision) UV mesh texture baker, metric orthophoto engine, and on-device Vision prior analyzer |

## A.2 Runtime Dependencies (Apple First-Party OS Frameworks)

| Component | Version | Supplier | Scope | Purpose |
| :--- | :--- | :--- | :--- | :--- |
| `SwiftUI` | iOS 18.0+ / SDK 27.3 | Apple Inc. | First-party OS Framework | Apple UI framework for adaptive iOS and iPadOS interfaces |
| `UIKit` | iOS 18.0+ / SDK 27.3 | Apple Inc. | First-party OS Framework | iOS/iPadOS view hosting, gesture recognizers, thumbnail rendering, and device idiom APIs |
| `Metal` | iOS 18.0+ / SDK 27.3 | Apple Inc. | First-party OS Framework | GPU point cloud, lit/textured mesh, translucent plane, and wireframe rendering pipeline |
| `MetalKit` | iOS 18.0+ / SDK 27.3 | Apple Inc. | First-party OS Framework | MTKView rendering surface and Metal lifecycle delegate |
| `ARKit` | iOS 18.0+ / SDK 27.3 | Apple Inc. | First-party OS Framework | LiDAR sceneDepth/smoothedSceneDepth capture, .meshWithClassification, ARAnchor submaps, ARWorldMap resume, and keyframes |
| `RoomPlan` | iOS 18.0+ / SDK 27.3 | Apple Inc. | First-party OS Framework | Optional hybrid CapturedRoom neural priors for cabinetry/casework, appliances, and fixtures on LiDAR Pro devices |
| `Vision` | iOS 18.0+ / SDK 27.3 | Apple Inc. | First-party OS Framework | On-device Neural Engine FeaturePrint clustering, image classification, and OCR nameplate tags |
| `AVFoundation` | iOS 18.0+ / SDK 27.3 | Apple Inc. | First-party OS Framework | Rear LED torch control for dark mechanical rooms, closets, and plenums |
| `CoreGraphics` | iOS 18.0+ / SDK 27.3 | Apple Inc. | First-party OS Framework | UV atlas rasterization and thumbnail bitmap rendering |
| `ImageIO` | iOS 18.0+ / SDK 27.3 | Apple Inc. | First-party OS Framework | Lossless/JPEG decoding and upright EXIF orientation metadata preservation |
| `CoreImage` | iOS 18.0+ / SDK 27.3 | Apple Inc. | First-party OS Framework | JPEG encoding of posed high-resolution camera keyframes |
| `Accelerate` | iOS 18.0+ / SDK 27.3 | Apple Inc. | First-party OS Framework | Apple Silicon vector/linear algebra acceleration support |
| `CryptoKit` | iOS 18.0+ / SDK 27.3 | Apple Inc. | First-party OS Framework | SHA-256 integrity hashing for exported assets and upload manifests |
| `UniformTypeIdentifiers` | iOS 18.0+ / SDK 27.3 | Apple Inc. | First-party OS Framework | File type declarations for export and Files app import |
| `simd` | iOS 18.0+ / SDK 27.3 | Apple Inc. | First-party OS Framework | Hardware-accelerated 3D vector, matrix, and PCA plane math |
| `Foundation` | iOS 18.0+ / SDK 27.3 | Apple Inc. | First-party OS Framework | Binary I/O, JSON encoding, file management, and URLSession background uploads |
| `Observation` | iOS 18.0+ / SDK 27.3 | Apple Inc. | First-party OS Framework | Swift @Observable reactive state management |
| `SQLite3` | iOS 18.0+ / SDK 27.3 | Apple Inc. | First-party OS Framework | System SQLite3 + FTS5 engine querying bundled buildingSMART IFC4 & IFC4X3_ADD2 standard class and Pset catalog |

## A.3 Build & Quality Toolchain (Development Only — Not Shipped in App Binary)

| Tool | Version | Supplier | License | Distribution Scope |
| :--- | :--- | :--- | :--- | :--- |
| `Xcode` | `27.3 (27C47)` | Apple Inc. | Apple Xcode and Apple SDKs Agreement | Build / Dev only (not bundled) |
| `Swift` | `6.4.4` | Apple Inc. / Swift.org | Apache-2.0 | Build / Dev only (not bundled) |
| `XcodeGen` | `2.49.1` | Yonas Kolb | MIT | Build / Dev only (not bundled) |
| `xcbeautify` | `3.2.1` | Charles Pisciotta | MIT | Build / Dev only (not bundled) |
| `SwiftLint` | `0.65.1` | Realm / SwiftLint Contributors | MIT | Build / Dev only (not bundled) |
| `SwiftFormat` | `0.64.8` | Nick Lockwood | MIT | Build / Dev only (not bundled) |

## A.4 Bundled Open-Standards Reference Data

| Asset | Version | Authority | License | Contents |
| :--- | :--- | :--- | :--- | :--- |
| `Sources/Resources/ifc_catalog.sqlite` | `IFC4 ADD2 TC1` & `IFC4X3_ADD2` | buildingSMART International | CC BY-ND 4.0 (ISO 16739-1:2018 / ISO 16739-1:2024) | 1,652 standard entities (`776 IFC4` + `876 IFC4X3_ADD2`), 4,728 PredefinedTypes, 1,275 Pset/Qto definitions, and 6,720 properties |
