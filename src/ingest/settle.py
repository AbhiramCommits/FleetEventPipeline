"""Wait until the handler has stored every landed event.

Event Grid delivers in the background, so the reporting tables must not be built right after publishing::

    python -m src.ingest.settle --timeout 600
"""

from __future__ import annotations

import argparse
import sys
import time

from src.common.db import fetch_all, get_conn
from src.common.logging import get_logger, log_event

logger = get_logger("fleet.ingest.settle")

# A landed event is done when it is in staging or in the reject table.
OUTSTANDING_SQL = """
WITH handled AS (
    SELECT vendor_event_id AS id FROM stg.gps_ping
    UNION SELECT vendor_event_id FROM stg.geofence_event
    UNION SELECT payload->>'id' FROM ctl.reject
), landed AS (
    SELECT source_id AS id FROM raw.gps_ping_raw
    UNION SELECT source_id FROM raw.geofence_event_raw
)
SELECT count(*) FROM landed LEFT JOIN handled USING (id) WHERE handled.id IS NULL
"""


def wait(timeout: float, interval: float = 5.0) -> int:
    """Return how many events are still missing when everything arrived or time ran out."""
    started = time.monotonic()
    with get_conn(autocommit=True) as conn:
        while True:
            missing = fetch_all(OUTSTANDING_SQL, conn=conn)[0][0]
            waited = time.monotonic() - started
            log_event(logger, "waiting for deliveries", missing=missing, waited_sec=round(waited, 1))
            if missing == 0 or waited >= timeout:
                return missing
            time.sleep(interval)


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--timeout", type=float, default=600)
    return int(wait(parser.parse_args(argv).timeout) > 0)


if __name__ == "__main__":
    sys.exit(main())
