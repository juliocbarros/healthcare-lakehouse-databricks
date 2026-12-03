# Data upload

The raw data is **not** stored in this repository (size + Kaggle licensing).

## 1. Download

Download the dataset from Kaggle:
[Health Care Data Set (20+ Tables)](https://www.kaggle.com/datasets/moid1234/health-care-data-set-20-tables)

## 2. Create the Unity Catalog objects

Run the notebook [`src/00_setup/01_create_catalog_schemas_volume.sql`](../src/00_setup/01_create_catalog_schemas_volume.sql).

## 3. Upload the CSV files

Target layout — one sub-folder per source table code:

```
/Volumes/health_ehp/landing/stg_ehp_raw/
├── PATN/   STG_EHP__PATN*.csv
├── VIST/   STG_EHP__VIST*.csv
├── INVN/   STG_EHP__INVN*.csv   (98 files, ~6.4 GB)
└── ...
```

### Option A — Databricks UI (small tables)

Catalog Explorer → `health_ehp` → `landing` → `stg_ehp_raw` → **Upload to this volume**.

### Option B — Databricks CLI (recommended for large tables such as INVN)

```bash
databricks auth login --host https://<your-workspace>.cloud.databricks.com
databricks fs cp -r ./STG_EHP_DATASET/INVN dbfs:/Volumes/health_ehp/landing/stg_ehp_raw/INVN
```
