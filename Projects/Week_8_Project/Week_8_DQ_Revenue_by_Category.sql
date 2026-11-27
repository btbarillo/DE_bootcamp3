SELECT
  p.category,
  sum(f.total_amount) as total_revenue,
FROM Week_8_brightcart.fact_sales f
JOIN Week_8_brightcart.dim_products p ON f.product_id = p.product_id
GROUP by p.category
ORDER by total_revenue DESC;  