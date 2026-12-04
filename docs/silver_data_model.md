# Silver data model

> Generated from [`src/common/silver_specs.py`](../src/common/silver_specs.py) by `scripts/generate_silver_docs.py`. Do not edit by hand.

All tables live in `health_ehp.silver`, carry the lineage columns `_source_file`, `_ingested_at` and `_silver_processed_at`, and are rebuilt from Bronze on every run. Rows that fail data quality rules are kept in `silver.dq_quarantine`.

## Tables

| Silver table | Source | Primary key | Columns | PII handling | Known duplicates |
|---|---|---|---|---|---|
| [`allergy`](#allergy) | `STG_EHP__ALGY` | `allergy_id` | 2 | - | 0 |
| [`appointment`](#appointment) | `STG_EHP__APPT` | `appointment_id` | 9 | - | 0 |
| [`bill`](#bill) | `STG_EHP__BILL` | `visit_ref, patient_id` | 7 | - | 0 |
| [`department`](#department) | `STG_EHP__DPMT` | `department_id` | 4 | - | 0 |
| [`diagnosis`](#diagnosis) | `STG_EHP__DIAG` | `visit_ref, diagnosis_seq` | 11 | - | 0 |
| [`equipment`](#equipment) | `STG_EHP__EQPM` | `equipment_id` | 11 | - | 0 |
| [`insurance_policy`](#insurance_policy) | `STG_EHP__INSR` | `policy_number` | 10 | - | 0 |
| [`inventory_daily`](#inventory_daily) | `STG_EHP__INVN` | `material_sku, inventory_date` | 12 | - | varies by batch |
| [`medical_team_member`](#medical_team_member) | `STG_EHP__MEDT` | `medical_team_id, staff_id` | 5 | - | 235 |
| [`medicine`](#medicine) | `STG_EHP__MDCN` | `medicine_id` | 17 | - | 0 |
| [`medicine_bill`](#medicine_bill) | `STG_EHP__MDBL` | `visit_ref, patient_id` | 7 | - | 0 |
| [`patient`](#patient) | `STG_EHP__PATN` | `patient_id` | 15 | 11 | 0 |
| [`patient_allergy`](#patient_allergy) | `STG_EHP__PTAL` | `patient_id, allergy_id` | 6 | - | 13,249 |
| [`payment`](#payment) | `STG_EHP__PMNT` | `bill_ref, patient_id, bill_type_code, installment_no` | 13 | 1 | 0 |
| [`room`](#room) | `STG_EHP__ROMS` | `room_id` | 7 | - | 4 |
| [`staff`](#staff) | `STG_EHP__STFF` | `staff_id` | 18 | 6 | 85 |
| [`supply`](#supply) | `STG_EHP__SPLY` | `supply_id` | 16 | - | 0 |
| [`treatment`](#treatment) | `STG_EHP__TRTM` | `visit_ref, treatment_seq` | 10 | - | 0 |
| [`treatment_medication`](#treatment_medication) | `STG_EHP__TMMD` | `visit_ref, medication_seq` | 12 | - | 0 |
| [`vendor`](#vendor) | `STG_EHP__VNDR` | `vendor_account` | 10 | - | 0 |
| [`vendor_payment`](#vendor_payment) | `STG_EHP__VPMT` | `supply_id, term_no` | 13 | 2 | 0 |
| [`visit`](#visit) | `STG_EHP__VIST` | `visit_ref, patient_id` | 11 | - | 0 |

## allergy

allergy_id keeps leading zeros ('007').

| Column | Type | Source | Rule |
|---|---|---|---|
| `allergy_id` 🔑 | string | `ALG_ID` |  |
| `allergy_name` | string | `ALG_NAME` |  |

## appointment

| Column | Type | Source | Rule |
|---|---|---|---|
| `appointment_id` 🔑 | string | `REFR_NO` |  |
| `patient_id` | string | `PAT_ID` |  |
| `appointment_at` | timestamp | `APT_TIME` | parsed from `yyyy-MM-dd HH:mm:ss` |
| `booked_by_staff_id` | string | `CTD_ID` |  |
| `doctor_staff_id` | string | `DOC_ID` |  |
| `status_code` | smallint | `ASTAT_CD` |  |
| `status` | string | `ASTAT_DES` |  |
| `appointment_type_code` | smallint | `ATYPE_CD` |  |
| `appointment_type` | string | `ATYPE_DES` |  |

## bill

Regular visit bill (type RG).

| Column | Type | Source | Rule |
|---|---|---|---|
| `visit_ref` 🔑 | string | `REFR_NO` |  |
| `patient_id` 🔑 | string | `PAT_ID` |  |
| `billed_at` | timestamp | `BILL_DATE` | parsed from `yyyy-MM-dd HH:mm:ss` |
| `amount` | decimal(12,2) | `BILL_AMT` | rounded to 2 decimals |
| `status_code` | smallint | `BSTAT_CD` |  |
| `status` | string | `BSTAT_DES` |  |
| `bill_type_code` | string | `BTYPE_CD` |  |

## department

| Column | Type | Source | Rule |
|---|---|---|---|
| `department_id` 🔑 | string | `DEP_ID` |  |
| `department_name` | string | `DEP_NAME` |  |
| `description` | string | `DEP_DES` |  |
| `location` | string | `DEP_LOC` |  |

## diagnosis

DIG_TOT is a count (1-6), not a cost as the ERD states.

| Column | Type | Source | Rule |
|---|---|---|---|
| `visit_ref` 🔑 | string | `REFR_NO` |  |
| `diagnoses_in_visit` | smallint | `DIG_TOT` |  |
| `diagnosed_at` | timestamp | `DIG_EN` | parsed from `yyyy-MM-dd HH:mm:ss` |
| `diagnosis_seq` 🔑 | smallint | `DIG_SEQ` |  |
| `diagnosis_code` | smallint | `DIG_CD` |  |
| `diagnosis` | string | `DIG_DES` |  |
| `status_code` | smallint | `DSTAT_CD` |  |
| `status` | string | `DSTAT_DES` |  |
| `recommended_treatment_type_code` | smallint | `DTYPE_CD` |  |
| `recommended_treatment_type` | string | `DTYPE_DES` |  |
| `room_id` | string | `ROM_ID` |  |

## equipment

| Column | Type | Source | Rule |
|---|---|---|---|
| `equipment_id` 🔑 | string | `EQP_ID` |  |
| `equipment_name` | string | `EQP_NAME` |  |
| `use_type_code` | smallint | `TYPE_CD` |  |
| `use_type` | string | `TYPE_DES` |  |
| `category_1` | string | `EQP_CAT__1` |  |
| `category_2` | string | `EQP_CAT__2` |  |
| `category_3` | string | `EQP_CAT__3` |  |
| `model_number` | string | `MODL_NO` |  |
| `storage_location` | string | `STRG_LOC` |  |
| `status_code` | smallint | `ESTAT_CD` |  |
| `status` | string | `ESTAT_DES` |  |

## insurance_policy

Insurer phone normalized to digits (source mixes '(432)390-5817' and '4728161774').

| Column | Type | Source | Rule |
|---|---|---|---|
| `policy_number` 🔑 | string | `POL_NO` |  |
| `patient_id` | string | `PAT_ID` |  |
| `insurer_name` | string | `COM_NAME` |  |
| `insurance_type_code` | string | `ITYPE_CD` |  |
| `insurance_type` | string | `ITYPE_DES` |  |
| `policy_start_date` | date | `POL_ST` | parsed from `M/d/yyyy H:mm` |
| `policy_end_date` | date | `POL_ED` | parsed from `M/d/yyyy H:mm` |
| `status_code` | smallint | `ISTAT_CD` |  |
| `status` | string | `ISTAT_DES` |  |
| `insurer_phone` | string | `CON_NO` | `regexp_replace(value, '[^0-9]', '')` |

## inventory_daily

Negative closing stock is flagged (is_negative_stock), not filtered. Duplicates vary by batch.

| Column | Type | Source | Rule |
|---|---|---|---|
| `material_sku` 🔑 | string | `MAT_SKU` |  |
| `inventory_date` 🔑 | date | `INGTN_TS` | parsed from `yyyy-MM-dd` |
| `opening_qty` | decimal(10,2) | `OPEN_QTY` | rounded to 2 decimals |
| `opened_by_staff_id` | string | `OPEN_STF` |  |
| `received_qty` | decimal(10,2) | `RCVD_QTY` | rounded to 2 decimals |
| `received_by_staff_id` | string | `RCVD_STF` |  |
| `issued_qty` | decimal(10,2) | `ISSD_QTY` | rounded to 2 decimals |
| `issued_by_staff_id` | string | `ISSD_STF` |  |
| `closing_qty` | decimal(10,2) | `CLSD_QTY` | rounded to 2 decimals |
| `closed_by_staff_id` | string | `CLSD_STF` |  |
| `verified_by_staff_id` | string | `VRFC_STF` |  |
| `is_negative_stock` | derived | - | ``closing_qty` < 0` |

## medical_team_member

TEAM_NO is the team size (3-8). Use staff.role for job roles; team_role codes are inconsistent.

| Column | Type | Source | Rule |
|---|---|---|---|
| `medical_team_id` 🔑 | string | `MEDT_ID` |  |
| `team_size` | smallint | `TEAM_NO` |  |
| `staff_id` 🔑 | string | `STF_ID` |  |
| `team_role_code` | smallint | `ROLE_CD` |  |
| `team_role` | string | `ROLE_DES` |  |

## medicine

| Column | Type | Source | Rule |
|---|---|---|---|
| `medicine_id` 🔑 | string | `MED_ID` |  |
| `medicine_name` | string | `MED_NAME` |  |
| `medicine_type_code` | smallint | `TYPE_CD` |  |
| `medicine_type` | string | `TYPE_DES` |  |
| `form_code` | smallint | `FORM_CD` |  |
| `form` | string | `FORM_DES` |  |
| `strength` | decimal(10,2) | `STRN_NO` | rounded to 2 decimals |
| `strength_unit` | string | `STRN_UN` |  |
| `storage_code` | smallint | `STRG_CD` |  |
| `storage_condition` | string | `STRG_DES` |  |
| `pack_quantity` | decimal(10,2) | `FMQTY_NO` | rounded to 2 decimals |
| `pack_unit` | string | `FMQTY_UN` |  |
| `regulatory_status_code` | smallint | `MSTAT_CD` |  |
| `regulatory_status` | string | `MSTAT_DES` |  |
| `shelf_life_months` | smallint | `EXP_MON` |  |
| `units_per_case` | smallint | `UN_P_CS` |  |
| `unit_cost` | decimal(10,2) | `COST_UN` | rounded to 2 decimals |

## medicine_bill

Medicine bill (type MD).

| Column | Type | Source | Rule |
|---|---|---|---|
| `visit_ref` 🔑 | string | `REFR_NO` |  |
| `patient_id` 🔑 | string | `PAT_ID` |  |
| `billed_at` | timestamp | `BILL_DATE` | parsed from `yyyy-MM-dd HH:mm:ss` |
| `amount` | decimal(12,2) | `BILL_AMT` | rounded to 2 decimals |
| `status_code` | smallint | `BSTAT_CD` |  |
| `status` | string | `BSTAT_DES` |  |
| `bill_type_code` | string | `BTYPE_CD` |  |

## patient

PII minimized: names reduced to initials, emergency contact removed, ID hashed, birth date to year.

| Column | Type | Source | Rule |
|---|---|---|---|
| `patient_id` 🔑 | string | `PAT_ID` |  |
| `first_name_initial` | string | `F_NAME` | 🔒 masked: initial |
| `last_name_initial` | string | `L_NAME` | 🔒 masked: initial |
| `gender_code` | smallint | `GEN_CD` |  |
| `gender` | string | `GEN_DES` |  |
| `birth_year` | int | `DT_BRT` | 🔒 masked: year only |
| `phone_masked` | string | `CON_NO` | 🔒 masked: last 4 digits |
| `email_domain` | string | `EM_ADD` | 🔒 masked: domain only |
| `blood_type` | string | `B_TYPE` |  |
| `marital_status` | string | `MAR_ST` |  |
| `national_id_state` | string | `NAT_ID_S` |  |
| `national_id_type` | string | `NAT_ID_T` |  |
| `national_id_hash` | string | `NAT_ID_N` | 🔒 masked: sha-256 hash |
| `national_id_expiry_date` | date | `NAT_ID_E` | parsed from `M/d/yyyy` |
| `source_ingested_at` | timestamp | `INGST_TMSTMP` | parsed from `M/d/yyyy H:mm` |

Dropped (not carried to Silver): `M_NAME`, `EC_F_NAME`, `EC_L_NAME`, `EC_M_NAME`, `EC_CON_NO`

## patient_allergy

allergy_id left-padded to 3 digits to match allergy. Repeated patient+allergy pairs deduplicated.

| Column | Type | Source | Rule |
|---|---|---|---|
| `patient_id` 🔑 | string | `PAT_ID` |  |
| `allergy_id` 🔑 | string | `ALG_ID` | `lpad(value, 3, '0')` |
| `severity_code` | smallint | `SVR_CD` |  |
| `severity` | string | `SVR_DES` |  |
| `reaction_code` | smallint | `RCT_CD` |  |
| `reaction` | string | `RCT_DES` |  |

## payment

Amounts rounded to 2 decimals. Card/account number reduced to its last 4 digits.

| Column | Type | Source | Rule |
|---|---|---|---|
| `bill_ref` 🔑 | string | `REFR_NO` |  |
| `patient_id` 🔑 | string | `PAT_ID` |  |
| `bill_type_code` 🔑 | string | `BTYPE_CD` |  |
| `bill_total_amount` | decimal(12,2) | `TOT_PMNT` | rounded to 2 decimals |
| `installment_count` | smallint | `PMNT_TMS` |  |
| `installment_no` 🔑 | smallint | `PMNT_NO` |  |
| `paid_at` | timestamp | `PMNT_DATE` | parsed from `yyyy-MM-dd HH:mm:ss` |
| `amount` | decimal(12,2) | `PMNT_AMT` | rounded to 2 decimals |
| `payment_method_code` | smallint | `METH_CD` |  |
| `payment_method` | string | `METH_DES` |  |
| `status_code` | smallint | `PSTAT_CD` |  |
| `status` | string | `PSTAT_DES` |  |
| `payment_instrument_last4` | string | `PMNT_IF` | 🔒 masked: last 4 digits |

## room

| Column | Type | Source | Rule |
|---|---|---|---|
| `room_id` 🔑 | string | `ROM_ID` |  |
| `department_id` | string | `DEP_ID` |  |
| `purpose_code` | smallint | `PRPS_CD` |  |
| `purpose` | string | `PRPS_DES` |  |
| `room_size_code` | smallint | `RTYPE_CD` |  |
| `room_size` | string | `RTYPE_DES` |  |
| `capacity` | smallint | `CPCT_NO` |  |

## staff

85 rows reuse another person's staff_id: the most recently ingested record is kept.

| Column | Type | Source | Rule |
|---|---|---|---|
| `staff_id` 🔑 | string | `STF_ID` |  |
| `first_name_initial` | string | `F_NAME` | 🔒 masked: initial |
| `last_name_initial` | string | `L_NAME` | 🔒 masked: initial |
| `gender_code` | smallint | `GEN_CD` |  |
| `gender` | string | `GEN_DES` |  |
| `birth_year` | int | `DT_BRT` | 🔒 masked: year only |
| `department_id` | string | `DEP_ID` |  |
| `role_code` | smallint | `ROLE_CD` |  |
| `role` | string | `ROLE_DES` |  |
| `phone_masked` | string | `CON_NO` | 🔒 masked: last 4 digits |
| `email_domain` | string | `EM_ADD` | 🔒 masked: domain only |
| `status_code` | smallint | `STAT_CD` |  |
| `status` | string | `STAT_DES` |  |
| `hire_date` | date | `HIRE_DATE` | parsed from `M/d/yyyy` |
| `role_start_date` | date | `ROLE_DATE` | parsed from `M/d/yyyy` |
| `annual_salary` | decimal(12,2) | `SAL_YR` | rounded to 2 decimals |
| `monthly_salary` | decimal(12,2) | `SAL_MN` | rounded to 2 decimals |
| `source_ingested_at` | timestamp | `INGST_TMSTMP` | parsed from `M/d/yyyy H:mm` |

Dropped (not carried to Silver): `M_NAME`

## supply

material_sku points to medicine OR equipment (resolved in Gold by a material dimension).

| Column | Type | Source | Rule |
|---|---|---|---|
| `supply_id` 🔑 | string | `SPL_ID` |  |
| `material_sku` | string | `MAT_SKU` |  |
| `vendor_account` | string | `VEN_ACC` |  |
| `batch_number` | string | `BTCH_NO` |  |
| `batch_size` | int | `BTCH_SZ` |  |
| `manufactured_date` | date | `MFG_DATE` | parsed from `yyyy-MM-dd` |
| `supplied_qty` | decimal(10,2) | `SPL_QTY` | rounded to 2 decimals |
| `unit_of_measure` | string | `SPL_UOM` |  |
| `unit_cost` | decimal(12,2) | `SPL_UCT` | rounded to 2 decimals |
| `warehouse_location` | string | `WHS_LOC` |  |
| `pallet_id` | string | `PAL_ID` |  |
| `received_date` | date | `RCVD_DATE` | parsed from `yyyy-MM-dd` |
| `received_qty` | decimal(10,2) | `RCVD_QTY` | rounded to 2 decimals |
| `received_by_staff_id` | string | `RCVD_STF` |  |
| `verified_date` | date | `VRFC_DATE` | parsed from `yyyy-MM-dd` |
| `verified_by_staff_id` | string | `VRFC_STF` |  |

## treatment

| Column | Type | Source | Rule |
|---|---|---|---|
| `visit_ref` 🔑 | string | `REFR_NO` |  |
| `treatments_in_visit` | smallint | `TRTM_TOT` |  |
| `treated_at` | timestamp | `TRTM_EN` | parsed from `yyyy-MM-dd HH:mm:ss` |
| `treatment_type_code` | smallint | `TTYPE_CD` |  |
| `treatment_type` | string | `TTYPE_DES` |  |
| `treatment_code` | smallint | `TRTM_CD` |  |
| `treatment` | string | `TRTM_DES` |  |
| `status_code` | smallint | `TSTAT_CD` |  |
| `status` | string | `TSTAT_DES` |  |
| `treatment_seq` 🔑 | smallint | `TRTM_SEQ` |  |

## treatment_medication

Safety net for ADR-002: the duplicated source file would surface here as duplicates.

| Column | Type | Source | Rule |
|---|---|---|---|
| `visit_ref` 🔑 | string | `REFR_NO` |  |
| `medications_in_visit` | smallint | `MEDS_TOT` |  |
| `medication_seq` 🔑 | smallint | `MEDS_SEQ` |  |
| `medicine_id` | string | `MED_ID` |  |
| `quantity` | decimal(10,2) | `QTY_NO` | rounded to 2 decimals |
| `dosage_code` | smallint | `DOS_CD` |  |
| `dosage` | string | `DOS_DES` |  |
| `frequency_code` | smallint | `FREQ_CD` |  |
| `frequency` | string | `FREQ_DES` |  |
| `route_code` | smallint | `RUTE_CD` |  |
| `route` | string | `RUTE_DES` |  |
| `unit_dose` | decimal(10,2) | `UNIT_DOS` | rounded to 2 decimals |

## vendor

country_phone_code is the international dialing code (1, 49, 55...), not ISO.

| Column | Type | Source | Rule |
|---|---|---|---|
| `vendor_account` 🔑 | string | `VEN_ACC` |  |
| `vendor_name` | string | `VEN_NAME` |  |
| `vendor_type` | string | `VEN_TYPE` |  |
| `license_number` | string | `LCNS_NO` |  |
| `country` | string | `CTRY_NAME` |  |
| `country_phone_code` | string | `CTRY_CD` |  |
| `contact_phone` | string | `CTRY_CON_NO` |  |
| `status_code` | smallint | `VSTAT_CD` |  |
| `status` | string | `VSTAT_DES` |  |
| `source_ingested_at` | timestamp | `INGST_TMSTMP` | parsed from `M/d/yyyy H:mm` |

## vendor_payment

Vendor bank account and wire numbers reduced to their last 4 characters.

| Column | Type | Source | Rule |
|---|---|---|---|
| `payment_ref` | string | `REFR_NO` |  |
| `supply_id` 🔑 | string | `SPL_ID` |  |
| `supply_cost` | decimal(14,2) | `SPL_CST` | rounded to 2 decimals |
| `term_count` | smallint | `PMNT_TRM` |  |
| `term_no` 🔑 | smallint | `TRM_NO` |  |
| `amount` | decimal(14,2) | `VPMT_AMT` | rounded to 2 decimals |
| `paid_date` | date | `PMNT_DATE` | parsed from `yyyy-MM-dd` |
| `amount_due` | decimal(14,2) | `PMNT_DUE` | rounded to 2 decimals |
| `status_code` | smallint | `VPSTATUS_CD` |  |
| `status` | string | `VPSTATUS_DES` |  |
| `vendor_account` | string | `VEN_ACC` |  |
| `bank_account_last4` | string | `ACC_NO` | 🔒 masked: last 4 digits |
| `wire_ref_last4` | string | `WRE_NO` | 🔒 masked: last 4 digits |

## visit

visit_ref alone is not unique (12,350 repeats across patients): key is visit_ref + patient_id.

| Column | Type | Source | Rule |
|---|---|---|---|
| `visit_ref` 🔑 | string | `REFR_NO` |  |
| `patient_id` 🔑 | string | `PAT_ID` |  |
| `medical_team_id` | string | `MEDT_ID` |  |
| `admission_at` | timestamp | `VIS_EN` | parsed from `yyyy-MM-dd HH:mm:ss` |
| `discharge_at` | timestamp | `VIS_EX` | parsed from `yyyy-MM-dd HH:mm:ss` |
| `status_code` | smallint | `VSTAT_CD` |  |
| `status` | string | `VSTAT_DES` |  |
| `visit_type_code` | smallint | `VTYPE_CD` |  |
| `visit_type` | string | `VTYPE_DES` |  |
| `room_id` | string | `ROM_ID` |  |
| `is_from_appointment` | derived | - | ``visit_ref` RLIKE '^[0-9]{7}$'` |
