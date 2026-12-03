WITH deduped_earthquakes AS (
    SELECT
        id,
        place,
        SAFE_CAST(magnitude AS FLOAT64) AS magnitude,
        SAFE_CAST(longitude AS FLOAT64) AS longitude,
        SAFE_CAST(latitude AS FLOAT64) AS latitude,
        event_time,
        ROW_NUMBER() OVER (
            PARTITION BY id
            ORDER BY event_time DESC
        ) AS rn
    FROM `berns_earthquake_db.table_earthquakes`
    WHERE id IS NOT NULL
      AND longitude IS NOT NULL
      AND latitude IS NOT NULL
),
coord_matched AS (
    SELECT
        e.id AS earthquake_id,
        e.place,
        e.magnitude,
        e.longitude,
        e.latitude,
        e.event_time,
        b.country_name AS detected_country,
        ROW_NUMBER() OVER (
            PARTITION BY e.id
            ORDER BY b.priority ASC
        ) AS geo_rn
    FROM deduped_earthquakes e
    LEFT JOIN `berns_earthquake_db.ref_country_bounds` b
        ON e.latitude BETWEEN b.min_lat AND b.max_lat
       AND e.longitude BETWEEN b.min_lon AND b.max_lon
    WHERE e.rn = 1
      AND e.magnitude >= 4.0
      AND DATE(e.event_time, "Asia/Manila") = DATE('2026-12-01')
),
deduped_countries AS (
    SELECT
        country_name,
        region,
        emergency_contact_email,
        SAFE_CAST(risk_threshold_mag AS FLOAT64) AS risk_threshold_mag,
        ROW_NUMBER() OVER (
            PARTITION BY LOWER(TRIM(country_name))
            ORDER BY SAFE_CAST(risk_threshold_mag AS FLOAT64) ASC
        ) AS c_rn
    FROM `berns_earthquake_db.table_user_countries`
    WHERE country_name IS NOT NULL
)
SELECT
    m.earthquake_id,
    m.place,
    m.magnitude,
    m.event_time,
    COALESCE(c.country_name, m.detected_country) AS country_name,
    c.region,
    c.risk_threshold_mag,
    c.emergency_contact_email,
    CASE
        WHEN c.risk_threshold_mag IS NOT NULL AND m.magnitude >= c.risk_threshold_mag THEN 'CRITICAL ALERT'
        ELSE 'MONITOR'
    END AS alert_status
FROM coord_matched m
LEFT JOIN deduped_countries c
    ON c.c_rn = 1
   AND LOWER(TRIM(c.country_name)) = LOWER(TRIM(m.detected_country))
WHERE m.geo_rn = 1
ORDER BY m.magnitude DESC