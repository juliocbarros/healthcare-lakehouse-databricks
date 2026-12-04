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
- A **dedicated service principal per project** (`github-actions-healthcare`) with OAuth M2M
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
