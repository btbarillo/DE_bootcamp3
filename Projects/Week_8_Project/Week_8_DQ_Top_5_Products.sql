SELECT
  p.product_name,
  sum(f.quantity) AS total_units_sold,
  sum(f.total_amount) AS total_revenue
FROM Week_8_brightcart.fact_sales f
JOIN Week_8_brightcart.dim_products p ON f.product_id = p.product_id
GROUP by p.product_name
ORDER by total_revenue DESC
LIMIT 5;  