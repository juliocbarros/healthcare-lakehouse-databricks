-- One row per visit (visit_ref + patient_id), with length of stay, readmission and clinical activity counts.
-- visit_ref repeats across patients in 12k cases: those visits are kept but flagged, and their
-- diagnosis / treatment / medication counts are left NULL because they cannot be attributed.
WITH v AS (
    SELECT *, count(*) OVER (PARTITION BY visit_ref) AS ref_rows
    FROM {catalog}.silver.visit
),
seq AS (
    SELECT
        visit_ref,
        patient_id,
        lag(discharge_at) OVER (PARTITION BY patient_id ORDER BY admission_at, visit_ref) AS previous_discharge_at
    FROM {catalog}.silver.visit
),
dx AS (
    SELECT visit_ref, count(*) AS diagnoses, sum(CASE WHEN status = 'Confirmed' THEN 1 ELSE 0 END) AS confirmed_diagnoses
    FROM {catalog}.silver.diagnosis
    GROUP BY visit_ref
),
tx AS (
    SELECT
        visit_ref,
        count(*) AS treatments,
        sum(CASE WHEN status IN ({unsuccessful_treatment_statuses}) THEN 1 ELSE 0 END) AS unsuccessful_treatments
    FROM {catalog}.silver.treatment
    GROUP BY visit_ref
),
rx AS (
    SELECT visit_ref, count(*) AS medications
    FROM {catalog}.silver.treatment_medication
    GROUP BY visit_ref
)
SELECT
    concat_ws('|', v.visit_ref, v.patient_id)                         AS visit_key,
    v.visit_ref,
    v.patient_id,
    v.medical_team_id,
    v.room_id,
    r.department_id,
    CAST(date_format(v.admission_at, 'yyyyMMdd') AS INT)              AS admission_date_key,
    CAST(date_format(v.discharge_at, 'yyyyMMdd') AS INT)              AS discharge_date_key,
    v.admission_at,
    v.discharge_at,
    v.status,
    v.visit_type,
    v.is_from_appointment,
    v.room_id IS NOT NULL                                             AS is_inpatient,
    v.status = 'Need Follow-Up'                                       AS needs_follow_up,
    v.ref_rows > 1                                                    AS is_ambiguous_ref,
    v.discharge_at <= TIMESTAMP '{cutoff_date} 23:59:59'              AS is_discharged_by_cutoff,
    CASE WHEN v.discharge_at <= TIMESTAMP '{cutoff_date} 23:59:59'
         THEN CAST(round((unix_timestamp(v.discharge_at) - unix_timestamp(v.admission_at)) / 86400.0, 2) AS DECIMAL(8,2))
    END                                                               AS length_of_stay_days,
    datediff(least(to_date(v.discharge_at), DATE '{cutoff_date}'), to_date(v.admission_at))
                                                                      AS days_in_hospital_to_cutoff,
    datediff(to_date(v.admission_at), to_date(s.previous_discharge_at)) AS days_since_previous_discharge,
    coalesce(datediff(to_date(v.admission_at), to_date(s.previous_discharge_at)) BETWEEN 0 AND 30, FALSE)
                                                                      AS is_readmission_30d,
    CASE WHEN v.ref_rows = 1 THEN coalesce(dx.diagnoses, 0) END              AS diagnoses,
    CASE WHEN v.ref_rows = 1 THEN coalesce(dx.confirmed_diagnoses, 0) END    AS confirmed_diagnoses,
    CASE WHEN v.ref_rows = 1 THEN coalesce(tx.treatments, 0) END             AS treatments,
    CASE WHEN v.ref_rows = 1 THEN coalesce(tx.unsuccessful_treatments, 0) END AS unsuccessful_treatments,
    CASE WHEN v.ref_rows = 1 THEN coalesce(rx.medications, 0) END            AS medications
FROM v
JOIN seq s ON s.visit_ref = v.visit_ref AND s.patient_id = v.patient_id
LEFT JOIN {catalog}.silver.room r ON r.room_id = v.room_id
LEFT JOIN dx ON dx.visit_ref = v.visit_ref
LEFT JOIN tx ON tx.visit_ref = v.visit_ref
LEFT JOIN rx ON rx.visit_ref = v.visit_ref
