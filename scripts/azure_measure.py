"""Measure a finished run on Azure: delivery latency from the database, delivery counts from Azure Monitor.

    python scripts/azure_measure.py --resource-group NAME --since 2027-01-01T10:00:00Z --out reports/azure_run.json

Azure Monitor lags a few minutes behind. Needs DB_DSN and an Azure sign-in (az login).
"""

from __future__ import annotations

import argparse
import json
import subprocess
from pathlib import Path

from src.common.db import fetch_all

# Both times come from the database clock. An event sent twice is measured to its first stored copy.
LATENCY_SQL = """
WITH landed AS (
    SELECT source_id AS id, min(ingested_at) AS at FROM raw.gps_ping_raw GROUP BY 1
    UNION ALL SELECT source_id, min(ingested_at) FROM raw.geofence_event_raw GROUP BY 1
), stored AS (
    SELECT vendor_event_id AS id, ingested_at AS at FROM stg.gps_ping
    UNION ALL SELECT vendor_event_id, ingested_at FROM stg.geofence_event
), waits AS (
    SELECT extract(epoch FROM stored.at - landed.at) AS seconds FROM landed JOIN stored USING (id)
)
SELECT count(*), percentile_cont(ARRAY[0.5, 0.95, 0.99, 1]) WITHIN GROUP (ORDER BY seconds) FROM waits
"""
METRICS = ["PublishSuccessCount", "DeliverySuccessCount", "DeliveryAttemptFailCount", "DeadLetteredCount"]


def az(*args: str) -> dict | list:
    run = subprocess.run(["az", *args, "-o", "json"], capture_output=True, text=True, check=True)
    return json.loads(run.stdout)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--resource-group", required=True)
    parser.add_argument("--since", required=True, help="start of the run, in UTC")
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()
    count, seconds = fetch_all(LATENCY_SQL)[0]
    topic = az("eventgrid", "topic", "list", "-g", args.resource_group)[0]["id"]
    metrics = az("monitor", "metrics", "list", "--resource", topic, "--metric", *METRICS,
                 "--aggregation", "Total", "--interval", "PT1M", "--start-time", args.since)
    report = {
        "events_stored": count,
        "landed_to_stored_sec": dict(zip(["p50", "p95", "p99", "max"], [round(float(s), 2) for s in seconds], strict=True)),
        "event_grid": {
            m["name"]["value"]: int(sum(p.get("total") or 0 for t in m["timeseries"] for p in t["data"])) for m in metrics["value"]
        },
    }
    args.out.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(report, indent=2))


if __name__ == "__main__":
    main()
