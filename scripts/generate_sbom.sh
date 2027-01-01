#!/usr/bin/env bash
set -euo pipefail

# Generates governance-ready CycloneDX 1.5 JSON, SPDX 2.3 JSON, and a Markdown
# SBOM Appendix tucked under docs/appendices/sbom/ covering BOTH
# PointCloudScanner (app shell) and RealityGeometryKernel (first-party local Swift Package).

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
KERNEL_DIR="${PROJECT_DIR}/../RealityGeometryKernel"
SBOM_DIR="${PROJECT_DIR}/docs/appendices/sbom"
mkdir -p "${SBOM_DIR}"

CDX_FILE="${SBOM_DIR}/SBOM.cdx.json"
SPDX_FILE="${SBOM_DIR}/SBOM.spdx.json"
APPENDIX_MD="${PROJECT_DIR}/docs/appendices/SBOM_APPENDIX.md"

export PATH="/opt/homebrew/bin:${PATH}"

TIMESTAMP="$(date -u +"%Y-%m-%dT%H:%M:%SZ")"
SERIAL_UUID="$(uuidgen | tr '[:upper:]' '[:lower:]')"

XCODE_VER="$(xcodebuild -version 2>/dev/null | awk '/Xcode/{print $2}' || echo 'unknown')"
XCODE_BUILD="$(xcodebuild -version 2>/dev/null | awk '/Build version/{print $3}' || echo 'unknown')"
SWIFT_VER="$(swift --version 2>/dev/null | sed -n 's/.*Apple Swift version \([0-9.]*\).*/\1/p' | head -n 1 || echo 'unknown')"
XCODEGEN_VER="$(xcodegen --version 2>/dev/null | awk '{print $NF}' || echo 'not-installed')"
XCBEAUTIFY_VER="$(xcbeautify --version 2>/dev/null | head -n 1 || echo 'not-installed')"
SWIFTLINT_VER="$(swiftlint version 2>/dev/null | head -n 1 || echo 'not-installed')"
SWIFTFORMAT_VER="$(swiftformat --version 2>/dev/null | head -n 1 || echo 'not-installed')"

python3 - "${CDX_FILE}" "${SPDX_FILE}" "${APPENDIX_MD}" "${TIMESTAMP}" "${SERIAL_UUID}" \
  "${XCODE_VER}" "${XCODE_BUILD}" "${SWIFT_VER}" \
  "${XCODEGEN_VER}" "${XCBEAUTIFY_VER}" "${SWIFTLINT_VER}" "${SWIFTFORMAT_VER}" \
  "${PROJECT_DIR}" "${KERNEL_DIR}" <<'PY'
import json
import os
import sys

(
    cdx_file,
    spdx_file,
    appendix_md,
    timestamp,
    serial_uuid,
    xcode_ver,
    xcode_build,
    swift_ver,
    xcodegen_ver,
    xcbeautify_ver,
    swiftlint_ver,
    swiftformat_ver,
    project_dir,
    kernel_dir,
) = sys.argv[1:15]

internal_modules = [
    ("RealityGeometryCore", "Pure-Swift models, .pcscan bundle storage, voxel hygiene, WKT2/Helmert datum, topology graph, planar/MEP/auto-classify engines, synthetic QA"),
    ("RealityGeometryIFC", "Pure-Swift ISO 10303-21 IFC4 & STEP AP242 exporters, buildingSMART SQLite catalog validator, SHA-256 Forma/APS deliverable packager, and LAS 1.4, E57, PLY, USDZ, OBJ, XYZ, CSV, PTS, RCP I/O"),
    ("RealityGeometryMedia", "Cross-Apple (CoreGraphics/ImageIO/Vision) UV mesh texture baker, metric orthophoto engine, and on-device Vision prior analyzer"),
]

