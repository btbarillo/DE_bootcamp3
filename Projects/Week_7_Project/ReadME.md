# Week 7 Project: Earthquake & User Countries ETL Pipeline using Google Cloud Platform

## Project Overview
To extract and process real-time earthquake data from the USGS API alongside user country risk profiles in order to identify high-risk seismic events and automatically trigger location-based alerts.


## Step-by-Step Implementation

### Step 1: Storage Setup (Google Cloud Storage)
- Set up a GCS Bucket (`gs://berns-earthquake-pipeline-gcp/`) with an organized folder structure for raw, processed, and script assets:
  - `/scripts/` – Stores the PySpark scripts (`job_earthquake_api.py` and `job_user_countries.py`)
  - `/raw/` – Landing storage for raw API ingestion data
  - `/processed/earthquakes/dt=YYYY-MM-DD/` – Output directory for processed earthquake CSV/Parquet files partitioned by date
  - `/processed/users/dt=YYYY-MM-DD/` – Output directory for the user/country reference dataset partitioned by date
  - `/reports/` – Storage for exported query results
<img width="1460" height="643" alt="image" src="https://github.com/user-attachments/assets/18b149b2-2ced-43f8-aa43-48ef1ad5de19" />



### Step 2: PySpark ETL Development (Dataproc Serverless)
**Step 2.1:** Generated two main PySpark batch scripts for data extraction and transformation:

- [job_earthquake_api.py](https://github.com/btbarillo/DE_bootcamp3/blob/master/Projects/Week_7_Project/job_earthquake_api.py) (Earthquake API Ingestion Job):
  - Connects to the USGS API to fetch earthquake data based on specified parameters (e.g., minmagnitude, starttime, endtime).
  - Converts and normalizes the GeoJSON/JSON response into a structured tabular format (e.g., id, place, magnitude, event_time, longitude, latitude).
  - Writes the transformed data back to GCS under `/processed/earthquakes/` using Hive-style partitioning (`dt=YYYY-MM-DD`).

- [job_user_countries.py](https://github.com/btbarillo/DE_bootcamp3/blob/master/Projects/Week_7_Project/job_user_countries.py) (User/Country Reference Job):
  - Processes the user countries and threshold profiles data.
  - Writes the clean data to GCS under `/processed/users/`.

**Step 2.2:** Set up the batches for both scripts on `Managed Apache Spark`and used **PySpark** as the batch type

<img width="1087" height="684" alt="image" src="https://github.com/user-attachments/assets/b2c3000c-b1d5-4c1c-82d8-09a474501b00" />

<img width="1392" height="309" alt="image" src="https://github.com/user-attachments/assets/21dd58f3-6c90-43f4-9f05-e84fe34edd78" />

### Step 3: Workflow Orchestration (Google Cloud Workflows)
Used Google Cloud Workflows to orchestrate our PySpark jobs on Google Cloud Dataproc Serverless. Here's the [workflow.yaml](https://github.com/btbarillo/DE_bootcamp3/blob/master/Projects/Week_7_Project/workflow.yaml)

### 1. Serverless Orchestration (`main workflow`)
* **Purpose:** Automatically triggers and controls the execution of PySpark batch jobs.
* **Key Feature:** Runs entirely serverless—no virtual machines or clusters need to be constantly managed or paid for when idle.

### 2. Sequential Job Execution
To ensure data dependency and integrity, the pipeline runs in a strict sequential order:
1. **`earthquake_job`:** Triggers `job_earthquake_api.py` to fetch, process, and save USGS earthquake data to Google Cloud Storage (GCS).
2. **`user_countries_job`:** Runs `job_user_countries.py` **only after** the earthquake job successfully completes.

### 3. Automatic Job Monitoring (*Polling*)
* **Status Checking:** The workflow automatically tracks the state of each Dataproc batch job.
* **Completion Handling:** It continuously monitors execution until the job returns a status of `SUCCEEDED` or `FAILED`.
* **Error Prevention:** If the first job fails, the pipeline automatically stops to prevent corrupted or incomplete downstream data processing.

---

## Workflow Execution Flow

```text
[Start Pipeline]
       │
       ▼
[1. Trigger Earthquake PySpark Job]
       │
       ▼
[Monitor Status until SUCCEEDED] ────► (If Failed: Stop Pipeline)
       │
       ▼
[2. Trigger User Countries Job]
       │
       ▼
[Monitor Status until SUCCEEDED] ────► (If Failed: Stop Pipeline)
       │
       ▼
[Pipeline Completed Successfully]
```

### Step 4: BigQuery Integration & Reference Tables (`asia-southeast1`)
In BigQuery, I created the `berns_earthquake_db` dataset in **`asia-southeast1`** and configured external and reference tables to query earthquake events directly from GCS without duplicating raw files:

<img width="1068" height="441" alt="image" src="https://github.com/user-attachments/assets/a434a41e-2baf-49e3-b619-a8ee07fa0fe0" />


1. **`table_earthquakes` (External Table):**
   - Points to the GCS path: `gs://berns-earthquake-pipeline-gcp/processed/earthquakes/*.csv`
   - Dynamically reads newly ingested daily earthquake partitions without manual `LOAD DATA INTO` commands.

2. **`table_user_countries` (Reference Table):**
   - Points to the GCS path: (`gs://berns-earthquake-pipeline-gcp/processed/users/*.csv`)
   - Dynamically reads across all partitioned subfolders at once.

3. **`ref_country_bounds` (Coordinate Bounding-Box Lookup Table):**
   - Created directly in `berns_earthquake_db` (`asia-southeast1`) to match earthquake `latitude` and `longitude` coordinates to monitored countries using coordinate ranges (`min_lat`, `max_lat`, `min_lon`, `max_lon`) and `priority` rules for overlaps.
   - Replaces unreliable text parsing on USGS `place` fields—which often lack country labels for U.S. states such as Alaska or island territories such as the Kermadec Islands—while avoiding cross-region (`US` vs. `asia-southeast1`) public dataset constraints.



### Step 5: BigQuery SQL for Data Analysis

Instead of relying solely on substring matching against the USGS `place` description, the updated [query](https://github.com/btbarillo/DE_bootcamp3/blob/master/Projects/Week_7_Project/Earthquake_analysis.sql) resolves country attribution in two stages:
1. Matches unique earthquake coordinates (`latitude`, `longitude`) against `berns_earthquake_db.ref_country_bounds` (`BETWEEN min_lat AND max_lat` and `BETWEEN min_lon AND max_lon`), using `ROW_NUMBER()` sorted by `priority ASC` to avoid duplicate matches when boxes overlap.
2. Joins the matched `country_name` with unique records from `berns_earthquake_db.table_user_countries` to get `region`, `risk_threshold_mag`, and `emergency_contact_email`.

**Conditional Alert Logic**

The query uses a conditional `CASE WHEN` evaluation to categorize events (`magnitude >= 4.0`) based on country-specific risk levels:

* **`CRITICAL ALERT`:** Triggered if an earthquake's magnitude is greater than or equal to the country's defined `risk_threshold_mag`.
* **`MONITOR`:** Assigned if the earthquake's magnitude falls below the designated threshold or occurs outside currently configured country profiles.

The analysis is saved in the reports folder under the bucket `berns-earthquake-pipeline-gcp`

<img width="1116" height="473" alt="image" src="https://github.com/user-attachments/assets/f48a1499-f011-43df-8c37-94d1d463143a" />


Here's the [sample result](https://github.com/btbarillo/DE_bootcamp3/blob/master/Projects/Week_7_Project/Parquet/reports_2026_12_02_earthquake_analysis) of the analysis (as of 12/2/2026):

| earthquake_id | place | magnitude | event_time | country_name | region | risk_threshold_mag | emergency_contact_email | alert_status |
| :--- | :--- | :---: | :--- | :--- | :--- | :---: | :--- | :---: |
| us6000uezw | 71 km N of Isangel, Vanuatu | 5.3 | 2026-12-02 06:02:43.000000 UTC | | | | | MONITOR |
| us6000uf17 | 40 km SSE of Severo-Kuril’sk, Russia | 5.2 | 2026-12-02 11:07:30.000000 UTC | | | | | MONITOR |
| aka2026xuzgkh | 33 km WSW of Nanwalek, Alaska | 5.2 | 2026-12-02 02:57:25.000000 UTC | United States | North America | 3.5 | alert_us@disaster.gov.us | **CRITICAL ALERT** |
| us6000uf01 | 264 km WSW of Adak, Alaska | 5.1 | 2026-12-02 06:28:36.000000 UTC | United States | North America | 3.5 | alert_us@disaster.gov.us | **CRITICAL ALERT** |
| us6000uf0v | 225 km E of Kuril’sk, Russia | 5.1 | 2026-12-02 10:01:41.000000 UTC | Japan | East Asia | 5.0 | alert_jp@disaster.gov.jp | **CRITICAL ALERT** |
| us6000uez8 | 156 km S of Severo-Kuril’sk, Russia | 4.8 | 2026-12-02 04:10:47.000000 UTC | | | | | MONITOR |
| aka2026xvdqji | 9 km NW of Point MacKenzie, Alaska | 4.8 | 2026-12-02 05:09:15.000000 UTC | United States | North America | 3.5 | alert_us@disaster.gov.us | **CRITICAL ALERT** |
| us6000uey4 | 20 km WNW of Tyrma, Russia | 4.7 | 2026-12-02 00:24:39.000000 UTC | | | | | MONITOR |
| us6000uey8 | 22 km S of Hihifo, Tonga | 4.7 | 2026-12-02 01:06:23.000000 UTC | | | | | MONITOR |
| us6000ueyv | 40 km WNW of Kirakira, Solomon Islands | 4.6 | 2026-12-02 03:18:47.000000 UTC | | | | | MONITOR |
| us6000ueys | 150 km E of Kuril’sk, Russia | 4.6 | 2026-12-02 02:58:31.000000 UTC | Japan | East Asia | 5.0 | alert_jp@disaster.gov.jp | MONITOR |
| us6000uf06 | 51 km NW of Isangel, Vanuatu | 4.6 | 2026-12-02 07:01:52.000000 UTC | | | | | MONITOR |
| us6000uf0z | 82 km NW of Ternate, Indonesia | 4.5 | 2026-12-02 10:33:22.000000 UTC | Indonesia | Southeast Asia | 4.5 | alert_id@disaster.gov.id | **CRITICAL ALERT** |
| us6000ueye | 285 km ESE of Attu Station, Alaska | 4.5 | 2026-12-02 02:15:29.000000 UTC | United States | North America | 3.5 | alert_us@disaster.gov.us | **CRITICAL ALERT** |
| us6000uf04 | 264 km WSW of Adak, Alaska | 4.5 | 2026-12-02 06:43:58.000000 UTC | United States | North America | 3.5 | alert_us@disaster.gov.us | **CRITICAL ALERT** |
| us6000uf10 | 75 km SE of Iwaki, Japan | 4.4 | 2026-12-02 10:30:25.000000 UTC | Japan | East Asia | 5.0 | alert_jp@disaster.gov.jp | MONITOR |
| pr2026335000 | 9 km ENE of Guaymate, Dominican Republic | 4.22 | 2026-12-01 17:58:43.000000 UTC | United States | North America | 3.5 | alert_us@disaster.gov.us | **CRITICAL ALERT** |
| aka2026xuxuaq | 267 km ESE of Attu Station, Alaska | 4.2 | 2026-12-02 02:13:24.000000 UTC | United States | North America | 3.5 | alert_us@disaster.gov.us | **CRITICAL ALERT** |
| us6000uey2 | 269 km ESE of Attu Station, Alaska | 4.2 | 2026-12-01 23:19:28.000000 UTC | United States | North America | 3.5 | alert_us@disaster.gov.us | **CRITICAL ALERT** |
| us6000uexn | 250 km NE of Lospalos, Timor Leste | 4.2 | 2026-12-01 22:56:49.000000 UTC | Indonesia | Southeast Asia | 4.5 | alert_id@disaster.gov.id | MONITOR |
| us6000uevw | 54 km S of Adak, Alaska | 4.1 | 2026-12-01 18:45:48.000000 UTC | United States | North America | 3.5 | alert_us@disaster.gov.us | **CRITICAL ALERT** |
| us6000uf16 | 17 km WNW of Teshio, Japan | 4.1 | 2026-12-02 10:55:10.000000 UTC | Japan | East Asia | 5.0 | alert_jp@disaster.gov.jp | MONITOR |


## Current Limitations & Future Improvements
- **Incomplete Country Risk Profiles (`table_user_countries`):** Not every country has a `risk_threshold_mag` and `emergency_contact_email` set up yet. Earthquakes outside the configured country list default to `MONITOR`, so the reference table needs regular updates as coverage expands.
- **Rectangular Bounding-Box Approximation (`ref_country_bounds`):** Using `min_lat`/`max_lat` and `min_lon`/`max_lon` boxes allows fast, region-compatible lookups inside `asia-southeast1`, but rectangular boxes can overlap nearby areas or offshore waters (such as the Kuril Islands near Japan or Caribbean neighbors near Puerto Rico/U.S. bounds). Future updates can load exact country or EEZ polygon boundaries (`ST_CONTAINS` / `ST_DWITHIN`) into `asia-southeast1` for better accuracy.
