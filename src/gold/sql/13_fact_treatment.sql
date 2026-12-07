-- One row per treatment, with outcome flags.
WITH refs AS (
    SELECT visit_ref, min(patient_id) AS patient_id, count(*) AS ref_rows
    FROM {catalog}.silver.visit
    GROUP BY visit_ref
)
SELECT
    concat_ws('|', t.visit_ref, CAST(t.treatment_seq AS STRING))   AS treatment_key,
    t.visit_ref,
    CASE WHEN refs.ref_rows = 1 THEN refs.patient_id END           AS patient_id,
    refs.ref_rows > 1                                              AS is_ambiguous_ref,
    t.treatment_seq,
    CAST(date_format(t.treated_at, 'yyyyMMdd') AS INT)             AS treatment_date_key,
    t.treated_at,
    t.treatment_type,
    t.treatment,
    t.status,
    t.status = 'Completed'                                         AS is_completed,
    t.status IN ({unsuccessful_treatment_statuses})                AS is_unsuccessful
FROM {catalog}.silver.treatment t
LEFT JOIN refs ON refs.visit_ref = t.visit_ref
