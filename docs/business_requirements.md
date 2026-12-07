# Business requirements

The Gold layer was designed **from business questions, not from source tables**. This document lists what the
hospital leadership needs to know, how each answer is measured and which Gold table delivers it.

- **Stakeholders:** CEO / board, Chief Medical Officer, CFO / revenue cycle, Chief Nursing Officer, HR, procurement.
- **Reporting date ("as of"):** **2025-09-27**, the last admission in the source. Later dates (planned discharges,
  scheduled appointments and installments) are flagged as future, not counted as history (ADR-005).
- **Baseline values** were computed on the full source data (inventory: batch 1, SKUs A-D) during development and
  are re-checked by the pipeline's data tests on every run.

> ⚠️ The dataset is **synthetic**. Several categorical distributions are uniform (e.g. one third of appointments
> are no-shows) and stays are unusually long. The goal of this project is the data platform and the model; the
> baseline values below show that the KPIs are computable and consistent, not real clinical findings.

---

## 1. Executive scorecard

| # | Question | KPI definition | Gold source | Baseline |
|---|---|---|---|---|
| E1 | How many patients are we treating? | Visits per month (by admission date) | `fact_visit` × `dim_date` | ~44k / month |
| E2 | How long do patients stay? | Average length of stay of visits discharged by the cutoff | `fact_visit.length_of_stay_days` | 94.5 days (median 91.3) |
| E3 | Do we have enough capacity? | Inpatients ÷ patient-room capacity, per department and day | `fact_department_census_daily` | 86.3% avg in 2025 (peak 91.9%) |
| E4 | How much did we bill? | Billed amount up to the cutoff | `fact_billing.billed_amount` | $10.6 B |
| E5 | How much revenue do insurers refuse? | Billed amount with coverage *Insurance Denied* ÷ billed | `fact_billing.coverage_category` | 19.7% |
| E6 | How much do we write off? | Write-off amount ÷ billed | `fact_billing.write_off_amount` | 19.9% |
| E7 | Are patients paying their share? | Patient paid ÷ patient responsibility | `fact_billing` | 98.1% collected |
| E8 | How much agenda capacity is wasted? | No-show appointments ÷ appointments up to the cutoff | `fact_appointment.is_no_show` | 33.2% |
| E9 | Are we discharging patients too early? | Admissions within 30 days of the patient's previous discharge | `fact_visit.is_readmission_30d` | 6.8% |

## 2. Clinical operations and capacity

| # | Question | KPI / analysis | Gold source |
|---|---|---|---|
| C1 | Which departments are overloaded, and when? | Daily census, admissions, discharges and occupancy per department | `fact_department_census_daily` × `dim_department` |
| C2 | How many appointments become visits? | Completed appointments with a matching visit (validated 1:1) | `fact_appointment.converted_to_visit` |
| C3 | Where do no-shows and cancellations concentrate? | No-show / cancellation rate by type, weekday, doctor | `fact_appointment` × `dim_date` × `dim_staff` |
| C4 | Which patients still need follow-up? | Visits with status *Need Follow-Up* (42.0%), actionable list | `fact_visit.needs_follow_up` × `dim_patient` |
| C5 | What is the inpatient vs outpatient mix? | Share of visits with a room (72.7% inpatient) | `fact_visit.is_inpatient` |
| C6 | How is the workload spread across care teams? | Visits and days in hospital per medical team | `fact_visit.medical_team_id` |

## 3. Quality and patient safety

| # | Question | KPI / analysis | Gold source |
|---|---|---|---|
| Q1 | What are we treating? | Diagnosis mix by category, department and month | `fact_diagnosis` |
| Q2 | How accurate are initial diagnoses? | Confirmed (12.5%) vs ruled out (12.5%) | `fact_diagnosis.is_confirmed`, `is_ruled_out` |
| Q3 | Do treatments work? | Treatments *Failed*, *Not Tolerated* or *Declined* (42.8%) by type | `fact_treatment.is_unsuccessful` |
| Q4 | Which conditions drive readmissions? | Readmission rate by diagnosis of the visit (non-ambiguous visits) | `fact_visit` ⋈ `fact_diagnosis` on `visit_ref` |
| Q5 | How many patients carry a high allergy risk? | Patients with a severe allergy or anaphylaxis | `dim_patient.has_severe_allergy` |
| Q6 | What does medication cost per visit? | Quantity × medicine unit cost | `fact_medication_usage.estimated_cost` |