apple_frameworks = [
    ("SwiftUI", "Apple UI framework for adaptive iOS and iPadOS interfaces"),
    ("UIKit", "iOS/iPadOS view hosting, gesture recognizers, thumbnail rendering, and device idiom APIs"),
    ("Metal", "GPU point cloud, lit/textured mesh, translucent plane, and wireframe rendering pipeline"),
    ("MetalKit", "MTKView rendering surface and Metal lifecycle delegate"),
    ("ARKit", "LiDAR sceneDepth/smoothedSceneDepth capture, .meshWithClassification, ARAnchor submaps, ARWorldMap resume, and keyframes"),
    ("RoomPlan", "Optional hybrid CapturedRoom neural priors for cabinetry/casework, appliances, and fixtures on LiDAR Pro devices"),
    ("Vision", "On-device Neural Engine FeaturePrint clustering, image classification, and OCR nameplate tags"),
    ("AVFoundation", "Rear LED torch control for dark mechanical rooms, closets, and plenums"),
    ("CoreGraphics", "UV atlas rasterization and thumbnail bitmap rendering"),
    ("ImageIO", "Lossless/JPEG decoding and upright EXIF orientation metadata preservation"),
    ("CoreImage", "JPEG encoding of posed high-resolution camera keyframes"),
    ("Accelerate", "Apple Silicon vector/linear algebra acceleration support"),
    ("CryptoKit", "SHA-256 integrity hashing for exported assets and upload manifests"),
    ("UniformTypeIdentifiers", "File type declarations for export and Files app import"),
    ("simd", "Hardware-accelerated 3D vector, matrix, and PCA plane math"),
    ("Foundation", "Binary I/O, JSON encoding, file management, and URLSession background uploads"),
    ("Observation", "Swift @Observable reactive state management"),
    ("SQLite3", "System SQLite3 + FTS5 engine querying bundled buildingSMART IFC4 & IFC4X3_ADD2 standard class and Pset catalog"),
]

dev_tools = [
    ("Xcode", f"{xcode_ver} ({xcode_build})", "Apple Inc.", "LicenseRef-Apple-Xcode-SDK", "Apple Xcode and Apple SDKs Agreement", "https://developer.apple.com/xcode/"),
    ("Swift", swift_ver, "Apple Inc. / Swift.org", "Apache-2.0", "Apache-2.0", "https://swift.org"),
    ("XcodeGen", xcodegen_ver, "Yonas Kolb", "MIT", "MIT", "https://github.com/yonaskolb/XcodeGen"),
    ("xcbeautify", xcbeautify_ver, "Charles Pisciotta", "MIT", "MIT", "https://github.com/cpisciotta/xcbeautify"),
    ("SwiftLint", swiftlint_ver, "Realm / SwiftLint Contributors", "MIT", "MIT", "https://github.com/realm/SwiftLint"),
    ("SwiftFormat", swiftformat_ver, "Nick Lockwood", "MIT", "MIT", "https://github.com/nicklockwood/SwiftFormat"),
]

third_party_pins = []
for candidate in [
    os.path.join(project_dir, "Package.resolved"),
    os.path.join(kernel_dir, "Package.resolved"),
    os.path.join(project_dir, "PointCloudScanner.xcodeproj", "project.xcworkspace", "xcshareddata", "swiftpm", "Package.resolved"),
]:
    if os.path.isfile(candidate):
        with open(candidate, "r", encoding="utf-8") as fh:
            resolved = json.load(fh)
        for pin in resolved.get("pins", []):
            state = pin.get("state", {})
            third_party_pins.append({
                "identity": pin.get("identity", "unknown"),
                "version": state.get("version") or state.get("revision", "unknown"),
                "location": pin.get("location", ""),
            })

# --- 1. CycloneDX 1.5 JSON ---
cdx_components = []
cdx_dep_refs = []

