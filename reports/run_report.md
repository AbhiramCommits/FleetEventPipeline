# FleetEventPipeline — run report

_Generated 2026-12-25T07:53:37.758500+00:00_

## Headline

|------------------------|-----------------|
| Events ingested (read) | 158,189         |
| Rows raw-landed        | 158,189         |
| Duplicates blocked     | 2,963           |
| Rows rejected          | 3,837           |
| Ingestion wall-clock   | 12.282 s        |
| Throughput             | 12,880.1 rows/s |
| Retries (429/503)      | 5               |
| Total pipeline runtime | 18.61 s         |
| DQ gates passed        | 7/7             |

## Rows per table

### Raw

| table              |    rows |
|--------------------|---------|
| gps_ping_raw       | 154,911 |
| geofence_event_raw |   3,278 |

### Staging

| table          |    rows |
|----------------|---------|
| gps_ping       | 148,111 |
| geofence_event |   3,278 |
| vehicle        |      40 |
| operator       |      24 |
| geofence       |       9 |

### Mart

| table                    |    rows |
|--------------------------|---------|
| dim_vehicle              |      40 |
| dim_operator             |      24 |
| dim_geofence             |       9 |
| dim_date                 |      29 |
| dim_time_of_day          |      24 |
| fact_gps_ping            | 148,111 |
| fact_trip_segment        |   4,682 |
| fact_idle_event          |   4,492 |
| fact_geofence_transition |   1,659 |

## Injected vs caught defects

| defect                   |   injected |   caught | recall   |
|--------------------------|------------|----------|----------|
| duplicate_events         |       3049 |     3036 | 99.57%   |
| late_arriving            |       1509 |     1478 | 97.95%   |
| null_gps                 |        784 |      781 | 99.62%   |
| null_island              |        781 |      777 | 99.49%   |
| out_of_range             |        699 |      697 | 99.71%   |
| unmatched_geofence_exits |          8 |        8 | 100.0%   |
| stale_vehicles           |          3 |        3 | 100.0%   |

## Rejected rows by reason

| reason_code         |   rows |
|---------------------|--------|
| LATE_ARRIVING       |   1507 |
| MISSING_GPS         |    805 |
| NULL_ISLAND         |    811 |
| OUT_OF_RANGE_LATLON |    714 |

## Utilization by asset type

| asset_type   |   moving_hours |   idle_hours | utilization   | idle   |
|--------------|----------------|--------------|---------------|--------|
| dozer        |        1243.49 |       475.57 | 72.34%        | 27.66% |
| excavator    |        1265.61 |       460    | 73.34%        | 26.66% |
| haul_truck   |        1260.84 |       450.79 | 73.66%        | 26.34% |
| pickup       |        1279.37 |       468.98 | 73.18%        | 26.82% |

## Top 10 idle assets (hours)

| vehicle_id   | name     | asset_type   |   idle_hours |
|--------------|----------|--------------|--------------|
| VEH-004      | Unit 004 | pickup       |        54.23 |
| VEH-018      | Unit 018 | dozer        |        52.08 |
| VEH-009      | Unit 009 | excavator    |        50.44 |
| VEH-037      | Unit 037 | excavator    |        50.03 |
| VEH-030      | Unit 030 | dozer        |        49.73 |
| VEH-019      | Unit 019 | haul_truck   |        49.61 |
| VEH-011      | Unit 011 | haul_truck   |        49.59 |
| VEH-012      | Unit 012 | pickup       |        49.35 |
| VEH-032      | Unit 032 | pickup       |        48.95 |
| VEH-023      | Unit 023 | haul_truck   |        48.94 |

## Geofence activity by site

| site            | job    |   entries |   exits |   mean_dwell_min |
|-----------------|--------|-----------|---------|------------------|
| Fairview Site 1 | J-1000 |       146 |     140 |           485.46 |
| Summit Site 2   | J-1007 |       142 |     140 |           480.71 |
| Bluffs Site 3   | J-1014 |       143 |     140 |           473.33 |
| Cedar Site 4    | J-1021 |       143 |     140 |           483.35 |
| Summit Site 5   | J-1028 |       119 |     120 |           477.19 |
| Summit Site 6   | J-1035 |       123 |     120 |           479.66 |

## Data-quality gates

| check                    | result   |   observed |   threshold | detail                                                                                                |
|--------------------------|----------|------------|-------------|-------------------------------------------------------------------------------------------------------|
| freshness                | PASS     |     0.0062 |         720 | newest=2026-12-25T07:53:14.839000+00:00 stale_vehicles(3)=VEH-015:40.5h, VEH-038:40.0h, VEH-031:38.5h |
| duplicate_rate           | PASS     |     1.8731 |           5 | deduped=2963 total=158189                                                                             |
| invalid_gps_reject_rate  | PASS     |     1.5041 |           3 | rejects=2330 total=154911                                                                             |
| referential_integrity    | PASS     |     0      |           0 | unmatched_fact_rows=0                                                                                 |
| unmatched_geofence_exits | PASS     |     0.4917 |           1 | unmatched=8 exits=1627                                                                                |
| row_count_drift          | PASS     |     6.8156 |          40 | current=148111 previous=158944                                                                        |
| watermark_monotonicity   | PASS     |     0      |           0 | all watermarks at or ahead of raw max                                                                 |
