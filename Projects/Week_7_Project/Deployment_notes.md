# Deployment & Operations Runbook (`DEPLOYMENT.md`)

This runbook documents the end-to-end deployment, security configuration, cost controls, and operational verification for the **Earthquake Data & Alert Pipeline** on Google Cloud Platform (GCP).

---

## 1. Environment & Project Overview

* **GCP Project ID:** `project-a87897da-21db-4ae4-a6d`
* **Primary Region:** `asia-southeast1` (Singapore)
* **Cloud Storage Bucket:** `gs://berns-earthquake-pipeline-gcp`
  * Raw & Processed Data Path: `gs://berns-earthquake-pipeline-gcp/processed/earthquakes/*.csv`
* **BigQuery Dataset:** `berns_earthquake_db` (Location: `asia-southeast1`)
  * `table_earthquakes` 
  * `table_user_countries`
  * `ref_country_bounds` (Native bounding-box lookup table with `min_lat`, `max_lat`, `min_lon`, `max_lon`, and `priority` tie-breaking)

---

## 2. IAM Roles & Access Control (Principle of Least Privilege)

The following principals and role assignments were verified in **IAM & Admin > IAM** (`View by principals`):

### Active Principals & Assigned Roles

| Principal | Type | Current Assigned Roles | Purpose in Pipeline |
| :--- | :--- | :--- | :--- |
| `1023894234909-compute@developer.gserviceaccount.com` | Default Compute Service Account | `Cloud Data Fusion Runner`<br>`Dataproc Editor`<br>`Dataproc Worker`<br>`Storage Admin` | Executes batch processing jobs (Dataproc / Data Fusion) and reads/writes processed CSV files in Cloud Storage. |
| `dbeaver-bigquery-berns@project-a87897da-21db-4ae4-a6d.iam.gserviceaccount.com` | Custom Service Account | `BigQuery Admin` | External SQL client (DBeaver) connectivity for querying `berns_earthquake_db` and managing reference tables. |
| `btbarillo@gmail.com` | Project Owner (User) | `Organization Administrator`<br>`Owner (Legacy)`<br>`Project Mover`<br>`Service Usage Admin` | Administrative oversight, initial infrastructure provisioning, and billing management. |

### Least-Privilege Hardening Roadmap (Production Transition)

Broader roles (`Storage Admin`, `BigQuery Admin`, and `Dataproc Editor`) are currently used during development and testing to avoid access blocks. For production, these will be tightened to only the minimum required permissions:

* **Pipeline Execution Service Account:**
  * Replace `Storage Admin` with `roles/storage.objectAdmin` scoped strictly to `gs://berns-earthquake-pipeline-gcp`.
  * Retain `roles/dataproc.worker` and `roles/workflows.invoker` for automated orchestration.
* **Analytics / BI Service Account (`dbeaver-bigquery-berns`):**
  * Replace `BigQuery Admin` with `roles/bigquery.dataEditor` (scoped to `berns_earthquake_db`) and `roles/bigquery.jobUser`.

---

## 3. GCP Budgets, Alerts & Cost Visibility

Cost governance is configured under **Billing > Budgets & caps** and monitored via **Billing > Reports** on the Free Trial billing account.

### Budget & Alert Threshold Configuration

* **Budget Name:** `Berna`
* **Scope:** Project `project-a87897da-21db-4ae4-a6d`
* **Budget Period:** Monthly
* **Budget Type & Target Amount:** Specified amount — **$10.00 USD**
* **Alert Threshold Rules (Actual Spend):**
  * **50%** ($5.00) — Early warning email notification
  * **80%** ($8.00) — High-usage warning email notification
  * **100%** ($10.00) — Full budget threshold reached notification
* **Notification Channels:** Email alerts sent to billing administrators and project owners.

### Pipeline Cost Breakdown (Nov 30 – Dec 2, 2026 Run Window)

Verified in **Billing > Reports** (filtered to `project-a87897da-21db-4ae4-a6d` across the Dec 2 pipeline testing window):

| GCP Service | Gross Usage Cost | Free Trial / Other Savings | Net Subtotal |
| :--- | :---: | :---: | :---: |
| **Dataproc** | $0.13 | -$0.13 | $0.00 |
| **Networking** | $0.08 | -$0.08 | $0.00 |
| **Cloud Storage** | $0.00 | $0.00 | $0.00 |
| **Total (Filtered Window)** | **$0.21** | **-$0.21** | **$0.00** |

* **Remaining Free Trial Balance:** ~$39.71 USD credit remaining.
* **Cost Optimization Notes:**
  * Serverless/ephemeral Dataproc execution avoids idle cluster charges.
  * BigQuery external tables query GCS files directly without duplicating storage costs, while lightweight native tables (`ref_country_bounds`, `table_user_countries`) keep metadata and lookup scans minimal.
