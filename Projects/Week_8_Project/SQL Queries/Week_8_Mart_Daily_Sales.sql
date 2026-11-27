CREATE OR REPLACE TABLE Week_8_brightcart.mart_daily_sales
PARTITION BY order_date AS
SELECT
  order_date,
  COUNT(DISTINCT order_id) AS order_count,
  SUM(total_amount) AS total_sales,
  ROUND(SAFE_DIVIDE(SUM(total_amount), COUNT(DISTINCT order_id)), 2) AS average_order_value
FROM Week_8_brightcart.fact_sales
GROUP BY order_date;
