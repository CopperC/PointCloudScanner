#!/usr/bin/env python3
"""Builds docs/help/help_index.json and Sources/Resources/help_index.json from docs/help/*.md."""

import json
import pathlib
import re
import shutil
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
HELP_DIR = ROOT / "docs" / "help"
OUT_DOCS = HELP_DIR / "help_index.json"
OUT_RES = ROOT / "Sources" / "Resources" / "help_index.json"


def parse_frontmatter(text: str):
    if not text.startswith("---\n"):
        return {}, text
    end = text.find("\n---\n", 4)
    if end == -1:
        return {}, text
    raw_fm = text[4:end]
    body = text[end + 5 :]
    meta = {}
    current_list_key = None
    for line in raw_fm.splitlines():
        if not line.strip():
            continue
        if line.startswith("  - ") and current_list_key:
            meta.setdefault(current_list_key, []).append(line[4:].strip())
            continue
        current_list_key = None
        if ":" in line:
            k, v = line.split(":", 1)
            k = k.strip()
            v = v.strip()
            if not v:
                meta[k] = []
                current_list_key = k
            elif v.startswith("[") and v.endswith("]"):
                inner = v[1:-1].strip()
                meta[k] = [x.strip().strip("'\"") for x in inner.split(",") if x.strip()]
            elif v.isdigit():
                meta[k] = int(v)
            else:
                meta[k] = v.strip("'\"")
    return meta, body


def extract_elements(body: str, page_id: str, tab: str):
    elements = []
    current_kind = None
    for line in body.splitlines():
        s = line.strip()
        lower = s.lower()
        if s.startswith("#") and "interactive control" in lower:
            current_kind = "interactive"
            continue
        if s.startswith("#") and ("informative" in lower or "read-only" in lower):
            current_kind = "informative"
            continue
        if s.startswith("## "):
            current_kind = None
            continue
        if current_kind and s.startswith("|") and s.endswith("|"):
            cells = [c.strip() for c in s.strip("|").split("|")]
            if not cells or cells[0].startswith(":---") or cells[0].startswith("---") or cells[0].lower() in ("control", "indicator"):
                continue
            name = re.sub(r"\*\*|\*", "", cells[0]).strip()
            if not name:
                continue
            detail = " · ".join(c for c in cells[1:] if c)
            elements.append({
                "id": f"{page_id}:{current_kind}:{len(elements)}",
                "pageId": page_id,
                "tab": tab,
                "kind": current_kind,
                "name": name,
                "detail": re.sub(r"\*\*|\*", "", detail),
            })
    return elements


def main():
    pages = []
    all_elements = []
    for md_path in sorted(HELP_DIR.glob("[0-9][0-9]-*.md")):
        raw = md_path.read_text(encoding="utf-8")
        meta, body = parse_frontmatter(raw)
        page_id = meta.get("id", md_path.stem)
        tab = meta.get("tab", "overview")
        elems = extract_elements(body, page_id, tab)
        all_elements.extend(elems)
        pages.append({
            "id": page_id,
            "order": meta.get("order", 99),
            "title": meta.get("title", md_path.stem),
            "screen": meta.get("screen", ""),
            "tab": tab,
            "file": md_path.name,
            "keywords": meta.get("keywords", []),
            "summary": meta.get("summary", ""),
            "screenshots": meta.get("screenshots", []),
            "interactiveCount": sum(1 for e in elems if e["kind"] == "interactive"),
            "informativeCount": sum(1 for e in elems if e["kind"] == "informative"),
        })

    pages.sort(key=lambda p: p["order"])
    payload = {
        "schemaVersion": "1.0",
        "appName": "Field Reality Capture",
        "pages": pages,
        "elements": all_elements,
    }
    serialized = json.dumps(payload, indent=2, ensure_ascii=False) + "\n"
    OUT_DOCS.write_text(serialized, encoding="utf-8")
    OUT_RES.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(OUT_DOCS, OUT_RES)
    print(f"Built help_index.json: {len(pages)} pages, {len(all_elements)} indexed UI elements.")


if __name__ == "__main__":
    sys.exit(main())