for name, desc in internal_modules:
    ref = f"pkg:swift/internal/{name}@1.0.0"
    cdx_dep_refs.append(ref)
    cdx_components.append({
        "type": "library",
        "bom-ref": ref,
        "name": name,
        "version": "1.0.0",
        "scope": "required",
        "supplier": {"name": "First-Party Internal (AppDev)"},
        "description": desc,
        "properties": [
            {"name": "governance:category", "value": "first-party-internal-swiftpm"},
            {"name": "governance:package", "value": "RealityGeometryKernel"},
            {"name": "governance:bundled-in-ipa", "value": "true"},
        ],
    })

for name, desc in apple_frameworks:
    ref = f"pkg:apple-sdk/{name.lower()}@ios-27.3"
    cdx_dep_refs.append(ref)
    cdx_components.append({
        "type": "framework",
        "bom-ref": ref,
        "name": name,
        "version": "iOS 18.0+ / SDK 27.3",
        "scope": "required",
        "supplier": {"name": "Apple Inc."},
        "description": desc,
        "licenses": [{"license": {"name": "Apple SDK License Agreement"}}],
        "properties": [
            {"name": "governance:category", "value": "first-party-os-framework"},
            {"name": "governance:bundled-in-ipa", "value": "false"},
        ],
    })

for pin in third_party_pins:
    ref = f"pkg:swift/{pin['identity']}@{pin['version']}"
    cdx_dep_refs.append(ref)
    cdx_components.append({
        "type": "library",
        "bom-ref": ref,
        "name": pin["identity"],
        "version": pin["version"],
        "scope": "required",
        "purl": ref,
        "externalReferences": [{"type": "vcs", "url": pin["location"]}] if pin["location"] else [],
        "properties": [
            {"name": "governance:category", "value": "third-party-swiftpm"},
            {"name": "governance:bundled-in-ipa", "value": "true"},
        ],
    })

for name, ver, supplier, spdx_id, lic_name, url in dev_tools:
    ref = f"pkg:generic/{name.lower()}@{ver.split(' ')[0]}"
    cdx_components.append({
        "type": "application",
        "bom-ref": ref,
        "name": name,
        "version": ver,
        "scope": "excluded",
        "supplier": {"name": supplier},
        "licenses": [{"license": {"id": spdx_id}}] if spdx_id in ("MIT", "Apache-2.0") else [{"license": {"name": lic_name}}],
        "externalReferences": [{"type": "website", "url": url}],
        "properties": [
            {"name": "governance:category", "value": "build-and-dev-toolchain"},
            {"name": "governance:bundled-in-ipa", "value": "false"},
        ],
    })

app_ref = "pkg:ios/com.appdev.PointCloudScanner@1.0.0"
cdx_bom = {
    "$schema": "http://cyclonedx.org/schema/bom-1.5.schema.json",
    "bomFormat": "CycloneDX",
    "specVersion": "1.5",
    "serialNumber": f"urn:uuid:{serial_uuid}",
    "version": 1,
    "metadata": {
        "timestamp": timestamp,
        "tools": [{"vendor": "PointCloudScanner", "name": "generate_sbom.sh", "version": "1.2.0"}],
        "component": {
            "type": "application",
            "bom-ref": app_ref,
            "name": "PointCloudScanner",
            "version": "1.0.0",
            "description": "Universal iOS & iPadOS AEC Field Reality Capture app shell powered by first-party RealityGeometryKernel.",
            "properties": [
                {"name": "ios:bundle-identifier", "value": "com.appdev.PointCloudScanner"},
                {"name": "ios:deployment-target", "value": "18.0"},
                {"name": "ios:device-families", "value": "iPhone,iPad"},
                {"name": "governance:third-party-runtime-dependencies", "value": str(len(third_party_pins))},
                {"name": "governance:internal-kernel-package", "value": "RealityGeometryKernel (Core, IFC, Media)"},
                {"name": "governance:exporters-implementation", "value": "pure-swift-in-house (PLY Binary/ASCII, LAS 1.4, E57, USDZ, OBJ, XYZ, CSV, IFC4, STEP AP242)"},
            ],
        },
    },
    "components": cdx_components,
    "dependencies": [{"ref": app_ref, "dependsOn": cdx_dep_refs}],
}

