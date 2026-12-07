-- Patients (PII already minimized in Silver) enriched with age band, allergy risk and visit history.
WITH allergies AS (
    SELECT
        patient_id,
        count(*)                                                               AS allergy_count,
        max(CASE WHEN severity IN ('Severe', 'Anaphylaxis') THEN 1 ELSE 0 END) AS severe_flag
    FROM {catalog}.silver.patient_allergy
    GROUP BY patient_id
),
visits AS (
    SELECT patient_id, count(*) AS lifetime_visits, min(admission_at) AS first_visit_at, max(admission_at) AS last_visit_at
    FROM {catalog}.silver.visit
    GROUP BY patient_id
),
base AS (
    SELECT *, year(DATE '{cutoff_date}') - birth_year AS age_at_cutoff
    FROM {catalog}.silver.patient
)
SELECT
    p.patient_id,
    p.first_name_initial,
    p.last_name_initial,
    p.gender,
    p.birth_year,
    p.age_at_cutoff,
    CASE
        WHEN p.age_at_cutoff < 18 THEN '0-17'
        WHEN p.age_at_cutoff < 35 THEN '18-34'
        WHEN p.age_at_cutoff < 50 THEN '35-49'
        WHEN p.age_at_cutoff < 65 THEN '50-64'
        ELSE '65+'
    END                                        AS age_band,
    p.blood_type,
    p.marital_status,
    p.national_id_state                        AS state,
    coalesce(a.allergy_count, 0)               AS allergy_count,
    coalesce(a.severe_flag, 0) = 1             AS has_severe_allergy,
    coalesce(v.lifetime_visits, 0)             AS lifetime_visits,
    v.first_visit_at,
    v.last_visit_at
FROM base p
LEFT JOIN allergies a USING (patient_id)
LEFT JOIN visits v USING (patient_id)