## 4. Revenue cycle

| # | Question | KPI / analysis | Gold source |
|---|---|---|---|
| R1 | Visits or medicines: where does revenue come from? | Billed amount by bill category (visit RG / medicine MD) | `fact_billing.bill_category` |
| R2 | How do insurers perform? | Coverage category mix and denial rate by insurer and plan type | `fact_billing.insurer_name`, `insurance_type` |
| R3 | Who pays what? | Insurer share (amount × coverage) vs patient share (the rest) | `insurance_amount`, `patient_responsibility_amount` |
| R4 | How fast do patients pay? | Days from bill to payment (median 11 days); method mix | `fact_payment.days_after_bill`, `payment_method` |
| R5 | What is overdue? | Pending installments due before the cutoff ($13.7 M) and aging buckets | `patient_overdue_amount`, `patient_aging_bucket` |
| R6 | Is coverage recorded without a policy in force? | Bills with no policy in force at the bill date (30.8%) | `fact_billing.policies_in_force = 0` |

## 5. Workforce

| # | Question | KPI / analysis | Gold source |
|---|---|---|---|
| W1 | Do we have the people we need? | Headcount by department and role (5,411 staff) | `dim_staff`, `dim_department.headcount` |
| W2 | How many staff are actually available? | Staff active / on call / remote / training (62.1%) | `dim_staff.is_available` |
| W3 | What does our payroll cost? | Annual salary by department ($455 M) and per visit | `dim_staff.annual_salary` × `fact_visit` |
| W4 | Patient load per clinician | Daily inpatients ÷ clinical staff per department | `fact_department_census_daily` × `dim_staff.is_clinical` |
| W5 | Retention risk | Tenure and years in current role | `dim_staff.tenure_years`, `years_in_role` |

## 6. Supply chain and vendors

| # | Question | KPI / analysis | Gold source |
|---|---|---|---|
| S1 | Do we run out of stock? | Material-days with closing stock ≤ 0 (9.6%) | `fact_inventory_daily.is_stockout` |
| S2 | How long will current stock last? | Days of cover from the 30-day average consumption | `fact_inventory_daily.days_of_cover` |
| S3 | Do vendors deliver what we order? | Fill rate = received ÷ ordered (90.1%) | `fact_supply.fill_rate` |
| S4 | Are we buying from restricted vendors? | Spend with blacklisted / suspended / terminated vendors (42.1%) | `fact_supply.is_restricted_vendor` |
| S5 | Which batches are about to expire? | Medicine batches expiring ≤ 90 days after the cutoff (39,901) | `fact_supply.expiry_status` |
| S6 | What do we still owe vendors? | Incomplete payment terms and balance after payment | `fact_vendor_payment` |

## 7. Data trust

Leadership will only use numbers it trusts, so data health is part of the product:

| Signal | Where |
|---|---|
| Rows rejected by quality rules (currently 0) | `silver.dq_quarantine` |
| Visits whose reference repeats across patients (24,557 rows) | `fact_visit.is_ambiguous_ref` |
| Reporting date and future-dated records | `CUTOFF_DATE`, `is_after_cutoff` flags |
| Every Gold table passed its keys, relationships and business-rule tests | Gold build output (86 tests) |

---

## Out of scope: questions the data cannot answer

| Question | Why not |
|---|---|
| Mortality and detailed clinical outcomes | Only record statuses are available |
| Cost per procedure or margin | Bills carry charges, not costs |
| Vendor lead time | There is no order date, only manufacturing and receipt dates |
| Amount actually paid by insurers | Only the coverage category is recorded, not remittances |
| Medication given to a patient allergic to it | Medicine names are synthetic and do not match allergy names |
