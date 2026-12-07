-- One row per bill (visit bills RG + medicine bills MD).
-- Revenue split: the insurer pays amount x coverage, the patient pays the rest in installments
-- (validated on the data: patient installments always add up to amount x (1 - coverage)).
-- Pending review and write-off bills have no split yet / will not be collected.
WITH bills AS (
    SELECT visit_ref, patient_id, bill_type_code, 'Visit' AS bill_category, billed_at, amount, status
    FROM {catalog}.silver.bill
    UNION ALL
    SELECT visit_ref, patient_id, bill_type_code, 'Medicine' AS bill_category, billed_at, amount, status
    FROM {catalog}.silver.medicine_bill
),
pay AS (
    SELECT
        bill_ref, patient_id, bill_type_code,
        max(installment_count) AS installments,
        sum(CASE WHEN status = 'Completed' AND paid_at <= TIMESTAMP '{cutoff_date} 23:59:59' THEN amount ELSE 0 END)
            AS patient_paid_amount,
        sum(CASE WHEN status = 'Pending' AND paid_at <= TIMESTAMP '{cutoff_date} 23:59:59' THEN amount ELSE 0 END)
            AS patient_overdue_amount,
        sum(CASE WHEN paid_at > TIMESTAMP '{cutoff_date} 23:59:59' THEN amount ELSE 0 END)
            AS patient_scheduled_amount,
        max(CASE WHEN status = 'Completed' THEN paid_at END) AS last_payment_at
    FROM {catalog}.silver.payment
    GROUP BY bill_ref, patient_id, bill_type_code
),
policy AS (
    SELECT * FROM (
        SELECT
            b.visit_ref, b.patient_id, b.bill_type_code,
            i.policy_number, i.insurer_name, i.insurance_type,
            count(*) OVER (PARTITION BY b.visit_ref, b.patient_id, b.bill_type_code) AS policies_in_force,
            row_number() OVER (PARTITION BY b.visit_ref, b.patient_id, b.bill_type_code
                               ORDER BY i.policy_start_date DESC, i.policy_number DESC) AS rn
        FROM bills b
        JOIN {catalog}.silver.insurance_policy i
          ON i.patient_id = b.patient_id
         AND to_date(b.billed_at) BETWEEN i.policy_start_date AND i.policy_end_date
    ) WHERE rn = 1
),
split AS (
    SELECT
        b.*,
        CASE b.status
            WHEN 'Insurance Covered 100%' THEN 1.00
            WHEN 'Insurance Covered 80%'  THEN 0.80
            WHEN 'Insurance Covered 50%'  THEN 0.50
            WHEN 'Insurance Denied'       THEN 0.00
        END AS insurance_coverage_rate
    FROM bills b
),
amounts AS (
    SELECT
        s.*,
        CAST(s.amount * s.insurance_coverage_rate AS DECIMAL(14,2))                 AS insurance_amount,
        CAST(s.amount - s.amount * s.insurance_coverage_rate AS DECIMAL(14,2))      AS patient_responsibility_amount
    FROM split s
)
SELECT
    concat_ws('|', a.bill_type_code, a.visit_ref, a.patient_id)  AS bill_key,
    concat_ws('|', a.visit_ref, a.patient_id)                     AS visit_key,
    a.visit_ref,
    a.patient_id,
    a.bill_category,
    a.bill_type_code,
    CAST(date_format(a.billed_at, 'yyyyMMdd') AS INT)             AS bill_date_key,
    a.billed_at,
    a.billed_at > TIMESTAMP '{cutoff_date} 23:59:59'              AS is_after_cutoff,
    a.status                                                      AS coverage_status,
    CASE
        WHEN a.status LIKE 'Insurance Covered%' THEN 'Covered'
        WHEN a.status = 'Insurance Denied'      THEN 'Denied'
        WHEN a.status = 'Pending Insurance Review' THEN 'Pending Review'
        ELSE 'Write-Off'
    END                                                           AS coverage_category,
    a.insurance_coverage_rate,
    a.amount                                                      AS billed_amount,
    a.insurance_amount,
    a.patient_responsibility_amount,
    CASE WHEN a.status = 'Write-Off' THEN a.amount ELSE CAST(0 AS DECIMAL(12,2)) END AS write_off_amount,
    coalesce(p.installments, 0)                                   AS installments,
    coalesce(p.patient_paid_amount, 0)                            AS patient_paid_amount,
    coalesce(p.patient_overdue_amount, 0)                         AS patient_overdue_amount,
    coalesce(p.patient_scheduled_amount, 0)                       AS patient_scheduled_amount,
    -- installments are rounded to cents: differences below 5 cents are treated as settled
    CASE WHEN abs(a.patient_responsibility_amount - coalesce(p.patient_paid_amount, 0)) < 0.05 THEN CAST(0 AS DECIMAL(14,2))
         ELSE a.patient_responsibility_amount - coalesce(p.patient_paid_amount, 0)
    END                                                           AS patient_outstanding_amount,
    p.last_payment_at,
    datediff(to_date(p.last_payment_at), to_date(a.billed_at))    AS days_to_last_payment,
    CASE
        WHEN a.billed_at > TIMESTAMP '{cutoff_date} 23:59:59' THEN 'Not yet due'
        WHEN a.patient_responsibility_amount IS NULL THEN 'No patient share'
        WHEN a.patient_responsibility_amount - coalesce(p.patient_paid_amount, 0) < 0.05 THEN 'Settled'
        WHEN datediff(DATE '{cutoff_date}', to_date(a.billed_at)) <= 30 THEN '0-30'
        WHEN datediff(DATE '{cutoff_date}', to_date(a.billed_at)) <= 60 THEN '31-60'
        WHEN datediff(DATE '{cutoff_date}', to_date(a.billed_at)) <= 90 THEN '61-90'
        ELSE '90+'
    END                                                           AS patient_aging_bucket,
    pol.policy_number                                             AS primary_policy_number,
    pol.insurer_name,
    pol.insurance_type,
    coalesce(pol.policies_in_force, 0)                            AS policies_in_force
FROM amounts a
LEFT JOIN pay p
  ON p.bill_ref = a.visit_ref AND p.patient_id = a.patient_id AND p.bill_type_code = a.bill_type_code
LEFT JOIN policy pol
  ON pol.visit_ref = a.visit_ref AND pol.patient_id = a.patient_id AND pol.bill_type_code = a.bill_type_code
