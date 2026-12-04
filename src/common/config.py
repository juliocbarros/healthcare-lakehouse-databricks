"""Project configuration: source tables and Unity Catalog naming conventions.

Pure Python (no Spark imports) so it can be unit tested in CI.
"""

from dataclasses import dataclass

DEFAULT_CATALOG = "health_ehp"
LANDING_SCHEMA = "landing"
LANDING_VOLUME = "stg_ehp_raw"
BRONZE_SCHEMA = "bronze"
CHECKPOINT_VOLUME = "checkpoints"


@dataclass(frozen=True)
class SourceTable:
    code: str          # 4-letter code used by the source system (STG_EHP__<code>)
    entity: str        # business-friendly name, used from Silver onwards
    description: str


SOURCE_TABLES: dict[str, SourceTable] = {
    t.code: t
    for t in [
        SourceTable("ALGY", "allergy", "Allergy catalog"),
        SourceTable("APPT", "appointment", "Patient appointments"),
        SourceTable("BILL", "bill", "Patient bills"),
        SourceTable("DIAG", "diagnosis", "Diagnoses per visit (2 source files)"),
        SourceTable("DPMT", "department", "Hospital departments"),
        SourceTable("EQPM", "equipment", "Medical equipment catalog"),
        SourceTable("INSR", "insurance_policy", "Patient insurance policies"),
        SourceTable("INVN", "inventory_daily", "Daily inventory movements per material (98 source files)"),
        SourceTable("MDBL", "medicine_bill", "Medicine bills per visit"),
        SourceTable("MDCN", "medicine", "Medicine catalog"),
        SourceTable("MEDT", "medical_team_member", "Medical teams (staff assigned to visits)"),
        SourceTable("PATN", "patient", "Patients (contains PII)"),
        SourceTable("PMNT", "payment", "Patient payments (3 source files)"),
        SourceTable("PTAL", "patient_allergy", "Patient x allergy bridge"),
        SourceTable("ROMS", "room", "Hospital rooms"),
        SourceTable("SPLY", "supply", "Supply orders to vendors"),
        SourceTable("STFF", "staff", "Hospital staff (contains PII)"),
        SourceTable("TMMD", "treatment_medication", "Medicines used in treatments (multi-file)"),
        SourceTable("TRTM", "treatment", "Treatments per visit"),
        SourceTable("VIST", "visit", "Patient visits (central clinical fact)"),
        SourceTable("VNDR", "vendor", "Vendors"),
        SourceTable("VPMT", "vendor_payment", "Payments to vendors (2 source files)"),
    ]
}


# Source row counts measured over every CSV file (see the data dictionary).
# INVN is omitted: it is loaded in batches, so its expected count changes over time.
EXPECTED_ROWS: dict[str, int] = {
    "ALGY": 44, "APPT": 974_032, "BILL": 917_331, "DIAG": 1_602_174, "DPMT": 30,
    "EQPM": 10_190, "INSR": 457_072, "MDBL": 465_152, "MDCN": 346_302, "MEDT": 312_870,
    "PATN": 351_765, "PMNT": 2_774_514, "PTAL": 644_303, "ROMS": 24_302, "SPLY": 721_134,
    "STFF": 5_496, "TMMD": 3_209_411, "TRTM": 917_191, "VIST": 917_331, "VNDR": 13_562,
    "VPMT": 1_802_488,
}

# Files intentionally not loaded (docs/decisions.md, ADR-002)
EXCLUDED_FILES: dict[str, set[str]] = {"TMMD": {"STG_EHP__TMMD.csv"}}


def parse_table_selection(selection: str) -> list[str]:
    """Turn a widget value like 'ALL' or 'patn, vist' into a validated list of table codes."""
    value = (selection or "").strip()
    if value == "" or value.upper() == "ALL":
        return sorted(SOURCE_TABLES)
    codes = [c.strip().upper() for c in value.split(",") if c.strip()]
    unknown = [c for c in codes if c not in SOURCE_TABLES]
    if unknown:
        raise ValueError(f"Unknown table code(s): {', '.join(unknown)}")
    return list(dict.fromkeys(codes))  # dedupe, keep order


def bronze_table_name(code: str, catalog: str = DEFAULT_CATALOG) -> str:
    """Bronze mirrors the source system: health_ehp.bronze.ehp_patn"""
    return f"{catalog}.{BRONZE_SCHEMA}.ehp_{code.lower()}"


def landing_path(code: str, catalog: str = DEFAULT_CATALOG) -> str:
    return f"/Volumes/{catalog}/{LANDING_SCHEMA}/{LANDING_VOLUME}/{code.upper()}"


def checkpoint_path(code: str, catalog: str = DEFAULT_CATALOG) -> str:
    return f"/Volumes/{catalog}/{BRONZE_SCHEMA}/{CHECKPOINT_VOLUME}/ehp_{code.lower()}"
