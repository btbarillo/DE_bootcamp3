CREATE OR REPLACE TABLE `Week_8_brightcart.stg_orders` AS
SELECT 
    order_id,
    customer_id,
    CAST(order_date AS DATE) AS order_date,
    UPPER(status) AS status
FROM `Week_8_brightcart.raw_orders`;

CREATE OR REPLACE TABLE `Week_8_brightcart.stg_order_items` AS
SELECT 
    item_id,
    order_id,
    product_id,
    CAST(quantity AS INT64) AS quantity
FROM `Week_8_brightcart.raw_order_items`;