-- Daily inpatient census per department (patients in a patient room on each day) vs capacity.
-- Computed with admission/discharge events and a running sum instead of exploding every stay day.
WITH stays AS (
    SELECT r.department_id, to_date(v.admission_at) AS in_date, to_date(v.discharge_at) AS out_date
    FROM {catalog}.silver.visit v
    JOIN {catalog}.silver.room r ON r.room_id = v.room_id
    WHERE r.purpose IN ({patient_room_purposes})
),
events AS (
    SELECT department_id, in_date AS d, 1 AS admissions, 0 AS discharges FROM stays
    UNION ALL
    SELECT department_id, out_date AS d, 0 AS admissions, 1 AS discharges FROM stays
),
daily AS (
    SELECT department_id, d, sum(admissions) AS admissions, sum(discharges) AS discharges
    FROM events
    GROUP BY department_id, d
),
spine AS (
    SELECT dp.department_id, dt.d
    FROM {catalog}.silver.department dp
    CROSS JOIN (SELECT explode(sequence(DATE '{census_start_date}', DATE '{cutoff_date}', INTERVAL 1 DAY)) AS d) dt
),
history AS (
    -- stays that started before the census window are counted in the opening balance
    SELECT department_id, count(*) AS opening_inpatients
    FROM stays
    WHERE in_date < DATE '{census_start_date}' AND out_date >= DATE '{census_start_date}'
    GROUP BY department_id
),
running AS (
    SELECT
        s.department_id,
        s.d,
        coalesce(dl.admissions, 0) AS admissions,
        coalesce(dl.discharges, 0) AS discharges,
        coalesce(h.opening_inpatients, 0)
          + sum(coalesce(dl.admissions, 0)) OVER w
          - sum(coalesce(dl.discharges, 0)) OVER w
          + coalesce(dl.discharges, 0)       AS inpatients   -- patients discharged on day d still occupied the room that day
    FROM spine s
    LEFT JOIN daily dl ON dl.department_id = s.department_id AND dl.d = s.d
    LEFT JOIN history h ON h.department_id = s.department_id
    WINDOW w AS (PARTITION BY s.department_id ORDER BY s.d ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW)
)
SELECT
    concat_ws('|', r.department_id, CAST(r.d AS STRING))          AS census_key,
    r.department_id,
    CAST(date_format(r.d, 'yyyyMMdd') AS INT)                     AS census_date_key,
    r.d                                                           AS census_date,
    r.admissions,
    r.discharges,
    r.inpatients,
    dep.patient_capacity,
    CAST(try_divide(r.inpatients, dep.patient_capacity) AS DECIMAL(8,4)) AS occupancy_rate
FROM running r
JOIN (
    SELECT department_id, sum(capacity) AS patient_capacity
    FROM {catalog}.silver.room
    WHERE purpose IN ({patient_room_purposes})
    GROUP BY department_id
) dep ON dep.department_id = r.department_id
