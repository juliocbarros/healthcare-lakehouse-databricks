-- One row per supply delivery, with spend, fill rate, vendor compliance and medicine expiry at the cutoff date.
-- Spend = received quantity x unit (case) cost: matches the supply cost the vendor is paid for in 100% of rows.
SELECT
    s.supply_id,
    s.material_sku,
    m.material_type,
    s.vendor_account,
    v.status                                                      AS vendor_status,
    v.status IN ({restricted_vendor_statuses})                    AS is_restricted_vendor,
    CAST(date_format(s.received_date, 'yyyyMMdd') AS INT)         AS received_date_key,
    s.received_date,
    s.manufactured_date,
    s.verified_date,
    datediff(s.verified_date, s.received_date)                    AS verification_lag_days,
    s.supplied_qty,
    s.received_qty,
    s.unit_cost,
    s.supplied_qty - s.received_qty                               AS short_delivered_qty,
    CAST(try_divide(s.received_qty, s.supplied_qty) AS DECIMAL(6,4)) AS fill_rate,
    CAST(s.received_qty * s.unit_cost AS DECIMAL(16,2))           AS total_cost,
    s.warehouse_location,
    CASE WHEN m.material_type = 'Medicine' THEN add_months(s.manufactured_date, m.shelf_life_months) END AS expiry_date,
    CASE WHEN m.material_type = 'Medicine'
         THEN datediff(add_months(s.manufactured_date, m.shelf_life_months), DATE '{cutoff_date}') END
                                                                  AS days_to_expiry_at_cutoff,
    CASE
        WHEN m.material_type <> 'Medicine' THEN 'Not applicable'
        WHEN add_months(s.manufactured_date, m.shelf_life_months) < DATE '{cutoff_date}' THEN 'Expired'
        WHEN datediff(add_months(s.manufactured_date, m.shelf_life_months), DATE '{cutoff_date}') <= 90 THEN 'Expiring <= 90 days'
        ELSE 'OK'
    END                                                           AS expiry_status
FROM {catalog}.silver.supply s
LEFT JOIN (
    SELECT medicine_id AS material_sku, 'Medicine' AS material_type, shelf_life_months FROM {catalog}.silver.medicine
    UNION ALL
    SELECT equipment_id, 'Equipment', CAST(NULL AS SMALLINT) FROM {catalog}.silver.equipment
) m ON m.material_sku = s.material_sku
LEFT JOIN {catalog}.silver.vendor v ON v.vendor_account = s.vendor_account
