CREATE OR REPLACE TABLE `berns_earthquake_db.ref_country_bounds` (
    country_name STRING,
    priority INT64,
    min_lat FLOAT64,
    max_lat FLOAT64,
    min_lon FLOAT64,
    max_lon FLOAT64
) AS
SELECT * FROM UNNEST([
    STRUCT('Philippines' AS country_name, 1 AS priority, 4.5 AS min_lat, 21.5 AS max_lat, 116.0 AS min_lon, 127.5 AS max_lon),
    STRUCT('Japan', 2, 24.0, 46.0, 122.0, 154.0),
    STRUCT('New Zealand', 3, -48.0, -28.0, 165.0, 180.0),
    STRUCT('New Zealand', 3, -48.0, -28.0, -180.0, -175.0),
    STRUCT('Indonesia', 4, -11.5, 6.5, 95.0, 141.5),
    STRUCT('United States', 5, 17.5, 72.0, -180.0, -66.0),
    STRUCT('United States', 5, 17.5, 72.0, 170.0, 180.0)
]);
