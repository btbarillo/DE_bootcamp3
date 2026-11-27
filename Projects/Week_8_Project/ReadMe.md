# BrightCart Sales Cloud Data Warehouse & Analytics Dashboard
-----------------------------------------------------------------------------------
## Goal
- Build a GCP-based Cloud Data Warehouse for BrightCart's sales data using Google Cloud Storage (GCS) and Google BigQuery (`Week_8_brightcart`).
- Implement a medallion data warehouse architecture across Bronze (raw), Silver (staging, dimension, fact), and Gold (mart) layers.
- Apply partitioning, clustering, and Parquet exports to improve analytical query performance.
- Build a dashboard-ready data mart (`mart_daily_sales`) and SQL queries to support daily sales and Average Order Value (AOV) analysis.
-----------------------------------------------------------------------------------
## Deployment Steps
**Step 1:** Load Source Data into BigQuery and GCS

Raw datasets (`raw_customers`, `raw_orders`, `raw_order_items`, `raw_products`) are loaded from CSV into the `Week_8_brightcart` dataset in BigQuery, and can also be exported to GCS in Parquet format.

**Step 2:** Build the Data Warehouse Layers in BigQuery
Organize and transform the datasets into a medallion and star schema structure inside `Week_8_brightcart`:
1. Bronze – Raw Tables:
    - raw_customers
    - raw_orders
    - raw_order_items
    - raw_products
2. Silver – Staging Tables:
    - stg_orders
    - stg_order_items
3. Silver – Dimension Tables:
    - dim_customer
    - dim_products
4. Silver – Fact Table:
    - fact_sales: Partitioned by `order_date` and clustered by `product_id`
5. Gold – Mart Table:
    - mart_daily_sales: Partitioned by `order_date` with `total_sales`, `order_count`, and `average_order_value`

**Note:** Staging, dimension, fact, and mart tables are created as physical tables in BigQuery using CTAS (`CREATE TABLE ... AS SELECT` / `CREATE OR REPLACE TABLE ... AS SELECT`).

**Step 3:** Optimize Data Warehouse Performance
- Use BigQuery optimization features for faster analytical queries:
    - Partition `fact_sales` and `mart_daily_sales` by `order_date`.
    - Cluster `fact_sales` by `product_id`.
    - Export data to GCS in Parquet format when file-based storage or sharing is needed.

**Step 4:** Prepare Dashboard-Ready SQL Queries
- SQL queries can be found [here](https://github.com/btbarillo/DE_bootcamp3/tree/master/Projects/Week_8_Project/SQL%20Queries)

-----------------------------------------------------------------------------------

## Data Warehouse ERD

Below is the Entity-Relationship Diagram (ERD) showing how the Bronze, Silver, and Gold tables in `Week_8_brightcart` connect across the pipeline.

<img width="1171" height="796" alt="Week_8_ERD" src="https://github.com/user-attachments/assets/4661ada2-1df7-4629-9668-462a38a54556" />


-----------------------------------------------------------------------------------

## Partitioning & Clustering

In BigQuery, I applied both **Partitioning** and **Clustering** on the `fact_sales` table to optimize query performance.

<img width="782" height="487" alt="image" src="https://github.com/user-attachments/assets/ea5aac63-ffcf-4bcd-99fc-6ce3c9834354" />

### 1. Partitioning: `order_date`
* **Column:** `order_date` (Daily Partitioning)
* **Why:** 
  - Most analytical queries and business reports filter sales data by date ranges (e.g., daily, monthly, or quarterly revenue).
  - By partitioning on `order_date`, BigQuery cuts back unnecessary partitions and scans only the specific dates required by the query, significantly lowering memory consumption and query cost.

### 2. Clustering: `product_id`
* **Column:** `product_id`
* **Why:** 
  - `product_id` is a high-cardinality (meaning it has a large number of distinct values) column frequently used in `WHERE` filtering conditions and `JOIN` operations (connecting `fact_sales` with `dim_products`).
  - Clustering organizes data within each date partition based on `product_id`, allowing BigQuery to quickly locate relevant blocks when running product-level analyses (e.g., Top Selling Products, Category Performance).

---
**Summary:** Combining daily partitioning on `order_date` with clustering on `product_id` ensures maximum query speed, optimal data organization, and cost efficiency for our analytical queries.

**Note:** The physical tables arranged according to the Medallion Architecture (Bronze, Silver, and Gold) can be found [here](https://github.com/btbarillo/DE_bootcamp3/tree/master/Projects/Week_8_Project/Physical%20Tables)
