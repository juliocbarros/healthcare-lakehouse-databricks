-- Insurance policies with payer category and status at the cutoff date.
SELECT
    policy_number,
    patient_id,
    insurer_name,
    insurance_type,
    CASE
        WHEN insurance_type IN ('Medicare', 'Medicaid', 'Childrens Health Program') THEN 'Government'
        ELSE 'Commercial'
    END                                                                   AS payer_category,
    policy_start_date,
    policy_end_date,
    status,
    DATE '{cutoff_date}' BETWEEN policy_start_date AND policy_end_date    AS is_in_force_at_cutoff
FROM {catalog}.silver.insurance_policy
