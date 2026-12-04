# Architecture Decision Records

Short records of the main engineering decisions, their context and trade-offs.

---

## ADR-001 · Load the inventory table (INVN) incrementally, in batches

**Status:** Accepted

**Context**
`STG_EHP__INVN` holds ~90.7M rows split into 98 CSV files (~6.4 GB), more than 70% of the dataset volume.
The project runs on Databricks **Free Edition**, which provides serverless compute with limited size and a daily usage quota.

The source files are already split into 6 batches (`INVN_<batch>_<part>.csv`: batches 1–4 with 15 parts, 5–6 with 19 parts).

**Decision**
- Upload all other tables in full (~1.5 GB) plus **INVN batch 1** (~1 GB) to build and validate the pipeline.
- Load the remaining INVN batches afterwards, one or more at a time.
- Ingest with **Auto Loader**, which tracks processed files in a checkpoint, so each new batch is picked up incrementally without reprocessing previous files.

**Consequences**
- ✅ Fast development cycle and predictable compute usage.
- ✅ Demonstrates a real incremental ingestion pattern (new files arriving over time).
- ⚠️ Inventory KPIs are partial until all batches are loaded.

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
