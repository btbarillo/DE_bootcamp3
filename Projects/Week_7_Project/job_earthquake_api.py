import sys
import json
import logging
import requests
import pandas as pd
from datetime import datetime, timedelta, timezone
from zoneinfo import ZoneInfo
from io import StringIO
from google.cloud import storage

BUCKET_NAME = sys.argv[1] if len(sys.argv) > 1 else "berns-earthquake-pipeline-gcp"
storage_client = storage.Client()

logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(message)s")

MANILA_TZ = ZoneInfo("Asia/Manila")


def get_ph_now() -> datetime:
    return datetime.now(MANILA_TZ)


def extract() -> list[dict]:
    now_ph = get_ph_now()
    today_ph_str = now_ph.strftime("%Y-%m-%d")

    start_ph = datetime(now_ph.year, now_ph.month, now_ph.day, 0, 0, 0, tzinfo=MANILA_TZ)
    start_utc_str = start_ph.astimezone(timezone.utc).strftime("%Y-%m-%dT%H:%M:%S")

    direct_url = (
        f"https://earthquake.usgs.gov/fdsnws/event/1/query"
        f"?format=geojson&starttime={start_utc_str}&minmagnitude=2.5"
    )

    headers = {
        "User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36"
    }

    logging.info(f"Fetching today's USGS API events (since {start_utc_str} UTC): {direct_url}")

    try:
        response = requests.get(direct_url, headers=headers, timeout=30)
        response.raise_for_status()
        data = response.json()
        features = data.get("features", [])
        logging.info(f"Successfully fetched {len(features)} live earthquake records.")
    except Exception as err:
        logging.error(f"Primary fetch failed: {err}. Attempting fallback feed...")
        backup_url = "https://earthquake.usgs.gov/earthquakes/feed/v1.0/summary/2.5_day.geojson"
        response = requests.get(backup_url, headers=headers, timeout=30)
        response.raise_for_status()
        data = response.json()
        features = data.get("features", [])

    raw_key = f"raw/earthquakes/{today_ph_str}/earthquakes_raw.json"

    try:
        bucket = storage_client.bucket(BUCKET_NAME)
        blob = bucket.blob(raw_key)
        blob.upload_from_string(json.dumps(features, indent=2), content_type="application/json")
        logging.info(f"Successfully saved raw JSON payload to gs://{BUCKET_NAME}/{raw_key}")
    except Exception as e:
        logging.warning(f"Could not upload raw JSON to GCS: {e}")

    return features


def transform(records: list[dict]) -> pd.DataFrame:
    logging.info(f"Transforming {len(records)} records")

    cols = [
        "id",
        "magnitude",
        "place",
        "title",
        "event_time",
        "longitude",
        "latitude",
        "depth",
        "loaded_at",
    ]

    if not records:
        return pd.DataFrame(columns=cols)

    df = pd.json_normalize(records)
    column_mapping = {
        "id": "id",
        "properties.mag": "magnitude",
        "properties.place": "place",
        "properties.title": "title",
        "properties.time": "event_time",
        "geometry.coordinates": "coordinates",
    }

    existing_cols = [col for col in column_mapping.keys() if col in df.columns]
    df = df[existing_cols].copy()
    df = df.rename(columns=column_mapping)

    if "coordinates" in df.columns:
        df["longitude"] = df["coordinates"].apply(
            lambda c: c[0] if isinstance(c, list) and len(c) > 0 else None
        )
        df["latitude"] = df["coordinates"].apply(
            lambda c: c[1] if isinstance(c, list) and len(c) > 1 else None
        )
        df["depth"] = df["coordinates"].apply(
            lambda c: c[2] if isinstance(c, list) and len(c) > 2 else None
        )
        df = df.drop(columns=["coordinates"])
    else:
        for c in ["longitude", "latitude", "depth"]:
            if c not in df.columns:
                df[c] = None

    for num_col in ["magnitude", "longitude", "latitude", "depth"]:
        if num_col in df.columns:
            df[num_col] = pd.to_numeric(df[num_col], errors="coerce")

    if "event_time" in df.columns:
        ts = (
            pd.to_datetime(df["event_time"], unit="ms", utc=True)
            .dt.tz_convert(MANILA_TZ)
        )
        df["event_time"] = ts.dt.strftime("%Y-%m-%d %H:%M:%S") + "+08:00"

    if "place" in df.columns:
        df["place"] = df["place"].fillna("Unknown Location")
    if "title" in df.columns:
        df["title"] = df["title"].fillna("Untitled Event")

    if "id" in df.columns:
        df = df.drop_duplicates(subset=["id"], keep="last")

    df["loaded_at"] = get_ph_now().isoformat(timespec="seconds")

    for c in cols:
        if c not in df.columns:
            df[c] = None

    return df[cols]


def load_to_gcs(df: pd.DataFrame) -> int:
    today_ph_str = get_ph_now().strftime("%Y-%m-%d")
    gcs_key = f"processed/earthquakes/dt={today_ph_str}/earthquakes_clean.csv"
    logging.info(f"Loading {len(df)} records into GCS bucket at gs://{BUCKET_NAME}/{gcs_key}")

    csv_buffer = StringIO()
    df.to_csv(csv_buffer, index=False)

    bucket = storage_client.bucket(BUCKET_NAME)
    blob = bucket.blob(gcs_key)
    blob.upload_from_string(csv_buffer.getvalue(), content_type="text/csv")
    logging.info("Successfully loaded clean data to GCS!")
    return len(df)


if __name__ == "__main__":
    raw_data = extract()
    transformed_df = transform(raw_data)

    if not transformed_df.empty:
        loaded_count = load_to_gcs(transformed_df)
        print(f"\nPipeline run successful! Total earthquake records loaded to GCS: {loaded_count}")
    else:
        print("\nNo records were transformed or loaded.")