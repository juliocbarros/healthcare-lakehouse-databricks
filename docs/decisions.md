# Architecture Decision Records

Short records of the main engineering decisions, their context and trade-offs.

---

## ADR-001 · Load the inventory table (INVN) incrementally, in batches

**Status:** Accepted

**Context**
`STG_EHP__INVN` holds ~90.7M rows split into 98 CSV files (~6.4 GB), more than 70% of the dataset volume.
The project runs on Databricks **Free Edition**, which provides serverless compute with limited size and a daily usage quota.

The source files are already split into 6 batches (`INVN_<batch>_<part>.csv`: batches 1–4 with 15 parts, 5–6 with 19 parts).
Batches are partitioned by the **first letter of the material SKU** (`MAT_SKU`), not by time:

| Batch | SKU range | Files |
|---|---|---|
| 1 | A–D | 15 |
| 2 | E–H | 15 |
| 3 | I–L | 15 |
| 4 | M–P | 15 |
| 5 | Q–U | 19 |
| 6 | V–Z | 19 |

**Decision**
- Upload all other tables in full (~1.5 GB) plus **INVN batch 1** (~1 GB) to build and validate the pipeline.
- Load the remaining INVN batches afterwards, one or more at a time.
- Ingest with **Auto Loader**, which tracks processed files in a checkpoint, so each new batch is picked up incrementally without reprocessing previous files.

**Consequences**
- ✅ Fast development cycle and predictable compute usage.
- ✅ Demonstrates a real incremental ingestion pattern (new files arriving over time).
- ⚠️ Until all batches are loaded, inventory covers the **full time range for a subset of materials** (SKUs A–D in batch 1, ~14M rows), not all materials.
- ✅ Validated: batch 1 loaded 13,977,991 rows from 15 files; every other Bronze table matches the source row counts exactly.

---

## ADR-002 · Exclude the duplicated TMMD file at landing

**Status:** Accepted

**Context**
The `STG_EHP__TMMD/` folder contains `TMMD_1.csv` … `TMMD_4.csv` **and** an extra `STG_EHP__TMMD.csv` whose records are already present in the numbered parts, which would double-count treatment medications.

**Decision**
Do not upload `STG_EHP__TMMD.csv` (enforced by `scripts/upload_to_volume.ps1`).
As a safety net, the Silver layer also deduplicates TMMD on its business key.

**Consequences**
- ✅ No double counting from the source extract.
- ✅ Defense in depth: even if the file is uploaded by mistake, Silver stays correct.

---

## ADR-003 · CI/CD with GitHub Actions, bundles and a dedicated service principal

**Status:** Accepted

**Context**
Jobs must be deployed from reviewed code only, never from notebooks edited by hand.
GitHub Actions needs a non-human identity to deploy to Databricks.

**Decision**
- **CI** (every PR): `ruff`, `pytest` and `databricks bundle validate`.
- **CD** (merge to `main`): `databricks bundle deploy -t prod`. Running the pipeline is a manual
  `workflow_dispatch` option, to protect the Free Edition daily compute quota.
- Two bundle targets in the same workspace: `dev` (personal sandbox, prefixed resources) and
  `prod` (deployed only by CD, `run_as` the service principal).
- A **dedicated service principal per project** (`healthcare-lakehouse-databricks`) with OAuth M2M
  credentials stored as GitHub secrets, and Unity Catalog privileges limited to the `health_ehp` catalog.

**Alternatives considered**
- *Workload identity federation (GitHub OIDC)*: no long-lived secret at all, and the preferred option in
  production. Not used because it requires an account-level federation policy, and Free Edition gives
  no access to the account console.
- *Personal access token of a human user*: simpler, but ties deployments to a person and grants
  far more access than needed.

**Consequences**
- ✅ Production runs are reproducible and auditable (who merged what, when).
- ✅ Least privilege: the deploy identity cannot touch other catalogs or projects.
- ⚠️ The OAuth secret must be rotated periodically (manual on Free Edition).
- ⚠️ Tables created by the pipeline are owned by the service principal, so people (including the catalog owner)
  need an explicit read grant. Analysts get `SELECT` only, at catalog level
  ([`02_grant_read_access.sql`](../src/00_setup/02_grant_read_access.sql)): data changes only through the pipeline.
- ✅ Validated end to end: CD deployed the job, and a manual run (ingestion + reconciliation) succeeded as the service principal in 3m36s.

---

## ADR-004 · Metadata-driven Silver with quarantine, conservation checks and PII minimization

**Status:** Accepted

**Context**
22 source tables, 230 columns, and 20 known data quality issues (mixed date formats, the text `NULL` used as a
value, duplicated keys, codes without leading zeros, money with 13 decimals, personal data in clear text).
Writing 22 hand-made notebooks would duplicate logic and make the rules hard to review and test.

**Decision**
- **One spec per table** (`src/common/silver_specs.py`): business names, types, source formats, primary key,
  dedup order, masking. A generic engine turns specs into Spark SQL; a single notebook executes them.