with open(cdx_file, "w", encoding="utf-8") as fh:
    json.dump(cdx_bom, fh, indent=2)
    fh.write("\n")

# --- 2. SPDX 2.3 JSON ---
spdx_packages = [
    {
        "SPDXID": "SPDXRef-Application-PointCloudScanner",
        "name": "PointCloudScanner",
        "versionInfo": "1.0.0",
        "downloadLocation": "NOASSERTION",
        "filesAnalyzed": False,
        "primaryPackagePurpose": "APPLICATION",
        "licenseConcluded": "NOASSERTION",
        "licenseDeclared": "NOASSERTION",
        "copyrightText": "NOASSERTION",
    }
]
spdx_relationships = [
    {
        "spdxElementId": "SPDXRef-DOCUMENT",
        "relationshipType": "DESCRIBES",
        "relatedSpdxElement": "SPDXRef-Application-PointCloudScanner",
    }
]

for name, desc in internal_modules:
    spdx_id = f"SPDXRef-InternalSwiftPM-{name}"
    spdx_packages.append({
        "SPDXID": spdx_id,
        "name": name,
        "versionInfo": "1.0.0",
        "supplier": "Organization: AppDev (First-Party Internal)",
        "downloadLocation": "NOASSERTION",
        "filesAnalyzed": False,
        "primaryPackagePurpose": "LIBRARY",
        "licenseConcluded": "NOASSERTION",
        "licenseDeclared": "NOASSERTION",
        "copyrightText": "NOASSERTION",
        "comment": desc,
    })
    spdx_relationships.append({
        "spdxElementId": "SPDXRef-Application-PointCloudScanner",
        "relationshipType": "STATIC_LINK",
        "relatedSpdxElement": spdx_id,
    })

for name, desc in apple_frameworks:
    spdx_id = f"SPDXRef-AppleSDK-{name}"
    spdx_packages.append({
        "SPDXID": spdx_id,
        "name": name,
        "versionInfo": "iOS 18.0+ / SDK 27.3",
        "supplier": "Organization: Apple Inc.",
        "downloadLocation": "NOASSERTION",
        "filesAnalyzed": False,
        "primaryPackagePurpose": "FRAMEWORK",
        "licenseConcluded": "LicenseRef-Apple-Xcode-SDK",
        "licenseDeclared": "LicenseRef-Apple-Xcode-SDK",
        "copyrightText": "Copyright Apple Inc.",
        "comment": desc,
    })
    spdx_relationships.append({
        "spdxElementId": "SPDXRef-Application-PointCloudScanner",
        "relationshipType": "DYNAMIC_LINK",
        "relatedSpdxElement": spdx_id,
    })

for name, ver, supplier, spdx_lic, _, url in dev_tools:
    spdx_id = f"SPDXRef-BuildTool-{name}"
    spdx_packages.append({
        "SPDXID": spdx_id,
        "name": name,
        "versionInfo": ver,
        "supplier": f"Organization: {supplier}",
        "downloadLocation": url,
        "filesAnalyzed": False,
        "primaryPackagePurpose": "APPLICATION",
        "licenseConcluded": spdx_lic,
        "licenseDeclared": spdx_lic,
        "copyrightText": "NOASSERTION",
    })
    spdx_relationships.append({
        "spdxElementId": "SPDXRef-Application-PointCloudScanner",
        "relationshipType": "BUILD_TOOL_OF",
        "relatedSpdxElement": spdx_id,
    })

