CREATE OR REPLACE TABLE Week_8_brightcart.dim_customer AS
SELECT 
    customer_id, 
    customer_name, 
    email 
FROM Week_8_brightcart.raw_customers;

DROP TABLE IF EXISTS Week_8_brightcart.fact_sales;

CREATE OR REPLACE TABLE Week_8_brightcart.dim_products AS
SELECT 
    product_id, 
    product_name,
    category, 
    price 
FROM Week_8_brightcart.raw_products;


CREATE OR REPLACE TABLE Week_8_brightcart.fact_sales
PARTITION BY order_date
CLUSTER BY product_id AS
SELECT
    i.item_id,
    o.order_id,
    o.customer_id,
    i.product_id,
    o.order_date,
    i.quantity,
    p.price,
    (i.quantity * p.price) AS total_amount
FROM Week_8_brightcart.stg_orders o
JOIN Week_8_brightcart.stg_order_items i ON o.order_id = i.order_id
JOIN Week_8_brightcart.dim_products p ON i.product_id = p.product_id
WHERE o.status = "COMPLETED";
