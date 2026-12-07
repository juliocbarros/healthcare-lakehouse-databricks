# Gold data model

> Generated from [`src/common/gold_models.py`](../src/common/gold_models.py) and [`src/gold/sql/`](../src/gold/sql/) by `scripts/generate_gold_docs.py`. Do not edit by hand.

Star schema in `health_ehp.gold`, rebuilt on every run, with KPIs as of **2025-09-27**. Business questions per table: [business_requirements.md](business_requirements.md).

## Relationships

```mermaid
erDiagram
    dim_department ||--o{ dim_room : "department_id"
    dim_department ||--o{ dim_staff : "department_id"
    dim_patient ||--o{ dim_insurance_policy : "patient_id"
    dim_patient ||--o{ fact_visit : "patient_id"
    dim_room ||--o{ fact_visit : "room_id"
    dim_department ||--o{ fact_visit : "department_id"
    dim_patient ||--o{ fact_appointment : "patient_id"
    dim_staff ||--o{ fact_appointment : "doctor_staff_id"
    dim_patient ||--o{ fact_diagnosis : "patient_id"
    dim_department ||--o{ fact_diagnosis : "department_id"
    dim_patient ||--o{ fact_treatment : "patient_id"
    dim_patient ||--o{ fact_medication_usage : "patient_id"
    dim_material ||--o{ fact_medication_usage : "material_sku"
    fact_visit ||--o{ fact_billing : "visit_key"
    dim_patient ||--o{ fact_billing : "patient_id"
    dim_insurance_policy ||--o{ fact_billing : "primary_policy_number"
    fact_billing ||--o{ fact_payment : "bill_key"
    dim_patient ||--o{ fact_payment : "patient_id"
    dim_department ||--o{ fact_department_census_daily : "department_id"
    dim_material ||--o{ fact_inventory_daily : "material_sku"
    dim_material ||--o{ fact_supply : "material_sku"
    dim_vendor ||--o{ fact_supply : "vendor_account"
    fact_supply ||--o{ fact_vendor_payment : "supply_id"
    dim_vendor ||--o{ fact_vendor_payment : "vendor_account"
```

Every fact also joins `dim_date` through its `*_date_key` columns.

## Dimensions

| Table | Grain / purpose | Primary key | Joins to | Data tests |
|---|---|---|---|---|
| [`dim_date`](../src/gold/sql/01_dim_date.sql) | Calendar dimension covering every date found in the data (2022-2028). | `date_key` | - | 2 |
| [`dim_department`](../src/gold/sql/02_dim_department.sql) | Departments with their physical capacity and headcount. | `department_id` | - | 2 |
| [`dim_room`](../src/gold/sql/03_dim_room.sql) | Rooms; patient rooms are the ones used for visits (care, procedures, imaging...). | `room_id` | `dim_department` | 3 |
| [`dim_patient`](../src/gold/sql/04_dim_patient.sql) | Patients (PII already minimized in Silver) enriched with age band, allergy risk and visit history. | `patient_id` | - | 2 |
| [`dim_staff`](../src/gold/sql/05_dim_staff.sql) | Staff (PII minimized) with department, tenure, clinical flag and availability. | `staff_id` | `dim_department` | 3 |
| [`dim_material`](../src/gold/sql/06_dim_material.sql) | One material dimension for medicines and equipment: supply and inventory SKUs point to either. | `material_sku` | - | 2 |
| [`dim_vendor`](../src/gold/sql/07_dim_vendor.sql) | Vendors with a compliance flag for restricted statuses. | `vendor_account` | - | 2 |
| [`dim_insurance_policy`](../src/gold/sql/08_dim_insurance_policy.sql) | Insurance policies with payer category and status at the cutoff date. | `policy_number` | `dim_patient` | 3 |

## Facts

| Table | Grain / purpose | Primary key | Joins to | Data tests |
|---|---|---|---|---|
| [`fact_visit`](../src/gold/sql/10_fact_visit.sql) | One row per visit (visit_ref + patient_id), with length of stay, readmission and clinical activity counts. visit_ref repeats across patients in 12k cases: those visits are kept but flagged, and their diagnosis / treatment / medication counts are left NULL because they cannot be attributed. | `visit_key` | `dim_date`, `dim_department`, `dim_patient`, `dim_room` | 12 |
| [`fact_appointment`](../src/gold/sql/11_fact_appointment.sql) | One row per appointment: no-show, cancellation and conversion into a visit. | `appointment_id` | `dim_date`, `dim_patient`, `dim_staff` | 6 |
| [`fact_diagnosis`](../src/gold/sql/12_fact_diagnosis.sql) | One row per diagnosis. patient_id is resolved through the visit, and left NULL for ambiguous visit refs. | `diagnosis_key` | `dim_date`, `dim_department`, `dim_patient` | 5 |
| [`fact_treatment`](../src/gold/sql/13_fact_treatment.sql) | One row per treatment, with outcome flags. | `treatment_key` | `dim_date`, `dim_patient` | 4 |
| [`fact_medication_usage`](../src/gold/sql/14_fact_medication_usage.sql) | One row per medicine used in a treatment, with an estimated cost from the medicine unit cost. | `medication_usage_key` | `dim_material`, `dim_patient` | 4 |
| [`fact_billing`](../src/gold/sql/20_fact_billing.sql) | One row per bill (visit bills RG + medicine bills MD). Revenue split: the insurer pays amount x coverage, the patient pays the rest in installments (validated on the data: patient installments always add up to amount x (1 - coverage)). Pending review and write-off bills have no split yet / will not be collected. | `bill_key` | `dim_date`, `dim_insurance_policy`, `dim_patient`, `fact_visit` | 10 |
| [`fact_payment`](../src/gold/sql/21_fact_payment.sql) | One row per patient installment, with payment lag and overdue / scheduled flags. | `payment_key` | `dim_date`, `dim_patient`, `fact_billing` | 5 |
| [`fact_department_census_daily`](../src/gold/sql/30_fact_department_census_daily.sql) | Daily inpatient census per department (patients in a patient room on each day) vs capacity. Computed with admission/discharge events and a running sum instead of exploding every stay day. | `census_key` | `dim_date`, `dim_department` | 5 |
| [`fact_inventory_daily`](../src/gold/sql/40_fact_inventory_daily.sql) | Daily stock per material, with stock-out flags and days of cover from the 30-day average consumption. | `inventory_key` | `dim_date`, `dim_material` | 4 |
| [`fact_supply`](../src/gold/sql/41_fact_supply.sql) | One row per supply delivery, with spend, fill rate, vendor compliance and medicine expiry at the cutoff date. Spend = received quantity x unit (case) cost: matches the supply cost the vendor is paid for in 100% of rows. | `supply_id` | `dim_date`, `dim_material`, `dim_vendor` | 7 |
| [`fact_vendor_payment`](../src/gold/sql/42_fact_vendor_payment.sql) | One row per vendor payment term. | `vendor_payment_key` | `dim_date`, `dim_vendor`, `fact_supply` | 5 |

## Business-rule assertions

| Table | Rule |
|---|---|
| `fact_visit` | `discharge_before_admission` |
| `fact_visit` | `inpatients_have_room` |
| `fact_appointment` | `completed_converts_to_visit` |
| `fact_billing` | `patient_installments_match_share` |
| `fact_billing` | `split_adds_up` |
| `fact_department_census_daily` | `census_not_negative` |
| `fact_supply` | `spend_matches_vendor_supply_cost` |

**86 data tests** run after every build; any failure fails the job.
