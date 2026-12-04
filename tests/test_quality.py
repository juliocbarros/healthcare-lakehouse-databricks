from common.config import EXCLUDED_FILES, EXPECTED_ROWS, SOURCE_TABLES
from common.quality import TableFacts, reconcile


def facts(**overrides) -> TableFacts:
    base = dict(
        code="PATN",
        landing_files={"STG_EHP__PATN.csv"},
        bronze_files={"STG_EHP__PATN.csv"},
        bronze_rows=351_765,
        rescued_rows=0,
        expected_rows=351_765,
    )
    base.update(overrides)
    return TableFacts(**base)


def test_reconciled_table_has_no_issues():
    assert reconcile(facts()) == []


def test_missing_landed_file_is_reported():
    issues = reconcile(facts(landing_files={"a.csv", "b.csv"}, bronze_files={"a.csv"}, expected_rows=None))
    assert len(issues) == 1 and "not ingested" in issues[0]


def test_excluded_duplicate_file_is_not_required_but_is_flagged_if_loaded():
    tmmd = dict(
        code="TMMD",
        landing_files={"STG_EHP__TMMD_1.csv", "STG_EHP__TMMD.csv"},
        excluded_files={"STG_EHP__TMMD.csv"},
        expected_rows=None,
    )
    assert reconcile(facts(bronze_files={"STG_EHP__TMMD_1.csv"}, **tmmd)) == []

    issues = reconcile(facts(bronze_files={"STG_EHP__TMMD_1.csv", "STG_EHP__TMMD.csv"}, **tmmd))
    assert any("not expected" in i for i in issues)


def test_row_count_mismatch_is_reported():
    issues = reconcile(facts(bronze_rows=100))
    assert any("!= expected" in i for i in issues)


def test_unknown_expected_count_skips_row_check():
    assert reconcile(facts(bronze_rows=123, expected_rows=None)) == []


def test_empty_table_and_schema_drift_are_reported():
    issues = reconcile(facts(bronze_rows=0, rescued_rows=5, expected_rows=None))
    assert any("empty" in i for i in issues)
    assert any("schema drift" in i for i in issues)


def test_expected_rows_cover_every_table_except_inventory():
    assert set(EXPECTED_ROWS) == set(SOURCE_TABLES) - {"INVN"}
    assert set(EXCLUDED_FILES) <= set(SOURCE_TABLES)
