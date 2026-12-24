# FleetEventPipeline

Collects GPS and geofence events from a simulated fleet of 40 construction vehicles and turns them into utilization and idle-time tables.
A Python job polls the vendor API, publishes the events in the Azure Event Grid format to a Node handler, and PostgreSQL holds the raw, cleaned and reporting layers.
Seven data-quality checks must pass before the numbers are reported.

Environment: everything below ran on one Apple M3 laptop with PostgreSQL 16 in Docker. Event Grid is emulated: the publisher posts to the handler directly. No Azure service has been used yet.

```
vendor API (mock) -> Python ingest -> raw.*
                          |
                          +-> Event Grid envelopes -> Node handler -> stg.* -> SQL -> mart.* -> Power BI views
                                                          |
                                                          +-> ctl.reject
```

## Results

One run of `make demo` over 30 days of generated events ([metrics](reports/metrics.json), [report](reports/run_report.md)):

| Measure | Value |
|---|---:|
| Events read | 173,793 |
| Ingest time | 13.2 s (13,156 events/s) |
| Whole pipeline | 20.9 s |
| Injected 429/503 errors retried | 5 |
| Data-quality checks passed | 7 of 7 |

The generator plants defects and records how many. The pipeline found:

| Defect | Planted | Found |
|---|---:|---:|
| Duplicate events | 3,350 | 3,339 |
| Late events | 1,658 | 1,620 |
| Missing coordinates | 882 | 880 |
| Coordinates at 0, 0 | 794 | 791 |
| Coordinates out of range | 811 | 810 |
| Geofence exits without an entry | 8 | 8 |
| Vehicles that stopped reporting | 3 | 3 |

A late copy of an event with bad coordinates is rejected for its coordinates, so it is missing from the late count.

## What has been checked

| Checked | Not checked |
|---|---|
| The full pipeline, 32 Python and 7 Node tests, in CI | A real Event Grid topic |
| The handler's answer to Event Grid's validation request | The handler running as an Azure Function |
| The Terraform plan, with a mocked Azure | Creating the resources |
| The Power BI views return rows without empty keys | The Power BI report: only its design is in the repo |

## How to run

Needs Docker, Python 3.11 and Node 20.

```bash
cp .env.example .env
python3 -m venv .venv && .venv/bin/pip install -r requirements.txt
npm install
docker compose up -d
make demo
make test
```

`scripts/azure_up.sh` creates an Event Grid topic, the Function, a small PostgreSQL server, dead-letter storage and a $10 budget alert; `scripts/azure_down.sh` deletes them. [docs/runbook.md](docs/runbook.md) covers replays and failures.

## Limitations

- The vehicles, events and defects are generated.
- An event can be delivered more than once. The handler drops repeats by event id.
- Events more than 30 days old are rejected. They are kept in `ctl.reject` but not merged later.
- The Azure setup uses a database password and a topic key, not managed identities.

## What I learned

- A detection rate above 100% is a counting mistake. I counted rejected rows, and a duplicate of a bad event is rejected twice. Counting distinct events fixed it.
- Test data can expire. The generated events were cached, and two months later all of them were older than the 30-day limit, so the demo rejected every row. The cache now lasts one day.
- Rejecting rows one at a time is fine for 2% bad data and very slow when everything is bad.
