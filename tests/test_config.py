import pytest

from common.config import (
    SOURCE_TABLES,
    bronze_table_name,
    checkpoint_path,
    landing_path,
    parse_table_selection,
)


def test_all_22_source_tables_are_configured():
    assert len(SOURCE_TABLES) == 22
    assert all(len(code) == 4 and code.isupper() for code in SOURCE_TABLES)


def test_entity_names_are_unique_snake_case():
    entities = [t.entity for t in SOURCE_TABLES.values()]
    assert len(entities) == len(set(entities))
    assert all(e == e.lower() and " " not in e for e in entities)


@pytest.mark.parametrize("value", ["ALL", "all", "", "  "])
def test_selection_all_returns_every_table(value):
    assert parse_table_selection(value) == sorted(SOURCE_TABLES)


def test_selection_is_normalized_and_deduplicated():
    assert parse_table_selection(" patn, VIST ,patn") == ["PATN", "VIST"]


def test_selection_rejects_unknown_codes():
    with pytest.raises(ValueError, match="XXXX"):
        parse_table_selection("PATN,XXXX")


def test_naming_conventions():
    assert bronze_table_name("PATN") == "health_ehp.bronze.ehp_patn"
    assert landing_path("patn") == "/Volumes/health_ehp/landing/stg_ehp_raw/PATN"
    assert checkpoint_path("PATN", "workspace") == "/Volumes/workspace/bronze/checkpoints/ehp_patn"
