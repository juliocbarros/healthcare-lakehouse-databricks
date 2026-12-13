# Dashboards

## Healthcare Executive Overview (Databricks AI/BI)

![Healthcare Executive Overview](executive_overview.png)

One-page scorecard for hospital leadership, built on the Gold star schema. It answers the executive questions
**E1–E9** of [business_requirements.md](../docs/business_requirements.md).

| Section | Widgets | Gold source |
|---|---|---|
| Scorecard | Visits · Avg length of stay · 30-day readmission · Avg occupancy · Billed | `fact_visit`, `fact_department_census_daily`, `fact_billing` |
| Activity | Visits per month, inpatient vs outpatient | `fact_visit` |
| Capacity | Average occupancy by department | `fact_department_census_daily` × `dim_department` |
| Revenue | Billed amount per month by coverage (covered, denied, pending review, write-off) | `fact_billing` |
| Payers | Bills, billed amount, denial rate and write-offs by insurance type | `fact_billing` |

**Filters:** date range (applies to every chart) and department (occupancy and visits).
KPIs are reported as of the cutoff date **2025-09-27** (ADR-005).

### What the data shows

- **Billing ramps up during the first months of 2024** and then stabilizes around $350M per month: bills are
  issued at discharge and stays last about three months, so patients admitted in January are billed in spring.
- **Pending insurance reviews only appear in the most recent month**, as expected for bills still being assessed.
- **Denial rate is flat (~20%) across insurers**: a property of the synthetic data, documented in the requirements.
  With real data this table is where the revenue cycle team would find the payers that deny the most.

### Files

| File | Content |
|---|---|
| `healthcare_executive_overview.lvdash.json` | Dashboard definition exported from Databricks (datasets, widgets, layout) |
| `executive_overview.png` | Screenshot of the published dashboard |

To recreate it: in Databricks, **Dashboards → Create → Import dashboard from file** and select the `.lvdash.json`.
The reader needs `SELECT` on the Gold tables: see [`src/00_setup/02_grant_read_access.sql`](../src/00_setup/02_grant_read_access.sql).

## Power BI report

![Power BI Executive Overview](PowerBI/powerbi_executive_overview.png)

A second front end on the same Gold tables, built in Power BI Desktop and saved as a **Power BI Project (PBIP)**:
the semantic model is stored as TMDL and the report as PBIR, so both are plain text and reviewable in pull requests.

| Page | Status | Content |
|---|---|---|
| Executive Overview | ✅ Done | Visits, avg length of stay, 30-day readmission, bed occupancy, billed amount; monthly visits vs prior year; occupancy by department; appointment outcomes; billed amount by coverage outcome |
| Revenue Cycle | ✅ Done | Billed amount, insurer share, patient collection, denial rate, patient overdue; insurer vs patient share with denial rate; patient balance by aging bucket; payer scorecard; billed amount by insurance type |

### Semantic model

- **Tables:** 5 dimensions (`dim_date`, `dim_department`, `dim_patient`, `dim_room`, `dim_insurance_policy`) and
  4 facts (`fact_visit`, `fact_appointment`, `fact_billing`, `fact_department_census_daily`) in Import mode.
- **Relationships:** 14, single direction; `dim_date` is the marked date table, with an inactive relationship on the
  discharge date activated by `USERELATIONSHIP` for the *Discharges* measure.
- **Measures:** 29 in `_Measures`, grouped in display folders (Activity, Quality, Capacity, Appointments, Revenue).
  Prior-year measures compare like-for-like periods up to the cutoff date **2025-09-27**, so a partial 2025 is never
  compared with a full 2024.
- **Connection:** Power Query parameters `DatabricksHost`, `DatabricksHttpPath` and `Catalog` point to a SQL warehouse;
  change them to use another workspace. Credentials are never stored in the project.
- **Values match the Databricks dashboard** (917,331 visits, 94.5-day ALOS, 6.8% readmission, 77.0% occupancy, $10.6bn billed).

### Files

| Path | Content |
|---|---|
| `PowerBI/healthcare_lakehouse.pbip` | Entry point: open it in Power BI Desktop |
| `PowerBI/healthcare_lakehouse.SemanticModel/` | Model definition (TMDL): tables, relationships, measures, parameters |
| `PowerBI/healthcare_lakehouse.Report/` | Report definition (PBIR): pages, visuals, theme |
| `PowerBI/assets/` | Custom theme (`healthcare_theme.json`) and page backgrounds |

The data cache (`.pbi/cache.abf`) and local settings are git-ignored: after opening the project, sign in to Databricks
and click **Refresh**. The reader needs `SELECT` on the Gold tables.
