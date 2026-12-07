-- Daily stock per material, with stock-out flags and days of cover from the 30-day average consumption.
WITH inv AS (
    SELECT
        *,
        avg(issued_qty) OVER (PARTITION BY material_sku ORDER BY inventory_date
                              ROWS BETWEEN 29 PRECEDING AND CURRENT ROW) AS avg_daily_issued_30d
    FROM {catalog}.silver.inventory_daily
)
SELECT
    concat_ws('|', material_sku, CAST(inventory_date AS STRING))  AS inventory_key,
    material_sku,
    CAST(date_format(inventory_date, 'yyyyMMdd') AS INT)          AS inventory_date_key,
    inventory_date,
    opening_qty,
    received_qty,
    issued_qty,
    closing_qty,
    closing_qty <= 0                                              AS is_stockout,
    is_negative_stock,
    CAST(avg_daily_issued_30d AS DECIMAL(12,2))                   AS avg_daily_issued_30d,
    CASE WHEN closing_qty > 0 THEN CAST(try_divide(closing_qty, avg_daily_issued_30d) AS DECIMAL(12,1)) END
                                                                  AS days_of_cover
FROM inv