- **Schema guard:** every Bronze column must be mapped or explicitly dropped, otherwise the run fails
  (no silent data loss when the source adds a column).
- **Quarantine instead of silent nulls:** a missing key or a value that cannot be parsed sends the row to
  `silver.dq_quarantine` with the failed rule (e.g. `invalid_value:birth_year`).
- **Deterministic dedup** on the primary key, with the expected duplicate count asserted per table
  (PTAL 13,249 · MEDT 235 · STFF 85 · ROMS 4 · 0 elsewhere).
- **Conservation check:** `bronze = silver + quarantine + duplicates`, or the job fails.
- **PII minimization at write time:** names → initials, email → domain, phone/card/bank account → last 4,
  national ID → SHA-256, birth date → year; emergency contact and middle names dropped.
  Raw PII stays only in Bronze, whose access should be limited to engineers and the pipeline identity.
- **Full refresh** from Bronze on every run (~33M rows): simple and idempotent at this volume.
- **Docs as code:** `docs/silver_data_model.md` is generated from the specs; CI fails if it is stale.

**Validation**
Ran the real Silver code with local Spark against the real source files (17 tables complete, 5 partially):
0 rows quarantined, duplicates matched the data dictionary exactly, 250,245 / 667,086 visits split by origin.

**Alternatives considered**
- *Lakeflow Declarative Pipelines (DLT) with expectations*: native and elegant, but Free Edition allows one
  active pipeline per type and the rules would be harder to unit test outside Databricks.
- *Unity Catalog column masks*: dynamic masking by group is the stronger option in production; static
  minimization was chosen so that Silver and Gold never store clear-text PII at all.
- *Unsalted hash*: SHA-256 of a national ID can be reversed by brute force over the small ID space.
  In production a keyed hash (HMAC with a key in a secret scope) should be used.

**Consequences**
- ✅ Adding or changing a table is a reviewed spec change, covered by tests.
- ✅ Every row is accounted for, and every rejected row is explainable.
- ⚠️ Full refresh will not scale indefinitely; switch to incremental MERGE with Change Data Feed if volume grows.

---

## ADR-005 · Gold star schema driven by business questions, built as SQL models with data tests

**Status:** Accepted

**Context**
Leadership questions (see [business_requirements.md](business_requirements.md)) span clinical operations,
capacity, revenue cycle, workforce and supply chain. Profiling the Silver data before modeling revealed rules
that are not documented in the source:

- Patient installments always add up to `amount × (1 − coverage)`: the insurer pays the coverage share and the
  patient the rest. Covered-100%, pending-review and write-off bills have no patient installments.
- Bills are issued at discharge; discharges, appointments and installments run up to 7 months past the last
  admission (2025-09-27).
- Supply spend is `received_qty × unit_cost` (unit cost is per case): it matches the supply cost on vendor
  payment terms in 100% of the rows (`supplied_qty × unit_cost` matched only 17%). The vendor `PMNT_DUE` field is
  the balance left after each term, not an amount due.
- Only walk-in visits have a room (inpatients); every completed appointment becomes exactly one visit.
- 12,207 visit references repeat across patients, so diagnoses, treatments and medications of those visits cannot
  be attributed to a patient.

**Decision**
- **Star schema:** 8 dimensions and 11 facts at explicit grains (visit, appointment, diagnosis, treatment,
  medication, bill, installment, department-day census, material-day stock, delivery, vendor payment term).
- **One SQL file per model** (`src/gold/sql/NN_model.sql`, plain `SELECT`, numbered in build order) rendered with
  parameters from `src/common/gold_models.py`: dbt-style readability without adding a tool to Free Edition.
- **Reporting date = 2025-09-27** (last admission): every KPI is "as of" that date and future-dated records are
  flagged (`is_after_cutoff`), never mixed with history.
- **Ambiguous visit references are kept and flagged** (`is_ambiguous_ref`); their clinical counts and
  `patient_id` on child facts are NULL rather than guessed.
- **Daily census from events:** admissions and discharges with a running sum per department, instead of
  exploding ~60M inpatient stay-days.
- **Natural keys** (e.g. `visit_key = visit_ref|patient_id`) instead of surrogate integers: stable across full
  refreshes and easy to trace back to the source.
- **86 data tests** after every build: primary key uniqueness and not-null, every foreign key resolved, and
  business-rule assertions (installments = patient share, insurer + patient share = billed amount, supply spend =
  vendor supply cost, completed appointment = visit, no negative census). Any failure fails the job.

**Validation**
Built all 19 tables with local Spark on the full source data (inventory: batch 1): all 86 tests passed.
Profiling during development caught two defects before they shipped (cents left over from installment rounding
showing as 90+ days overdue, and spend computed on ordered instead of received quantity).

**Consequences**
- ✅ Every KPI in the requirements maps to a tested column.
- ✅ Model logic is reviewable SQL; changes go through PR, CI and the same data tests.
- ⚠️ Full rebuild on every run; incremental models would be needed at much larger volumes.
- ⚠️ KPIs reflect synthetic distributions (uniform categories, ~3-month stays), documented in the requirements.
