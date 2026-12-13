# Healthcare Lakehouse on Databricks

End-to-end data engineering project that turns the raw extracts of a (synthetic) **hospital information system** into an analytics-ready **star schema**, using the **Medallion Architecture** on **Databricks** with **Unity Catalog**, **Delta Lake** and **PySpark**.

> 🚧 **Status:** in progress. See the [roadmap](#roadmap).

---

## Dashboard

![Healthcare Executive Overview](dashboards/executive_overview.png)

Databricks AI/BI dashboard on the Gold layer: scorecard, activity, capacity, revenue and payer mix.
Details and findings: [dashboards/README.md](dashboards/README.md).

### Power BI report (🚧 in progress)

![Power BI Executive Overview](dashboards/PowerBI/powerbi_executive_overview.png)

Power BI report on the same Gold layer: Import model with 14 relationships and 29 DAX measures
(like-for-like YoY, occupancy, length of stay, readmissions, denial and collection rates), versioned as a
**PBIP** project (TMDL + PBIR) so every change is reviewable in Git. The *Executive Overview* page is done;
the *Revenue Cycle* page is under construction. Details: [dashboards/README.md](dashboards/README.md#power-bi-report-in-progress).

## Business context

A hospital network exports 22 operational tables (patients, appointments, visits, diagnoses, treatments, medications, billing, payments, insurance, staff, inventory and suppliers) as daily CSV extracts. The goal is to build a reliable, governed lakehouse that supports **clinical**, **financial** and **supply-chain** KPIs, such as:

- Patient volume and visit trends by department
- Revenue, outstanding balance and payment lag
- Diagnosis and treatment mix
- Inventory levels and stock-outs

## Architecture

```mermaid
flowchart LR
    A[Kaggle CSVs<br/>22 tables · 127 files] -->|Upload| B[(Landing<br/>UC Volume)]
    B -->|Auto Loader| C[(Bronze<br/>raw Delta)]
    C -->|PySpark · data quality| D[(Silver<br/>clean · typed · PII masked)]
    D -->|Dimensional modeling| E[(Gold<br/>star schema)]
    E --> F[AI/BI Dashboard]
    E --> G[Power BI report]
```

| Layer   | Unity Catalog object               | Responsibility                                            |
|---------|------------------------------------|-----------------------------------------------------------|
| Landing | `health_ehp.landing.stg_ehp_raw`   | Raw files exactly as received                             |
| Bronze  | `health_ehp.bronze`                | Raw Delta tables + ingestion metadata (file, timestamp)   |
| Silver  | `health_ehp.silver`                | Typing, deduplication, data quality rules, PII masking    |
| Gold    | `health_ehp.gold`                  | Facts and dimensions for BI                               |

## Tech stack

Databricks (Free Edition) · Unity Catalog · Delta Lake · PySpark · Spark SQL · Auto Loader · Declarative Automation Bundles · GitHub Actions

## Repository structure

```
├── databricks.yml        # Bundle definition (jobs & pipelines as code)
├── src/
│   ├── common/           # Shared config & naming conventions (unit tested)
│   ├── 00_setup/         # Catalog, schemas, volume
│   ├── bronze/           # Ingestion
│   ├── silver/           # Spec-driven cleansing, dedup, quarantine & PII masking
│   └── gold/             # Star schema: one SQL model per table + build/test notebook
├── scripts/              # Data upload and docs generators
├── tests/                # Unit tests (pytest)
├── docs/                 # Requirements, data models, decisions (ADRs)
├── dashboards/           # AI/BI dashboard + Power BI project (PBIP), screenshots and findings
└── .github/workflows/    # CI
```

## Key engineering decisions

Full records in [`docs/decisions.md`](docs/decisions.md).

- **ADR-001** · Incremental, batch-based loading of a 90M-row inventory table within Free Edition compute limits
- **ADR-002** · Excluding a duplicated source file at landing, with deduplication in Silver as a safety net
- **ADR-003** · CI/CD with bundles and a least-privilege service principal (and why not OIDC on Free Edition)
- **ADR-004** · Metadata-driven Silver with quarantine, conservation checks and PII minimization
- **ADR-005** · Gold star schema driven by business questions, built as SQL models with data tests

## CI/CD

```mermaid
flowchart LR
    A[feature branch] -->|Pull Request| B[CI<br/>ruff · pytest · bundle validate]
    B -->|merge to main| C[CD<br/>bundle deploy -t prod]
    C --> D[Databricks job<br/>runs as service principal]
```

- **CI** runs on every pull request: lint, unit tests and Databricks bundle validation.
- **CD** deploys the job to the `prod` target on every merge to `main`, authenticated with a
  dedicated service principal (OAuth M2M). See [ADR-003](docs/decisions.md).
- **Quality gates:** Bronze is reconciled against the source files, and Silver asserts row conservation
  (`bronze = silver + quarantine + duplicates`) and the known duplicate counts. Any mismatch fails the job.
- **Tests:** 166 unit and Spark tests on every PR, plus 86 data tests on the Gold tables after every pipeline run.

## How to run

1. Download the dataset — see [`docs/data_upload.md`](docs/data_upload.md).
2. Run [`src/00_setup/01_create_catalog_schemas_volume.sql`](src/00_setup/01_create_catalog_schemas_volume.sql).
3. Upload the CSV files with [`scripts/upload_to_volume.ps1`](scripts/upload_to_volume.ps1).
4. Run the job `healthcare-lakehouse-pipeline` (deployed by CD):
   Bronze ingestion → Bronze reconciliation → Silver build → Gold build + data tests.
5. Grant read access to analysts with [`src/00_setup/02_grant_read_access.sql`](src/00_setup/02_grant_read_access.sql)
   and import the dashboard from [`dashboards/`](dashboards/).

## Roadmap

- [x] Repository and project structure
- [x] Unity Catalog setup (catalog, schemas, volume)
- [x] Landing upload script (batch loading for large tables)
- [x] Bronze ingestion with Auto Loader (incremental, lineage columns, schema rescue)
- [x] Bronze reconciliation quality gate
- [x] Orchestration job (bundle) + CI/CD with service principal
- [x] Silver: metadata-driven typing, dedup, quarantine and PII minimization ([data model](docs/silver_data_model.md))
- [x] Business requirements: leadership questions mapped to KPIs ([doc](docs/business_requirements.md))
- [x] Gold star schema: 8 dimensions, 11 facts, 86 data tests ([data model](docs/gold_data_model.md))
- [x] Executive dashboard (Databricks AI/BI)
- [ ] Power BI report: semantic model and Executive Overview done, Revenue Cycle page in progress

## Dataset

[Health Care Data Set (20+ Tables)](https://www.kaggle.com/datasets/moid1234/health-care-data-set-20-tables) on Kaggle.
All data is **synthetic**; no real patient information is used. PII masking is implemented to demonstrate healthcare data-handling best practices.

## Author

**Julio Barros** — Data Engineer / BI Developer · [GitHub](https://github.com/juliocbarros)
