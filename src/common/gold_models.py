"""Gold layer: model registry, SQL rendering and data tests.

Each model is a SELECT statement in src/gold/sql/<order>_<name>.sql. The notebook renders the
parameters below, materializes the result as health_ehp.gold.<name> and then runs the data tests.
Pure Python (no Spark) so that rendering and test generation are unit tested in CI.
"""

from __future__ import annotations

import re
from dataclasses import dataclass, field
from pathlib import Path

CUTOFF_DATE = "2025-09-27"  # last admission in the source: "today" for every KPI (see ADR-005)
CENSUS_START_DATE = "2024-01-01"  # first admission in the source

PATIENT_ROOM_PURPOSES = (
    "General Care", "Intensive Care", "Critical Care", "Recovery", "Quarantine", "Procedure", "Operating", "Imaging",
)
RESTRICTED_VENDOR_STATUSES = ("BLACKLISTED", "SUSPENDED", "TERMINATED")
UNSUCCESSFUL_TREATMENT_STATUSES = ("Failed", "Not Tolerated", "Declined")

_PLACEHOLDER = re.compile(r"\{([a-z_]+)\}")


def _sql_list(values: tuple[str, ...]) -> str:
    return ", ".join("'" + v.replace("'", "''") + "'" for v in values)


def render_params(catalog: str) -> dict[str, str]:
    return {
        "catalog": catalog,
        "cutoff_date": CUTOFF_DATE,
        "census_start_date": CENSUS_START_DATE,
        "patient_room_purposes": _sql_list(PATIENT_ROOM_PURPOSES),
        "restricted_vendor_statuses": _sql_list(RESTRICTED_VENDOR_STATUSES),
        "unsuccessful_treatment_statuses": _sql_list(UNSUCCESSFUL_TREATMENT_STATUSES),
    }


def render_sql(template: str, catalog: str) -> str:
    params = render_params(catalog)
    missing = sorted(set(_PLACEHOLDER.findall(template)) - set(params))
    if missing:
        raise KeyError(f"Unknown SQL placeholders: {missing}")
    return _PLACEHOLDER.sub(lambda m: params[m.group(1)], template)


@dataclass(frozen=True)
class ForeignKey:
    column: str
    ref_table: str   # gold table name
    ref_column: str


@dataclass(frozen=True)
class GoldModel:
    name: str
    primary_key: tuple[str, ...]
    description: str
    foreign_keys: tuple[ForeignKey, ...] = ()
    not_null: tuple[str, ...] = ()
    # Business-rule assertions: SQL returning the number of offending rows (must be 0). {table} = this table.
    assertions: dict[str, str] = field(default_factory=dict)

    @property
    def kind(self) -> str:
        return "dimension" if self.name.startswith("dim_") else "fact"


def FK(column: str, ref_table: str, ref_column: str | None = None) -> ForeignKey:  # noqa: N802
    return ForeignKey(column, ref_table, ref_column or column)


DATE = "dim_date"

