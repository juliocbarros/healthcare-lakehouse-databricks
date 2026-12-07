-- One row per appointment: no-show, cancellation and conversion into a visit.
WITH visit_refs AS (SELECT DISTINCT visit_ref FROM {catalog}.silver.visit)
SELECT
    a.appointment_id,
    a.patient_id,
    a.doctor_staff_id,
    a.booked_by_staff_id,
    CAST(date_format(a.appointment_at, 'yyyyMMdd') AS INT)  AS appointment_date_key,
    a.appointment_at,
    a.status,
    a.appointment_type,
    a.status = 'Completed'                                  AS is_completed,
    a.status = 'No show'                                    AS is_no_show,
    a.status = 'Cancelled'                                  AS is_cancelled,
    a.status = 'In Future'                                  AS is_scheduled,
    a.appointment_at > TIMESTAMP '{cutoff_date} 23:59:59'   AS is_after_cutoff,
    vr.visit_ref IS NOT NULL                                AS converted_to_visit
FROM {catalog}.silver.appointment a
LEFT JOIN visit_refs vr ON vr.visit_ref = a.appointment_id
