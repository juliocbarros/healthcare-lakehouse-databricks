-- One row per medicine used in a treatment, with an estimated cost from the medicine unit cost.
WITH refs AS (
    SELECT visit_ref, min(patient_id) AS patient_id, count(*) AS ref_rows
    FROM {catalog}.silver.visit
    GROUP BY visit_ref
)
SELECT
    concat_ws('|', m.visit_ref, CAST(m.medication_seq AS STRING))  AS medication_usage_key,
    m.visit_ref,
    CASE WHEN refs.ref_rows = 1 THEN refs.patient_id END           AS patient_id,
    refs.ref_rows > 1                                              AS is_ambiguous_ref,
    m.medication_seq,
    m.medicine_id                                                  AS material_sku,
    m.quantity,
    m.dosage,
    m.frequency,
    m.route,
    CAST(m.quantity * md.unit_cost AS DECIMAL(14,2))               AS estimated_cost
FROM {catalog}.silver.treatment_medication m
LEFT JOIN refs ON refs.visit_ref = m.visit_ref
LEFT JOIN {catalog}.silver.medicine md ON md.medicine_id = m.medicine_id