spdx_doc = {
    "spdxVersion": "SPDX-2.3",
    "dataLicense": "CC0-1.0",
    "SPDXID": "SPDXRef-DOCUMENT",
    "name": "PointCloudScanner-RealityGeometryKernel-1.0.0-SBOM",
    "documentNamespace": f"https://appdev.local/spdx/PointCloudScanner/{serial_uuid}",
    "creationInfo": {
        "created": timestamp,
        "creators": ["Tool: PointCloudScanner-generate_sbom.sh-1.2.0"],
    },
    "hasExtractedLicensingInfos": [
        {
            "licenseId": "LicenseRef-Apple-Xcode-SDK",
            "name": "Apple Xcode and Apple SDKs Agreement",
            "extractedText": "Governed by the Apple Xcode and Apple SDKs License Agreement.",
        }
    ],
    "packages": spdx_packages,
    "relationships": spdx_relationships,
}

with open(spdx_file, "w", encoding="utf-8") as fh:
    json.dump(spdx_doc, fh, indent=2)
    fh.write("\n")

# --- 3. Human-Readable Help Docs Appendix ---
internal_rows = "\n".join(f"| `{name}` | `1.0.0` | AppDev (First-Party) | Local SwiftPM (`RealityGeometryKernel`) | {desc} |" for name, desc in internal_modules)
fw_rows = "\n".join(f"| `{name}` | iOS 18.0+ / SDK 27.3 | Apple Inc. | First-party OS Framework | {desc} |" for name, desc in apple_frameworks)
tool_rows = "\n".join(f"| `{name}` | `{ver}` | {supplier} | {lic_name} | Build / Dev only (not bundled) |" for name, ver, supplier, _, lic_name, _ in dev_tools)

appendix_text = f"""# Appendix A: Software Bill of Materials (SBOM)

*Last Generated:* `{timestamp}`  
*Application:* `PointCloudScanner` (`com.appdev.PointCloudScanner`, v1.0.0, iOS/iPadOS 18.0+)  
*Internal Geometry Kernel:* `RealityGeometryKernel` (`RealityGeometryCore`, `RealityGeometryIFC`, `RealityGeometryMedia`)  
*Third-Party Runtime Dependencies:* **{len(third_party_pins)}** (100% pure-Swift in-house exporters and geometry engine; Apple system SDKs only)

Machine-readable governance artifacts (kept separate from application source code):
- **CycloneDX 1.5 JSON:** [SBOM.cdx.json](sbom/SBOM.cdx.json)
- **SPDX 2.3 JSON:** [SBOM.spdx.json](sbom/SBOM.spdx.json)
- **Regeneration Script:** `scripts/generate_sbom.sh`

---

## A.1 First-Party Internal Swift Package (`RealityGeometryKernel`)

| Module | Version | Supplier | Scope | Purpose |
| :--- | :--- | :--- | :--- | :--- |
{internal_rows}

## A.2 Runtime Dependencies (Apple First-Party OS Frameworks)

| Component | Version | Supplier | Scope | Purpose |
| :--- | :--- | :--- | :--- | :--- |
{fw_rows}

## A.3 Build & Quality Toolchain (Development Only — Not Shipped in App Binary)

| Tool | Version | Supplier | License | Distribution Scope |
| :--- | :--- | :--- | :--- | :--- |
{tool_rows}

## A.4 Bundled Open-Standards Reference Data

| Asset | Version | Authority | License | Contents |
| :--- | :--- | :--- | :--- | :--- |
| `Sources/Resources/ifc_catalog.sqlite` | `IFC4 ADD2 TC1` & `IFC4X3_ADD2` | buildingSMART International | CC BY-ND 4.0 (ISO 16739-1:2018 / ISO 16739-1:2024) | 1,652 standard entities (`776 IFC4` + `876 IFC4X3_ADD2`), 4,728 PredefinedTypes, 1,275 Pset/Qto definitions, and 6,720 properties |
"""

with open(appendix_md, "w", encoding="utf-8") as fh:
    fh.write(appendix_text)

print(f"Generated CycloneDX ({cdx_file}), SPDX ({spdx_file}), and Appendix ({appendix_md})")
PY