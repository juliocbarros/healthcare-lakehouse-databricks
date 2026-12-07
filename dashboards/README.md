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
