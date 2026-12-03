-- Databricks notebook source
-- MAGIC %md
-- MAGIC # 01 · Setup — Catalog, Schemas and Landing Volume
-- MAGIC
-- MAGIC Creates the Unity Catalog objects used by the Healthcare Lakehouse project.
-- MAGIC
-- MAGIC | Object  | Name                              | Purpose                                   |
-- MAGIC |---------|-----------------------------------|-------------------------------------------|
-- MAGIC | Catalog | `health_ehp`                      | Project boundary                          |
-- MAGIC | Schema  | `health_ehp.landing`              | Raw files exactly as downloaded (Kaggle)  |
-- MAGIC | Volume  | `health_ehp.landing.stg_ehp_raw`  | CSV files, one sub-folder per source table |
-- MAGIC | Schema  | `health_ehp.bronze`               | Raw Delta tables + ingestion metadata     |
-- MAGIC | Schema  | `health_ehp.silver`               | Cleaned, typed, deduplicated, PII masked  |
-- MAGIC | Schema  | `health_ehp.gold`                 | Star schema for analytics / BI            |
-- MAGIC
-- MAGIC **Idempotent:** safe to run multiple times (`IF NOT EXISTS`).
-- MAGIC
-- MAGIC > If your Free Edition workspace does not allow `CREATE CATALOG`, replace `health_ehp`
-- MAGIC > with the default catalog `workspace` throughout this notebook.

-- COMMAND ----------

-- MAGIC %md
-- MAGIC ## 1. Catalog

-- COMMAND ----------

CREATE CATALOG IF NOT EXISTS health_ehp
COMMENT 'Healthcare Lakehouse — synthetic hospital information system (Kaggle: Health Care Data Set, 20+ tables)';

-- COMMAND ----------

USE CATALOG health_ehp;

-- COMMAND ----------

-- MAGIC %md
-- MAGIC ## 2. Schemas (medallion layers)

-- COMMAND ----------

CREATE SCHEMA IF NOT EXISTS landing
COMMENT 'Landing zone: raw source files stored in Unity Catalog volumes, untouched';

CREATE SCHEMA IF NOT EXISTS bronze
COMMENT 'Bronze layer: raw data as Delta tables, all columns as string, plus ingestion metadata';

CREATE SCHEMA IF NOT EXISTS silver
COMMENT 'Silver layer: cleaned, typed and deduplicated data with business-friendly names and PII masked';

CREATE SCHEMA IF NOT EXISTS gold
COMMENT 'Gold layer: dimensional model (facts and dimensions) for analytics and BI';

-- COMMAND ----------

-- MAGIC %md
-- MAGIC ## 3. Landing volume

-- COMMAND ----------

CREATE VOLUME IF NOT EXISTS landing.stg_ehp_raw
COMMENT 'Raw CSV files from the STG_EHP dataset. Layout: /<TABLE_CODE>/*.csv (e.g. /PATN/, /VIST/, /INVN/)';

-- COMMAND ----------

-- MAGIC %md
-- MAGIC ## 4. Validation

-- COMMAND ----------

SHOW SCHEMAS IN health_ehp;

-- COMMAND ----------

SHOW VOLUMES IN health_ehp.landing;

-- COMMAND ----------

-- MAGIC %md
-- MAGIC Files are uploaded to: `/Volumes/health_ehp/landing/stg_ehp_raw/<TABLE_CODE>/`
-- MAGIC
-- MAGIC See [`docs/data_upload.md`](../../docs/data_upload.md) for upload instructions.
