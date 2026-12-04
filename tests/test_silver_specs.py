import pytest

from common.config import SOURCE_TABLES
from common.silver_specs import SPECS, SPECS_BY_CODE

# Raw identifiers that must never reach Silver in clear text
FORBIDDEN_TARGETS = {
    "first_name", "last_name", "middle_name", "full_name", "email", "phone", "national_id",
    "birth_date", "payment_instrument", "bank_account",
}
PII_SOURCES = {"F_NAME", "L_NAME", "EM_ADD", "CON_NO", "NAT_ID_N", "DT_BRT", "PMNT_IF", "ACC_NO", "WRE_NO"}
PERSON_TABLES = {"PATN", "STFF"}


def test_one_spec_per_source_table():
    assert sorted(SPECS_BY_CODE) == sorted(SOURCE_TABLES)
    assert len(SPECS) == len(SPECS_BY_CODE)


@pytest.mark.parametrize("spec", SPECS, ids=lambda s: s.code)
def test_spec_is_valid(spec):
    spec.validate()


@pytest.mark.parametrize("spec", SPECS, ids=lambda s: s.code)
def test_entity_matches_project_config(spec):
    assert spec.entity == SOURCE_TABLES[spec.code].entity


def test_no_raw_identifier_column_names_in_silver():
    for spec in SPECS:
        assert not FORBIDDEN_TARGETS & set(spec.targets), spec.code


def test_personal_identifiers_are_masked_or_dropped():
    for code in PERSON_TABLES | {"PMNT", "VPMT"}:
        spec = SPECS_BY_CODE[code]
        for col in spec.columns:
            if col.source in PII_SOURCES:
                assert col.pii and col.transform, f"{code}.{col.source} is mapped without masking"


def test_free_text_person_fields_are_dropped():
    assert {"M_NAME", "EC_F_NAME", "EC_L_NAME", "EC_M_NAME", "EC_CON_NO"} <= set(SPECS_BY_CODE["PATN"].dropped)
    assert "M_NAME" in SPECS_BY_CODE["STFF"].dropped


def test_known_duplicate_counts_from_data_dictionary():
    expected = {"PTAL": 13_249, "STFF": 85, "MEDT": 235, "ROMS": 4, "TMMD": 0}
    assert {c: SPECS_BY_CODE[c].expected_duplicates for c in expected} == expected
    assert SPECS_BY_CODE["INVN"].expected_duplicates is None  # varies with the batches loaded


def test_composite_keys_for_tables_where_visit_ref_repeats():
    for code in ("VIST", "BILL", "MDBL"):
        assert SPECS_BY_CODE[code].primary_key == ("visit_ref", "patient_id")
