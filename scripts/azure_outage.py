"""Test recovery on Azure: break the Function's database password, send 20,000 stored events again, repair it.

    python scripts/azure_outage.py --resource-group NAME --function-app NAME --out reports/azure_outage.json

Needs DB_DSN, EVENTGRID_ENDPOINT, EVENTGRID_KEY and an Azure sign-in (az login), after a finished run.
"""

from __future__ import annotations

import argparse
import json
import os
import subprocess
import time
from pathlib import Path

from src.common.db import get_conn
from src.ingest.eventgrid import build_envelopes, publish

SAMPLE_SQL = """
SELECT DISTINCT ON (r.source_id) r.payload
  FROM raw.gps_ping_raw r JOIN stg.gps_ping s ON s.vendor_event_id = r.source_id
 ORDER BY r.source_id LIMIT 20000
"""


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--resource-group", required=True)
    parser.add_argument("--function-app", required=True)
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()
    dsn = os.environ["DB_DSN"]

    def set_dsn(value: str) -> None:
        subprocess.run(
            ["az", "functionapp", "config", "appsettings", "set", "-g", args.resource_group, "-n", args.function_app,
             "--settings", f"DB_DSN={value}", "-o", "none"], check=True, capture_output=True)

    with get_conn(autocommit=True) as conn:
        def stored() -> int:
            return conn.execute("SELECT count(*) FROM stg.gps_ping WHERE vendor_event_id = ANY(%s)", (ids,)).fetchone()[0]

        rows = [r[0] for r in conn.execute(SAMPLE_SQL)]
        ids = [r["id"] for r in rows]
        before = conn.execute("SELECT count(*) FROM stg.gps_ping").fetchone()[0]
        set_dsn(dsn.replace("fleet:", "fleet:wrong", 1))
        try:
            time.sleep(20)  # the Function restarts with the new setting
            conn.execute("DELETE FROM stg.gps_ping WHERE vendor_event_id = ANY(%s)", (ids,))
            for i in range(0, len(rows), 1000):
                publish(build_envelopes("gps", rows[i : i + 1000], None))
            time.sleep(45)
            during = stored()
        finally:
            set_dsn(dsn)
        repaired = time.monotonic()
        while (count := stored()) < len(ids) and time.monotonic() - repaired < 600:
            time.sleep(10)
        report = {
            "events_sent_during_outage": len(ids),
            "stored_during_outage": during,
            "stored_after_repair": count,
            "seconds_after_repair": round(time.monotonic() - repaired),
            "table_rows_before": before,
            "table_rows_after": conn.execute("SELECT count(*) FROM stg.gps_ping").fetchone()[0],
        }
    args.out.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(report, indent=2))


if __name__ == "__main__":
    main()
