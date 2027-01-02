#!/usr/bin/env python3
"""Compiles official buildingSMART IFC4 (ADD2 TC1) & IFC4X3 (ADD2) JSON definitions
into a compact, read-only SQLite3 catalog database bundled inside PointCloudScanner.

Source data attribution:
  buildingSMART International — Industry Foundation Classes (IFC4 ADD2 TC1 & IFC4X3 ADD2)
  https://standards.buildingsmart.org/ (CC BY-ND 4.0)
"""

import json
import pathlib
import re
import sqlite3
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT_DB = ROOT / "Sources" / "Resources" / "ifc_catalog.sqlite"
DEFAULT_SCHEMA_DIR = pathlib.Path(
    "/Users/copperchadwick/.gemini/antigravity/brain/858e2ee7-74c7-4233-a11c-63eb510e9556/scratch/ifc_schemas"
)

IFC_TOKEN_RE = re.compile(r"\b(Ifc[A-Z][A-Za-z0-9]+)\b")

KNOWN_BOOLEAN_PROPS = {
    "Combustible",
    "Compartmentation",
    "ExtendToStructure",
    "FireExit",
    "LoadBearing",
    "SelfClosing",
    "SmokeStop",
    "HandicapAccessible",
    "IsExternal",
    "HasOpenings",
    "SurfaceExposed",
    "AcousticBarrier",
    "VaporBarrier",
}

PENUM_VALUES = {
    "Status": ["NEW", "EXISTING", "DEMOLISH", "TEMPORARY", "OTHER", "NOTKNOWN", "UNSET"],
    "OperationType": [
        "SINGLE_SWING_LEFT",
        "SINGLE_SWING_RIGHT",
        "DOUBLE_DOOR_SINGLE_SWING",
        "SLIDING_TO_LEFT",
        "SLIDING_TO_RIGHT",
        "DOUBLE_DOOR_SLIDING",
        "FOLDING_TO_LEFT",
        "FOLDING_TO_RIGHT",
        "REVOLVING",
        "ROLLINGUP",
        "NOTDEFINED",
    ],
    "FlowDirection": ["SOURCE", "SINK", "SOURCEANDSINK", "NOTDEFINED"],
    "SizingMethod": ["CONSTANTFRICTION", "CONSTANTPRESSURE", "STATICREGAIN", "NOTDEFINED"],
    "Shape": ["FLATOVAL", "RECTANGULAR", "ROUND", "OTHER", "NOTKNOWN", "UNSET"],
    "ConnectionType": ["FLANGED", "WELDED", "THREADED", "GROOVED", "SOLDERED", "COMPRESSION", "OTHER", "NOTKNOWN", "UNSET"],
}

LENGTH_PROP_NAMES = {
    "Width",
    "Height",
    "Thickness",
    "Length",
    "Depth",
    "Diameter",
    "NominalDiameter",
    "InnerDiameter",
    "OuterDiameter",
    "Perimeter",
    "ClearHeight",
    "ClearWidth",
    "Headroom",
}

NUMBER_PROP_NAMES = {
    "ThermalTransmittance",
    "Area",
    "Volume",
    "Weight",
    "Mass",
    "Slope",
    "PitchAngle",
    "Pressure",
    "Temperature",
    "FlowRate",
    "Velocity",
    "UValue",
    "GlazingAreaFraction",
}

INTEGER_PROP_NAMES = {
    "NumberOfRiser",
    "NumberOfTreads",
    "NumberOfPoles",
    "Count",
}


def infer_property_meta(prop_name: str, desc: str) -> tuple[str, str]:
    upper_desc = desc.upper()
    if (
        prop_name in KNOWN_BOOLEAN_PROPS
        or "(TRUE) OR NOT (FALSE)" in upper_desc
        or ("(TRUE)" in upper_desc and "(FALSE)" in upper_desc)
        or (prop_name.startswith(("Is", "Has")) and ("TRUE" in upper_desc or "INDICATION WHETHER" in upper_desc))
    ):
        return ("boolean", json.dumps(["True", "False"]))
    if prop_name in PENUM_VALUES:
        return ("text", json.dumps(PENUM_VALUES[prop_name]))
    if prop_name in LENGTH_PROP_NAMES:
        return ("length", "[]")
    if prop_name in NUMBER_PROP_NAMES:
        return ("number", "[]")
    if prop_name in INTEGER_PROP_NAMES:
        return ("integer", "[]")
    return ("text", "[]")


