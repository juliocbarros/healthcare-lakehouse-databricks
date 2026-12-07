-- One row per vendor payment term.
SELECT
    concat_ws('|', p.supply_id, CAST(p.term_no AS STRING))        AS vendor_payment_key,
    p.payment_ref,
    p.supply_id,
    p.vendor_account,
    v.status IN ({restricted_vendor_statuses})                    AS is_restricted_vendor,
    p.term_no,
    p.term_count,
    CAST(date_format(p.paid_date, 'yyyyMMdd') AS INT)             AS payment_date_key,
    p.paid_date,
    p.paid_date > DATE '{cutoff_date}'                            AS is_after_cutoff,
    p.supply_cost,
    p.amount,
    p.amount_due                                                  AS balance_after_payment,  -- source PMNT_DUE
    p.status,
    p.status = 'Incomplete'                                       AS is_incomplete
FROM {catalog}.silver.vendor_payment p
LEFT JOIN {catalog}.silver.vendor v ON v.vendor_account = p.vendor_account
