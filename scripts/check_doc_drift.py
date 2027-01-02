#!/usr/bin/env python3
"""Automated Code <-> Help Docs drift checker.

Verifies:
1. Every markdown file in docs/help/ is indexed in docs/help/help_index.json AND Sources/Resources/help_index.json.
2. All referenced screenshot paths exist on disk.
3. Key Swift UI symbols & workflow tabs referenced by help docs exist in Sources/.
4. Both docs/help/help_index.json and Sources/Resources/help_index.json are byte-identical.
"""

import json
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
HELP_DIR = ROOT / "docs" / "help"
DOCS_INDEX = HELP_DIR / "help_index.json"
RES_INDEX = ROOT / "Sources" / "Resources" / "help_index.json"
SOURCES_DIR = ROOT / "Sources"


def main() -> int:
    errors: list[str] = []

    if not DOCS_INDEX.exists():
        errors.append("Missing docs/help/help_index.json — run scripts/build_help_index.py")
    if not RES_INDEX.exists():
        errors.append("Missing Sources/Resources/help_index.json — run scripts/build_help_index.py")
    if DOCS_INDEX.exists() and RES_INDEX.exists():
        if DOCS_INDEX.read_bytes() != RES_INDEX.read_bytes():
            errors.append("docs/help/help_index.json and Sources/Resources/help_index.json are out of sync.")

    if errors:
        for e in errors:
            print(f"[DRIFT] {e}", file=sys.stderr)
        return 1

    data = json.loads(DOCS_INDEX.read_text(encoding="utf-8"))
    indexed_files = {p["file"] for p in data["pages"]}
    actual_md = {p.name for p in HELP_DIR.glob("[0-9][0-9]-*.md")}

    missing_in_index = sorted(actual_md - indexed_files)
    stale_in_index = sorted(indexed_files - actual_md)
    if missing_in_index:
        errors.append(f"Markdown pages missing from help_index.json: {missing_in_index}")
    if stale_in_index:
        errors.append(f"Stale pages in help_index.json not found on disk: {stale_in_index}")

    # Verify all referenced screenshots exist
    for page in data["pages"]:
        for shot in page.get("screenshots", []):
            if not (HELP_DIR / shot).exists():
                errors.append(f"Missing screenshot '{shot}' referenced by {page['file']}")

    # Verify key Swift UI views & tabs mentioned across help docs still exist in Sources/
    all_swift_text = "\n".join(
        p.read_text(encoding="utf-8", errors="ignore")
        for p in SOURCES_DIR.rglob("*.swift")
    )
    required_symbols = [
        "RootNavigationView",
        "LiveCaptureView",
        "ScanViewerView",
        "ActivityReportSheet",
        "FieldHelpSheetView",
        "BIMElementInspectorSheet",
        "BulkBIMElementInspectorSheet",
        "CoordinateSystemSheet",
        "IFCSchemaTemplateSheet",
        "IFCStandardCatalogBrowserSheet",
        "IFCStandardCatalogStore",
        "RenderSceneSnapshot",
        "HygieneTabInspectorView",
        "ModelTabInspectorView",
        "HygieneConditioningSession",
        "DatumAlignmentSession",
        "BIMAuthoringSession",
        "ScanDocumentSession",
        "DocumentUndoController",
        "IFCTemplateCatalogSession",
        "KeyframeSnapshotStager",
        "PosedKeyframeGallerySheet",
        "UploadQueueSheetView",
        "CaptureSessionMode",
        "RoomPlanHybridBridge",
        "ThermalPowerGovernor",
        "SharedARCameraState",
        "MetalCapturePipeline",
        "MetricKeyframeEncoder",
        "ObjectCaptureBridge",
        "RoomPlanIFCAuthoringEngine",
        "ScanOperationalStatus",
        "WorkflowTabBarView",
        "AppAppearanceTheme",
        "ViewCubeOverlayView",
        "CropBoxGripMath",
        "PencilQuickPaletteView",
        "StandardizedFieldPickerRow",
        "StandardIFCPropertyComposerView",
        "CaptureFinalizationState",
        "CaptureFinalizationHandoffView",
    ]
    for sym in required_symbols:
        if sym not in all_swift_text:
            errors.append(f"Documented UI symbol '{sym}' not found in Sources/**/*.swift")

    if errors:
        for e in errors:
            print(f"[DRIFT] {e}", file=sys.stderr)
        return 1

    print(
        f"Doc-drift check PASSED: {len(data['pages'])} pages, "
        f"{len(data['elements'])} indexed UI elements, "
        f"{len(required_symbols)} Swift symbols verified, 0 missing screenshots."
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
