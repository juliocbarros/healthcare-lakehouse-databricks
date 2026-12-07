-- One row per diagnosis. patient_id is resolved through the visit, and left NULL for ambiguous visit refs.
WITH refs AS (
    SELECT visit_ref, min(patient_id) AS patient_id, count(*) AS ref_rows
    FROM {catalog}.silver.visit
    GROUP BY visit_ref
)
SELECT
    concat_ws('|', d.visit_ref, CAST(d.diagnosis_seq AS STRING))   AS diagnosis_key,
    d.visit_ref,
    CASE WHEN refs.ref_rows = 1 THEN refs.patient_id END           AS patient_id,
    refs.ref_rows > 1                                              AS is_ambiguous_ref,
    d.diagnosis_seq,
    CAST(date_format(d.diagnosed_at, 'yyyyMMdd') AS INT)           AS diagnosis_date_key,
    d.diagnosed_at,
    d.diagnosis_code,
    d.diagnosis,
    d.status,
    d.recommended_treatment_type,
    d.room_id,
    r.department_id,
    d.status = 'Confirmed'                                         AS is_confirmed,
    d.status = 'Ruled Out'                                         AS is_ruled_out
FROM {catalog}.silver.diagnosis d
LEFT JOIN refs ON refs.visit_ref = d.visit_ref
LEFT JOIN {catalog}.silver.room r ON r.room_id = d.room_id