def build_schema(conn: sqlite3.Connection, schema_tag: str, prefix: str, schema_dir: pathlib.Path) -> None:
    entities = json.loads((schema_dir / f"{prefix}_entities.json").read_text(encoding="utf-8"))
    psets = json.loads((schema_dir / f"{prefix}_properties.json").read_text(encoding="utf-8"))

    entity_names = set(entities.keys())
    entity_rows = []
    predef_rows = []
    for name, info in sorted(entities.items()):
        desc = (info.get("description") or "").strip()
        spec_url = (info.get("spec_url") or "").strip()
        # Heuristic flag for practical BIM assignable occurrences (exclude *Type, *Rel*, *Property*, *Representation*)
        is_assignable = (
            not name.endswith("Type")
            and not name.startswith("IfcRel")
            and not name.startswith("IfcProperty")
            and not name.endswith("Representation")
            and not name.endswith("Style")
        )
        entity_rows.append((schema_tag, name, desc, spec_url, 1 if is_assignable else 0))
        pdt = info.get("predefined_types") or {}
        if isinstance(pdt, dict):
            for tname, tdesc in sorted(pdt.items()):
                predef_rows.append((schema_tag, name, str(tname), str(tdesc or "").strip()))

    conn.executemany(
        "INSERT OR REPLACE INTO entities(schema, name, description, spec_url, is_assignable) VALUES (?,?,?,?,?)",
        entity_rows,
    )
    conn.executemany(
        "INSERT OR REPLACE INTO predefined_types(schema, entity_name, type_name, description) VALUES (?,?,?,?)",
        predef_rows,
    )

    pset_rows = []
    prop_rows = []
    link_set = set()
    for pset_name, info in sorted(psets.items()):
        desc = (info.get("description") or "").strip()
        is_qto = 1 if pset_name.startswith("Qto_") else 0
        pset_rows.append((schema_tag, pset_name, desc, is_qto))
        for prop_name, pinfo in sorted((info.get("properties") or {}).items()):
            pdesc = (pinfo.get("description") or "").strip() if isinstance(pinfo, dict) else ""
            data_type, allowed_json = infer_property_meta(prop_name, pdesc)
            prop_rows.append((schema_tag, pset_name, prop_name, pdesc, data_type, allowed_json))

        # Link Pset/Qto to applicable entities via exact stem match + explicit Ifc* mentions in description
        stem = re.sub(r"^(Pset_|Qto_)", "", pset_name)
        stem = re.sub(r"(TypeCommon|Common|BaseQuantities|Quantities|Specific)$", "", stem)
        candidate = f"Ifc{stem}"
        if candidate in entity_names:
            link_set.add((schema_tag, candidate, pset_name))
        for tok in IFC_TOKEN_RE.findall(desc):
            if tok in entity_names:
                link_set.add((schema_tag, tok, pset_name))

    conn.executemany(
        "INSERT OR REPLACE INTO property_sets(schema, name, description, is_qto) VALUES (?,?,?,?)",
        pset_rows,
    )
    conn.executemany(
        "INSERT OR REPLACE INTO properties(schema, pset_name, prop_name, description, data_type, allowed_values) VALUES (?,?,?,?,?,?)",
        prop_rows,
    )
    conn.executemany(
        "INSERT OR IGNORE INTO entity_psets(schema, entity_name, pset_name) VALUES (?,?,?)",
        sorted(link_set),
    )


def main() -> int:
    schema_dir = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else DEFAULT_SCHEMA_DIR
    OUT_DB.parent.mkdir(parents=True, exist_ok=True)
    if OUT_DB.exists():
        OUT_DB.unlink()

    conn = sqlite3.connect(str(OUT_DB))
    conn.executescript(
        """
        CREATE TABLE entities (
            schema TEXT NOT NULL,
            name TEXT NOT NULL,
            description TEXT NOT NULL,
            spec_url TEXT NOT NULL,
            is_assignable INTEGER NOT NULL,
            PRIMARY KEY (schema, name)
        );
        CREATE TABLE predefined_types (
            schema TEXT NOT NULL,
            entity_name TEXT NOT NULL,
            type_name TEXT NOT NULL,
            description TEXT NOT NULL,
            PRIMARY KEY (schema, entity_name, type_name)
        );
        CREATE TABLE property_sets (
            schema TEXT NOT NULL,
            name TEXT NOT NULL,
            description TEXT NOT NULL,
            is_qto INTEGER NOT NULL,
            PRIMARY KEY (schema, name)
        );
        CREATE TABLE properties (
            schema TEXT NOT NULL,
            pset_name TEXT NOT NULL,
            prop_name TEXT NOT NULL,
            description TEXT NOT NULL,
            data_type TEXT NOT NULL DEFAULT 'text',
            allowed_values TEXT NOT NULL DEFAULT '[]',
            PRIMARY KEY (schema, pset_name, prop_name)
        );
        CREATE TABLE entity_psets (
            schema TEXT NOT NULL,
            entity_name TEXT NOT NULL,
            pset_name TEXT NOT NULL,
            PRIMARY KEY (schema, entity_name, pset_name)
        );
        CREATE INDEX idx_entities_schema_assignable ON entities(schema, is_assignable, name);
        CREATE INDEX idx_entity_psets_lookup ON entity_psets(schema, entity_name);
        CREATE INDEX idx_properties_lookup ON properties(schema, pset_name);
        """
    )

    build_schema(conn, "IFC4", "ifc4", schema_dir)
    build_schema(conn, "IFC4X3_ADD2", "ifc4x3", schema_dir)
    conn.commit()
    conn.execute("VACUUM")

    for tbl in ["entities", "predefined_types", "property_sets", "properties", "entity_psets"]:
        counts = dict(conn.execute(f"SELECT schema, COUNT(*) FROM {tbl} GROUP BY schema").fetchall())
        print(f"  {tbl}: {counts}")
    conn.close()
    print(f"Wrote {OUT_DB} ({OUT_DB.stat().st_size / 1024:.1f} KB)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
