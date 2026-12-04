# Data upload

The raw data is **not** stored in this repository (size + Kaggle licensing).

## 1. Download

Download the dataset from Kaggle:
[Health Care Data Set (20+ Tables)](https://www.kaggle.com/datasets/moid1234/health-care-data-set-20-tables)

Expected local layout (22 tables, 127 files):

```
STG_EHP_DATASET/
├── STG_EHP__PATN.csv            # 17 single-file tables
├── STG_EHP__VIST.csv
├── ...
├── STG_EHP__DIAG/               # 5 multi-part tables
├── STG_EHP__INVN/               # 98 files, ~6.4 GB
├── STG_EHP__PMNT/
├── STG_EHP__TMMD/
└── STG_EHP__VPMT/
```

## 2. Create the Unity Catalog objects

Run the notebook [`src/00_setup/01_create_catalog_schemas_volume.sql`](../src/00_setup/01_create_catalog_schemas_volume.sql).

## 3. Install and authenticate the Databricks CLI (Windows)

```powershell
winget install Databricks.DatabricksCLI
databricks auth login --host https://<your-workspace>.cloud.databricks.com
```

## 4. Upload the files

[`scripts/upload_to_volume.ps1`](../scripts/upload_to_volume.ps1) routes every file to `/<TABLE_CODE>/` in the volume:

```powershell
# All tables + INVN batch 1  (43 files, ~2.5 GB)
.\scripts\upload_to_volume.ps1 -SourceDir "<path>\STG_EHP_DATASET"

# Later: remaining INVN batches, incrementally
.\scripts\upload_to_volume.ps1 -SourceDir "<path>\STG_EHP_DATASET" -InvnBatches 2,3 -OnlyInvn
```

Resulting layout:

```
/Volumes/health_ehp/landing/stg_ehp_raw/
├── ALGY/  APPT/  BILL/  DIAG/  DPMT/  EQPM/  INSR/  INVN/
├── MDBL/  MDCN/  MEDT/  PATN/  PMNT/  PTAL/  ROMS/  SPLY/
└── STFF/  TMMD/  TRTM/  VIST/  VNDR/  VPMT/
```

Why INVN is loaded in batches and why one TMMD file is skipped: see [`decisions.md`](decisions.md).