MODELS: list[GoldModel] = [
    # ---------------------------------------------------------------- dimensions
    GoldModel("dim_date", ("date_key",), "Calendar 2022-2028 with cutoff flag"),
    GoldModel("dim_department", ("department_id",), "Departments with patient capacity and headcount"),
    GoldModel("dim_room", ("room_id",), "Rooms and whether they host patients",
              (FK("department_id", "dim_department"),)),
    GoldModel("dim_patient", ("patient_id",), "Patients with age band, allergy risk and visit history"),
    GoldModel("dim_staff", ("staff_id",), "Staff with tenure, clinical flag and availability",
              (FK("department_id", "dim_department"),)),
    GoldModel("dim_material", ("material_sku",), "Medicines and equipment in one material dimension"),
    GoldModel("dim_vendor", ("vendor_account",), "Vendors with compliance flag"),
    GoldModel("dim_insurance_policy", ("policy_number",), "Insurance policies with payer category",
              (FK("patient_id", "dim_patient"),)),
    # ---------------------------------------------------------------- clinical
    GoldModel(
        "fact_visit", ("visit_key",), "Visits: length of stay, readmission, clinical activity",
        (FK("patient_id", "dim_patient"), FK("room_id", "dim_room"), FK("department_id", "dim_department"),
         FK("admission_date_key", DATE, "date_key"), FK("discharge_date_key", DATE, "date_key")),
        not_null=("patient_id", "admission_at", "discharge_at"),
        assertions={
            "discharge_before_admission": "SELECT count(*) FROM {table} WHERE discharge_at < admission_at",
            "inpatients_have_room": "SELECT count(*) FROM {table} WHERE is_inpatient AND room_id IS NULL",
        },
    ),
    GoldModel(
        "fact_appointment", ("appointment_id",), "Appointments: no-show, cancellation, conversion",
        (FK("patient_id", "dim_patient"), FK("doctor_staff_id", "dim_staff", "staff_id"),
         FK("appointment_date_key", DATE, "date_key")),
        assertions={
            "completed_converts_to_visit":
                "SELECT count(*) FROM {table} WHERE is_completed <> converted_to_visit",
        },
    ),
    GoldModel("fact_diagnosis", ("diagnosis_key",), "Diagnoses with confirmation status",
              (FK("patient_id", "dim_patient"), FK("department_id", "dim_department"),
               FK("diagnosis_date_key", DATE, "date_key"))),
    GoldModel("fact_treatment", ("treatment_key",), "Treatments with outcome flags",
              (FK("patient_id", "dim_patient"), FK("treatment_date_key", DATE, "date_key"))),
    GoldModel("fact_medication_usage", ("medication_usage_key",), "Medicines used in treatments",
              (FK("patient_id", "dim_patient"), FK("material_sku", "dim_material"))),
    # ---------------------------------------------------------------- financial
    GoldModel(
        "fact_billing", ("bill_key",), "Bills with insurer / patient split, collections and aging",
        (FK("visit_key", "fact_visit"), FK("patient_id", "dim_patient"), FK("bill_date_key", DATE, "date_key"),
         FK("primary_policy_number", "dim_insurance_policy", "policy_number")),
        not_null=("billed_amount", "coverage_category"),
        assertions={
            # every patient installment (paid, overdue or scheduled) adds up to the patient share
            "patient_installments_match_share":
                "SELECT count(*) FROM {table} WHERE installments > 0 AND abs(patient_responsibility_amount"
                " - patient_paid_amount - patient_overdue_amount - patient_scheduled_amount) > 0.05",
            "split_adds_up":
                "SELECT count(*) FROM {table} WHERE insurance_amount IS NOT NULL"
                " AND abs(insurance_amount + patient_responsibility_amount - billed_amount) > 0.01",
        },
    ),
    GoldModel("fact_payment", ("payment_key",), "Patient installments with lag and overdue flags",
              (FK("bill_key", "fact_billing"), FK("patient_id", "dim_patient"),
               FK("payment_date_key", DATE, "date_key"))),
    # ---------------------------------------------------------------- capacity
    GoldModel(
        "fact_department_census_daily", ("census_key",), "Daily inpatient census and occupancy per department",
        (FK("department_id", "dim_department"), FK("census_date_key", DATE, "date_key")),
        assertions={"census_not_negative": "SELECT count(*) FROM {table} WHERE inpatients < 0"},
    ),
    # ---------------------------------------------------------------- supply chain
    GoldModel("fact_inventory_daily", ("inventory_key",), "Daily stock, stock-outs and days of cover",
              (FK("material_sku", "dim_material"), FK("inventory_date_key", DATE, "date_key"))),
    GoldModel(
        "fact_supply", ("supply_id",), "Deliveries with spend, fill rate, vendor compliance and expiry",
        (FK("material_sku", "dim_material"), FK("vendor_account", "dim_vendor"),
         FK("received_date_key", DATE, "date_key")),
        not_null=("total_cost",),
        assertions={
            # spend must equal what the vendor is paid for (supply cost on the vendor payment terms)
            "spend_matches_vendor_supply_cost":
                "SELECT count(*) FROM {table} s JOIN (SELECT supply_id, max(supply_cost) AS supply_cost"
                " FROM {catalog}.silver.vendor_payment GROUP BY supply_id) v USING (supply_id)"
                " WHERE abs(s.total_cost - v.supply_cost) > 1",
        },
    ),
    GoldModel("fact_vendor_payment", ("vendor_payment_key",), "Vendor payment terms",
              (FK("supply_id", "fact_supply"), FK("vendor_account", "dim_vendor"),
               FK("payment_date_key", DATE, "date_key"))),
]

MODELS_BY_NAME = {m.name: m for m in MODELS}


def sql_files(sql_dir: Path) -> dict[str, Path]:
    """Map model name -> SQL file ('10_fact_visit.sql' -> 'fact_visit'), in build order."""
    files = sorted(sql_dir.glob("[0-9][0-9]_*.sql"))
    return {f.stem.split("_", 1)[1]: f for f in files}


# --------------------------------------------------------------------------------------- data tests
@dataclass(frozen=True)
class DataTest:
    model: str
    name: str
    sql: str  # returns one row with one column: number of failing rows


def build_tests(model: GoldModel, catalog: str) -> list[DataTest]:
    table = f"{catalog}.gold.{model.name}"
    pk = ", ".join(model.primary_key)
    tests = [
        DataTest(model.name, "primary_key_unique",
                 f"SELECT count(*) FROM (SELECT {pk} FROM {table} GROUP BY {pk} HAVING count(*) > 1)"),
    ]
    for col in model.primary_key + model.not_null:
        tests.append(DataTest(model.name, f"not_null:{col}", f"SELECT count(*) FROM {table} WHERE {col} IS NULL"))
    for fk in model.foreign_keys:
        ref = f"{catalog}.gold.{fk.ref_table}"
        tests.append(DataTest(
            model.name, f"relationship:{fk.column}->{fk.ref_table}",
            f"SELECT count(*) FROM {table} t LEFT ANTI JOIN {ref} r ON t.{fk.column} = r.{fk.ref_column}"
            f" WHERE t.{fk.column} IS NOT NULL",
        ))
    for name, sql in model.assertions.items():
        tests.append(DataTest(model.name, f"assert:{name}", sql.format(table=table, catalog=catalog)))
    return tests
