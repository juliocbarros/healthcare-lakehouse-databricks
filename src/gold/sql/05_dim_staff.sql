-- Staff (PII minimized) with department, tenure, clinical flag and availability.
SELECT
    s.staff_id,
    s.first_name_initial,
    s.last_name_initial,
    s.gender,
    s.department_id,
    d.department_name,
    s.role,
    s.role IN ('Doctor', 'Registered Nurse', 'Nurse Practitioner', 'Pharmacist', 'Therapist', 'Technician')
                                                              AS is_clinical,
    s.status,
    s.status IN ('Active', 'On Call', 'Remote', 'Training')  AS is_available,
    s.status IN ('Terminated', 'Black Listed')               AS is_separated,
    s.hire_date,
    s.role_start_date,
    floor(months_between(DATE '{cutoff_date}', s.hire_date) / 12)       AS tenure_years,
    floor(months_between(DATE '{cutoff_date}', s.role_start_date) / 12) AS years_in_role,
    s.annual_salary,
    s.monthly_salary
FROM {catalog}.silver.staff s
LEFT JOIN {catalog}.silver.department d USING (department_id)
