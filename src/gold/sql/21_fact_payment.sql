-- One row per patient installment, with payment lag and overdue / scheduled flags.
WITH bills AS (
    SELECT visit_ref, patient_id, bill_type_code, billed_at FROM {catalog}.silver.bill
    UNION ALL
    SELECT visit_ref, patient_id, bill_type_code, billed_at FROM {catalog}.silver.medicine_bill
)
SELECT
    concat_ws('|', p.bill_type_code, p.bill_ref, p.patient_id, CAST(p.installment_no AS STRING)) AS payment_key,
    concat_ws('|', p.bill_type_code, p.bill_ref, p.patient_id)    AS bill_key,
    p.patient_id,
    p.installment_no,
    p.installment_count,
    CAST(date_format(p.paid_at, 'yyyyMMdd') AS INT)               AS payment_date_key,
    p.paid_at,
    p.amount,
    p.payment_method,
    p.status,
    p.status = 'Pending' AND p.paid_at <= TIMESTAMP '{cutoff_date} 23:59:59' AS is_overdue,
    p.paid_at > TIMESTAMP '{cutoff_date} 23:59:59'                AS is_scheduled,
    datediff(to_date(p.paid_at), to_date(b.billed_at))            AS days_after_bill
FROM {catalog}.silver.payment p
LEFT JOIN bills b
  ON b.visit_ref = p.bill_ref AND b.patient_id = p.patient_id AND b.bill_type_code = p.bill_type_code
