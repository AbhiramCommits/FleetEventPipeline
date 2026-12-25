# FleetEventPipeline

Collects GPS and geofence events from a simulated fleet of 40 construction vehicles and turns them into utilization and idle-time tables.
A Python job polls the vendor API and publishes the events to Azure Event Grid, a Node Function cleans them, and PostgreSQL holds the raw, cleaned and reporting layers.
Seven data-quality checks must pass before the numbers are reported.

**Measured on:** Azure in West US 3: Event Grid, a Flex Consumption Function and PostgreSQL 16 with 2 vCPUs. The local runs used an Apple M3 laptop, where the publisher posts straight to the same handler.

```
vendor API (mock) -> Python ingest -> raw.*
                          |
                          +-> Event Grid -> Node Function -> stg.* -> SQL -> mart.* -> Power BI views
                                  |               |
                                  |               +-> ctl.reject
                                  +-> dead-letter storage
```

## Results

The same 158,189 generated events, 29 days of driving, on Azure and on the laptop. **Every table has the same number of rows in both.**

| Measure | Azure | Laptop |
|---|---:|---:|
| Ingest and publish | 85.7 s (1,846 events/s) | 12.3 s (12,880 events/s) |
| Whole pipeline | 99.5 s | 18.6 s |
| Duplicates dropped | 2,963 | 2,963 |
| Rows rejected | 3,837 | 3,837 |
| Data-quality checks passed | 7 of 7 | 7 of 7 |

On Azure the ingest job still ran on the laptop, so its database writes crossed the internet. That is most of the difference.

| Event Grid | Result |
|---|---:|
| Time from landed to stored | median 0.50 s, p99 0.77 s, longest 1.1 s |
| Batches published and delivered | 6,167 of 6,167 |
| 20,000 events sent while the handler had no database | all stored 71 s after the repair, no duplicates |
| A malformed event | in dead-letter storage after one attempt |

The generator plants defects and records how many. Both runs found:

| Defect | Planted | Found |
|---|---:|---:|
| Duplicate events | 3,049 | 3,036 |
| Late events | 1,509 | 1,478 |
| Missing coordinates | 784 | 781 |
| Coordinates at 0, 0 | 781 | 777 |
| Coordinates out of range | 699 | 697 |
| Geofence exits without an entry | 8 | 8 |
| Vehicles that stopped reporting | 3 | 3 |

A late copy of an event with bad coordinates is rejected for its coordinates, so it is missing from the late count.

Sources: [Azure run](reports/azure_metrics.json), [Azure delivery](reports/azure_run.json), [outage test](reports/azure_outage.json), [laptop run](reports/metrics.json).

## What has been checked

| Checked | Not checked |
|---|---|
| The full pipeline on Azure, then deleted | Running it on Azure for longer than an hour |
| 33 Python and 9 Node tests, on the laptop, in CI and against the Azure database | |
| Retries after an outage, and dead-lettering | |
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

On Azure (needs Terraform and `az login`):

```bash
export ARM_SUBSCRIPTION_ID=... ALERT_EMAIL=... CLIENT_IP=...
./scripts/azure_up.sh      # prints the settings to export for the next line
make demo
./scripts/azure_down.sh    # deletes everything
```

[docs/runbook.md](docs/runbook.md) covers replays and failures.

## Limitations

- The vehicles, events and defects are generated, and the vendor API is a local mock.
- An event can be delivered more than once. The handler drops repeats by event id.
- Events more than 30 days old are rejected. They are kept in `ctl.reject` but not merged later.
- The Azure setup uses a database password and a topic key, not managed identities.
- Student subscriptions can't always get the smallest database. `db_sku` and `location` in [variables.tf](infra/terraform/variables.tf) change the size and region.

## What I learned

- **With a real queue, "sent" is not "stored".** The local version called the handler directly, so everything was stored when publishing ended. On Azure the reports could start too early, so the pipeline now waits until every event is in the staging or reject table.
- **A retry repeats everything, including the part that worked.** The handler stored rejected rows one by one, so a delivery that failed halfway would have counted them twice. Each delivery is now one transaction.
- **An error code decides what happens next.** Event Grid keeps retrying after a 500 and gives up at once after a 400. A malformed event used to cause a 500; now it goes straight to dead-letter storage.
- **Test data has bugs too.** The generator planted all its geofence gaps on the first day, and made events later than the current time. The results changed with the hour I ran it.
- A valid Terraform plan is not a deployment. The plan passed with a mocked Azure, but the account had no quota for that Functions plan and the first regions had no database to give.
- A detection rate above 100% is a counting mistake. I counted rejected rows, and a duplicate of a bad event is rejected twice.
