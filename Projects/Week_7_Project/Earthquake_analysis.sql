WITH deduped_earthquakes AS (
    SELECT
        id,
        place,
        SAFE_CAST(magnitude AS FLOAT64) AS magnitude,
        event_time,
        ROW_NUMBER() OVER (
            PARTITION BY id
            ORDER BY event_time DESC
        ) AS rn
    FROM `berns_earthquake_db.table_earthquakes`
    WHERE id IS NOT NULL
),
deduped_countries AS (
    SELECT DISTINCT
        country_name,
        region,
        emergency_contact_email,
        SAFE_CAST(risk_threshold_mag AS FLOAT64) AS risk_threshold_mag
    FROM `berns_earthquake_db.table_users_countries`
    WHERE country_name IS NOT NULL
)
SELECT
    e.id AS earthquake_id,
    e.place,
    e.magnitude,
    e.event_time,
    c.country_name,
    c.region,
    c.risk_threshold_mag,
    c.emergency_contact_email,
    CASE
        WHEN c.risk_threshold_mag IS NOT NULL AND e.magnitude >= c.risk_threshold_mag THEN 'CRITICAL ALERT'
        ELSE 'MONITOR'
    END AS alert_status
FROM deduped_earthquakes e
LEFT JOIN deduped_countries c
    ON REGEXP_CONTAINS(LOWER(e.place), CONCAT(r'\b', LOWER(c.country_name), r'\b'))
WHERE e.rn = 1
    AND e.magnitude >= 4.0
    AND DATE(e.event_time, "Asia/Manila") = DATE('2026-12-01')
ORDER BY e.magnitude DESC;