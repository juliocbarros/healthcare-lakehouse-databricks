"""Spark tests of the Silver runner on a tiny synthetic dataset (skipped when PySpark is not installed)."""

import pytest

pyspark = pytest.importorskip("pyspark")

from pyspark.sql import SparkSession  # noqa: E402

from common.silver_runner import transform  # noqa: E402
from common.silver_specs import SPECS_BY_CODE  # noqa: E402

PATN_COLUMNS = [
    "PAT_ID", "F_NAME", "L_NAME", "M_NAME", "GEN_CD", "GEN_DES", "DT_BRT", "CON_NO", "EM_ADD", "EC_F_NAME",
    "EC_L_NAME", "EC_M_NAME", "EC_CON_NO", "B_TYPE", "MAR_ST", "NAT_ID_S", "NAT_ID_T", "NAT_ID_N", "NAT_ID_E",
    "INGST_TMSTMP",
]


@pytest.fixture(scope="module")
def spark():
    session = (
        SparkSession.builder.master("local[1]").appName("silver-tests")
        .config("spark.sql.ansi.enabled", "true").config("spark.ui.enabled", "false")
        .config("spark.sql.shuffle.partitions", "1").getOrCreate()
    )
    yield session
    session.stop()


def bronze(spark, rows, columns):
    data = [r + ("file.csv", "2026-01-01 00:00:00") for r in rows]
    return spark.createDataFrame(data, columns + ["_source_file", "_ingested_at"]).selectExpr(
        *[f"`{c}`" for c in columns], "_source_file", "cast(_ingested_at as timestamp) as _ingested_at"
    )


def patient(pid="1000009D", birth="6/18/2000", middle="NULL"):
    return (pid, "Daniel", "glover", middle, "2", "Other", birth, "230-157-1001", "Daniel.G@Proton.com",
            "Richard", "Richards", "NULL", "335-967-9474", "AB+", "Married", "CO", "License", "623-08-8391",
            "8/12/2016", "1/21/2024 21:14")


def test_patient_pii_is_masked_and_types_are_parsed(spark):
    res = transform(bronze(spark, [patient()], PATN_COLUMNS), SPECS_BY_CODE["PATN"])
    row = res.silver.collect()[0].asDict()

    assert row["first_name_initial"] == "D." and row["last_name_initial"] == "G."
    assert row["phone_masked"] == "***-***-1001"
    assert row["email_domain"] == "proton.com"
    assert row["birth_year"] == 2000
    assert len(row["national_id_hash"]) == 64 and "623" not in row["national_id_hash"]
    assert str(row["national_id_expiry_date"]) == "2016-08-12"
    assert "F_NAME" not in row and "EC_F_NAME" not in row and "M_NAME" not in row
    assert res.quarantine.count() == 0


def test_unparseable_value_goes_to_quarantine_with_reason(spark):
    rows = [patient("A1"), patient("A2", birth="not-a-date")]
    res = transform(bronze(spark, rows, PATN_COLUMNS), SPECS_BY_CODE["PATN"])

    assert [r.patient_id for r in res.silver.collect()] == ["A1"]
    q = res.quarantine.collect()
    assert len(q) == 1 and q[0].dq_errors == ["invalid_value:birth_year"] and q[0].entity == "patient"


def test_missing_key_is_quarantined(spark):
    res = transform(bronze(spark, [patient(pid="  ")], PATN_COLUMNS), SPECS_BY_CODE["PATN"])
    assert res.silver.count() == 0
    assert res.quarantine.collect()[0].dq_errors == ["missing_key:patient_id"]


def test_duplicates_keep_one_row_per_key_and_pad_allergy_id(spark):
    cols = ["PAT_ID", "ALG_ID", "SVR_CD", "SVR_DES", "RCT_CD", "RCT_DES"]
    rows = [("P1", "7", "1", "Mild", "4", "Rash"), ("P1", "007", "3", "Severe", "8", "Wheezing")]
    res = transform(bronze(spark, rows, cols), SPECS_BY_CODE["PTAL"])

    out = res.silver.collect()
    assert len(out) == 1
    assert out[0].allergy_id == "007" and out[0].severity_code == 3   # deterministic: highest code kept


def test_money_is_rounded_and_negative_stock_flagged(spark):
    cols = ["MAT_SKU", "INGTN_TS", "OPEN_QTY", "OPEN_STF", "RCVD_QTY", "RCVD_STF", "ISSD_QTY", "ISSD_STF",
            "CLSD_QTY", "CLSD_STF", "VRFC_STF"]
    rows = [("A1", "2025-01-01", "2.0", "s", "0.0", "s", "5", "s", "-3.0", "s", "s")]
    row = transform(bronze(spark, rows, cols), SPECS_BY_CODE["INVN"]).silver.collect()[0]
    assert row.is_negative_stock is True and str(row.closing_qty) == "-3.00"
