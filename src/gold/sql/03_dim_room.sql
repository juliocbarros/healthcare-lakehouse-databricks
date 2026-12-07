-- Rooms; patient rooms are the ones used for visits (care, procedures, imaging...).
SELECT
    r.room_id,
    r.department_id,
    d.department_name,
    r.purpose,
    r.room_size,
    r.capacity,
    r.purpose IN ({patient_room_purposes}) AS is_patient_room
FROM {catalog}.silver.room r
LEFT JOIN {catalog}.silver.department d USING (department_id)
