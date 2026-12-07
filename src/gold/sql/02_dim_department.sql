-- Departments with their physical capacity and headcount.
WITH rooms AS (
    SELECT
        department_id,
        count(*)                                                        AS rooms,
        sum(CASE WHEN purpose IN ({patient_room_purposes}) THEN 1 ELSE 0 END)        AS patient_rooms,
        sum(CASE WHEN purpose IN ({patient_room_purposes}) THEN capacity ELSE 0 END) AS patient_capacity
    FROM {catalog}.silver.room
    GROUP BY department_id
),
staff AS (
    SELECT department_id, count(*) AS headcount
    FROM {catalog}.silver.staff
    GROUP BY department_id
)
SELECT
    d.department_id,
    d.department_name,
    d.description,
    d.location,
    coalesce(r.rooms, 0)            AS rooms,
    coalesce(r.patient_rooms, 0)    AS patient_rooms,
    coalesce(r.patient_capacity, 0) AS patient_capacity,
    coalesce(s.headcount, 0)        AS headcount
FROM {catalog}.silver.department d
LEFT JOIN rooms r USING (department_id)
LEFT JOIN staff s USING (department_id)
