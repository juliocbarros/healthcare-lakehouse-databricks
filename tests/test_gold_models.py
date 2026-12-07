import re
from pathlib import Path

import pytest

from common.gold_models import (
    CUTOFF_DATE,
    MODELS,
    MODELS_BY_NAME,
    build_tests,
    render_params,
    render_sql,
    sql_files,
)

SQL_DIR = Path(__file__).resolve().parents[1] / "src" / "gold" / "sql"
FILES = sql_files(SQL_DIR)
BUILD_ORDER = list(FILES)


def test_every_sql_file_has_a_registered_model_and_vice_versa():
    assert set(FILES) == set(MODELS_BY_NAME)


def test_dimensions_are_built_before_facts():
    kinds = [MODELS_BY_NAME[name].kind for name in BUILD_ORDER]
    assert kinds == sorted(kinds)  # 'dimension' < 'fact'


@pytest.mark.parametrize("name", BUILD_ORDER)
def test_sql_renders_without_leftover_placeholders(name):
    sql = render_sql(FILES[name].read_text(encoding="utf-8"), "health_ehp")
    assert not re.search(r"\{[a-z_]+\}", sql)
    assert "health_ehp.silver." in sql or name == "dim_date"


@pytest.mark.parametrize("name", BUILD_ORDER)
def test_models_are_single_select_statements(name):
    body = "\n".join(
        line for line in FILES[name].read_text(encoding="utf-8").splitlines() if not line.strip().startswith("--")
    ).strip()
    assert body.upper().startswith(("SELECT", "WITH"))
    assert ";" not in body
    assert not re.search(r"\b(INSERT|UPDATE|DELETE|DROP|CREATE|MERGE|TRUNCATE)\b", body, re.IGNORECASE)


@pytest.mark.parametrize("model", MODELS, ids=lambda m: m.name)
def test_foreign_keys_point_to_models_built_earlier(model):
    for fk in model.foreign_keys:
        assert fk.ref_table in MODELS_BY_NAME, fk
        assert BUILD_ORDER.index(fk.ref_table) < BUILD_ORDER.index(model.name), fk


@pytest.mark.parametrize("model", MODELS, ids=lambda m: m.name)
def test_primary_key_columns_are_selected_by_the_model(model):
    sql = FILES[model.name].read_text(encoding="utf-8")
    for col in model.primary_key:
        assert re.search(rf"\b{col}\b", sql), f"{model.name}.{col}"


def test_every_fact_is_linked_to_the_calendar_or_a_parent():
    for model in MODELS:
        if model.kind == "fact":
            refs = {fk.ref_table for fk in model.foreign_keys}
            assert "dim_date" in refs or model.name in {"fact_medication_usage"}, model.name


def test_render_rejects_unknown_placeholders():
    with pytest.raises(KeyError, match="nope"):
        render_sql("SELECT {nope}", "health_ehp")


def test_render_params_quote_lists_and_cutoff():
    params = render_params("cat")
    assert params["catalog"] == "cat" and params["cutoff_date"] == CUTOFF_DATE
    assert params["restricted_vendor_statuses"] == "'BLACKLISTED', 'SUSPENDED', 'TERMINATED'"


def test_build_tests_cover_keys_relationships_and_assertions():
    names = {t.name for t in build_tests(MODELS_BY_NAME["fact_billing"], "health_ehp")}
    assert {"primary_key_unique", "not_null:bill_key", "relationship:visit_key->fact_visit",
            "assert:patient_installments_match_share"} <= names
    for test in build_tests(MODELS_BY_NAME["fact_supply"], "health_ehp"):
        assert "{" not in test.sql
