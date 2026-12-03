# Methodology

## Test bench

- SQL Server 2025 Developer Edition, Docker image mcr.microsoft.com/mssql/server with the pinned CU tag 2025-CU10-ubuntu-24.04 (17.0.5035.5)
- 4 vCPU (Intel Xeon Gold 6154, Xen VM), 16 GB RAM (container limit 14 GB), SSD-backed virtual disk
- Maximum server memory 8,192 MB, MAXDOP 4, cost threshold for parallelism 50
- Host: Ubuntu 26.04 LTS, Docker 29.1.3; client go-sqlcmd 1.10.0; collation SQL_Latin1_General_CP1_CI_AS.

## Database

- IndexHealthBench, recovery model FULL, compatibility level 170
- Tables sales.big_orders (5M rows), person.big_person (2M rows), production.big_products (2M rows) generated deterministically from the row number: every reader gets identical data (checksums −425731092, −376889449, −1897628799)
- Each case starts from the same restored baseline backup.

## Runs

- 5 runs per variant; median with min–max spread
- Cold cache (CHECKPOINT + DBCC DROPCLEANBUFFERS) and warm cache reported separately
- A run set with a spread above 20% of the median is repeated, and every spread above 15% is explained in the spread report
- INSERT workloads with two execution speeds use 11 runs
- Group 5 was run in 5 complete passes and reports the median over passes; per-cycle measurements use 3 runs
- All cases were run in two complete passes on the same host. The INSERT workloads were run again with 11 timed runs instead of five

## Metric sources

- Duration and CPU: sys.dm_exec_query_stats, or the monotonic ms_ticks for statements that are not cached
- Logical and physical reads: sys.dm_exec_requests
- Log volume: sys.dm_io_virtual_file_stats
- Index state: sys.dm_db_index_physical_stats (SAMPLED)
- Identical results in A and B are checked by row count and checksum.

## Limitations

These tests use lab data, single-session workloads, and one hardware configuration. The results depend on the hardware, configuration, and software versions described here and may differ in other environments. Concurrency effects (blocking during maintenance) are out of scope of this report.
