-- Calendar dimension covering every date found in the data (2022-2028).
SELECT
    CAST(date_format(d, 'yyyyMMdd') AS INT) AS date_key,
    d                                       AS date,
    year(d)                                 AS year,
    quarter(d)                              AS quarter,
    month(d)                                AS month,
    date_format(d, 'MMMM')                  AS month_name,
    date_format(d, 'yyyy-MM')               AS year_month,
    weekofyear(d)                           AS week_of_year,
    dayofweek(d)                            AS day_of_week,
    date_format(d, 'EEEE')                  AS day_name,
    dayofweek(d) IN (1, 7)                  AS is_weekend,
    d > DATE '{cutoff_date}'                AS is_after_cutoff
FROM (SELECT explode(sequence(DATE '2022-01-01', DATE '2028-12-31', INTERVAL 1 DAY)) AS d)
