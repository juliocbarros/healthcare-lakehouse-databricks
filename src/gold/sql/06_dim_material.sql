-- One material dimension for medicines and equipment: supply and inventory SKUs point to either.
SELECT
    medicine_id            AS material_sku,
    'Medicine'             AS material_type,
    medicine_name          AS material_name,
    medicine_type          AS category,
    form,
    regulatory_status      AS status,
    storage_condition,
    shelf_life_months,
    unit_cost,
    units_per_case
FROM {catalog}.silver.medicine
UNION ALL
SELECT
    equipment_id           AS material_sku,
    'Equipment'            AS material_type,
    equipment_name         AS material_name,
    use_type               AS category,
    CAST(NULL AS STRING)   AS form,
    status,
    storage_location       AS storage_condition,
    CAST(NULL AS SMALLINT) AS shelf_life_months,
    CAST(NULL AS DECIMAL(10,2)) AS unit_cost,
    CAST(NULL AS SMALLINT) AS units_per_case
FROM {catalog}.silver.equipment
