# FleetEventPipeline — run report

_Generated 2026-12-24T23:10:09.615631+00:00_

## Headline

|------------------------|-----------------|
| Events ingested (read) | 173,793         |
| Rows raw-landed        | 173,793         |
| Duplicates blocked     | 3,263           |
| Rows rejected          | 4,214           |
| Ingestion wall-clock   | 13.21 s         |
| Throughput             | 13,156.4 rows/s |
| Retries (429/503)      | 5               |
| Total pipeline runtime | 20.9 s          |
| DQ gates passed        | 7/7             |

## Rows per table

### Raw

| table              |    rows |
|--------------------|---------|
| gps_ping_raw       | 170,241 |
| geofence_event_raw |   3,552 |

### Staging

| table          |    rows |
|----------------|---------|
| gps_ping       | 162,764 |
| geofence_event |   3,552 |
| vehicle        |      40 |
| operator       |      24 |
| geofence       |       9 |

### Mart

| table                    |    rows |
|--------------------------|---------|
| dim_vehicle              |      40 |
| dim_operator             |      24 |
| dim_geofence             |       9 |
| dim_date                 |      30 |
| dim_time_of_day          |      24 |
| fact_gps_ping            | 162,764 |
| fact_trip_segment        |   5,140 |
| fact_idle_event          |   4,927 |
| fact_geofence_transition |   1,800 |

## Injected vs caught defects

| defect                   |   injected |   caught | recall   |
|--------------------------|------------|----------|----------|
| duplicate_events         |       3350 |     3339 | 99.67%   |
| late_arriving            |       1658 |     1620 | 97.71%   |
| null_gps                 |        882 |      880 | 99.77%   |
| null_island              |        794 |      791 | 99.62%   |
| out_of_range             |        811 |      810 | 99.88%   |
| unmatched_geofence_exits |          8 |        8 | 100.0%   |
| stale_vehicles           |          3 |        3 | 100.0%   |

## Rejected rows by reason

| reason_code         |   rows |
|---------------------|--------|
| LATE_ARRIVING       |   1655 |
| MISSING_GPS         |    908 |
| NULL_ISLAND         |    819 |
| OUT_OF_RANGE_LATLON |    832 |

## Utilization by asset type

| asset_type   |   moving_hours |   idle_hours | utilization   | idle   |
|--------------|----------------|--------------|---------------|--------|
| dozer        |        1392.94 |       501.35 | 73.53%        | 26.47% |
| excavator    |        1406.11 |       491.98 | 74.08%        | 25.92% |
| haul_truck   |        1392.72 |       506.67 | 73.32%        | 26.68% |
| pickup       |        1401.58 |       508.83 | 73.37%        | 26.63% |

## Top 10 idle assets (hours)

| vehicle_id   | name     | asset_type   |   idle_hours |
|--------------|----------|--------------|--------------|
| VEH-015      | Unit 015 | haul_truck   |        58.13 |
| VEH-002      | Unit 002 | dozer        |        55.79 |
| VEH-024      | Unit 024 | pickup       |        55.44 |
| VEH-020      | Unit 020 | pickup       |        55.39 |
| VEH-025      | Unit 025 | excavator    |        54.78 |
| VEH-003      | Unit 003 | haul_truck   |        54.2  |
| VEH-012      | Unit 012 | pickup       |        53.59 |
| VEH-031      | Unit 031 | haul_truck   |        53.28 |
| VEH-001      | Unit 001 | excavator    |        53.1  |
| VEH-027      | Unit 027 | haul_truck   |        53.03 |

## Geofence activity by site

| site            | job    |   entries |   exits |   mean_dwell_min |
|-----------------|--------|-----------|---------|------------------|
| Fairview Site 1 | J-1000 |       153 |     154 |           487.31 |
| Summit Site 2   | J-1007 |       152 |     154 |           479.7  |
| Bluffs Site 3   | J-1014 |       153 |     154 |           486.06 |
| Cedar Site 4    | J-1021 |       153 |     154 |           483.4  |
| Summit Site 5   | J-1028 |       132 |     132 |           474.44 |
| Summit Site 6   | J-1035 |       131 |     132 |           485.09 |

## Data-quality gates

| check                    | result   |   observed |   threshold | detail                                                                                                |
|--------------------------|----------|------------|-------------|-------------------------------------------------------------------------------------------------------|
| freshness                | PASS     |     3.9159 |         720 | newest=2026-12-24T19:15:11.933000+00:00 stale_vehicles(3)=VEH-039:30.3h, VEH-018:30.0h, VEH-007:29.9h |
| duplicate_rate           | PASS     |     1.8775 |           5 | deduped=3263 total=173793                                                                             |
| invalid_gps_reject_rate  | PASS     |     1.5032 |           3 | rejects=2559 total=170241                                                                             |
| referential_integrity    | PASS     |     0      |           0 | unmatched_fact_rows=0                                                                                 |
| unmatched_geofence_exits | PASS     |     0.4545 |           1 | unmatched=8 exits=1760                                                                                |
| row_count_drift          | PASS     |     6.7955 |          40 | current=162764 previous=174631                                                                        |
| watermark_monotonicity   | PASS     |     0      |           0 | all watermarks at or ahead of raw max                                                                 |
