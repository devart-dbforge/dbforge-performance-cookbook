# Methodology

How the numbers in the case folders (1.1–6.4) were measured. To reproduce them, follow [README.md](README.md).

## Test bench

| Item | Value |
|---|---|
| SQL Server | Microsoft SQL Server 2025 (RTM-CU10) (KB5125471) 17.0.5035.5, Enterprise Developer Edition (64-bit), on Linux (Ubuntu 24.04.5 LTS) |
| Image | `mcr.microsoft.com/mssql/server:2025-CU10-ubuntu-24.04`, digest `sha256:245f6b1c8903edae52cb20fa31419cefcde1a49938bb8c3447099011fc871ca3` |
| Container | Docker Engine 29.1.3 (Ubuntu package `docker.io`); `--cpus 4 --memory 14g`; `MSSQL_MEMORY_LIMIT_MB=12288`; data on a named volume |
| Host | Virtual machine under Xen: Intel Xeon Gold 6154 @ 3.00 GHz, 4 vCPU (1 socket, 4 cores, no SMT), 1 NUMA node, 15.4 GB RAM |
| Storage | 80 GB virtual disk on SSD, ext4 |
| Host OS | Ubuntu 26.04.1 LTS, kernel 7.0 |
| Client | go-sqlcmd v1.10.0, on the same host |
| Server settings | max server memory 8,192 MB; MAXDOP 4; cost threshold for parallelism 50 |
| SQL Server view of the host | `cpu_count` 4, `scheduler_count` 4, physical memory 12,288 MB |
| Collation | `SQL_Latin1_General_CP1_CI_AS` |
| Measurement dates | 2026-11-02 and 2026-11-03 |

## Database

- **`IndexHealthBench`:**
  - recovery model FULL, compatibility level 170, Query Store off;
  - data and log files preallocated at 8 GB each, so no autogrowth happens during a run.
- **Tables:**
  - `sales.big_orders`: 5,000,000 rows;
  - `person.big_person`: 2,000,000 rows;
  - `production.big_products`: 2,000,000 rows.
  - All are generated deterministically from the row number by `bench.gen_*` functions.
- **Checksums:** `CHECKSUM_AGG(BINARY_CHECKSUM(*))` of each table equals its generator and the published value (−425731092, −376889449, −1897628799). The setup script fails otherwise. During benchmark setup, a separate determinism check verified the checksums of the loaded tables against the generators and the reference values.
- **Baseline:** every case starts from the same restored baseline backup.
- **Adaptive feedback:** off in the test database. These features change memory grants, DOP or cardinality estimates between executions of the same query, so the runs of a variant would not measure the same plan. The settings are:
  - row-mode and batch-mode memory grant feedback;
  - percentile grant;
  - feedback persistence;
  - DOP feedback;
  - CE feedback and CE feedback for expressions.
- **Results:** every run, index state, verification result and plan is stored in a results database.

## Runs

- **Number of runs:**
  - 5 timed runs per variant, workload and cache state;
  - Case 2.1 uses a later run with 11 timed executions per variant. Case 2.4 uses a later run with 11 timed INSERT executions per variant, after the script was updated to rebuild the composite index before variant B;
  - Group 5 aggregates five passes, starting with the second full pass and adding four Group 5 passes.
- **Cold cache:** `CHECKPOINT` and `DBCC DROPCLEANBUFFERS` before each run.
- **Warm cache:** one untimed run, then the timed runs.
- **Write workloads:**
  - run warm;
  - their rows are removed or restored by a cleanup step outside the measured window;
  - DELETE cleanups wait until ghost records are cleaned up;
  - the log is backed up to `NUL` after each run, so log size and VLF state do not drift.
- **Maintenance operations** (UPDATE STATISTICS in 4.1, REORGANIZE and REBUILD in 4.2–4.4, the 6.2 loads, and Group 5 maintenance) run "as is", with no cache action.
- **Published value:** the median of the runs, with min–max.
- **Spread:** (max − min) / median.

## Timing

- **Cached statements.** Duration and CPU time come from `sys.dm_exec_query_stats` (`last_elapsed_time`, `last_worker_time`, in microseconds).
  - The entries executed by a run are found by comparing them with a snapshot taken before the run: a new plan, or a higher execution count.
  - No clock is involved in that matching.
- **Statements that are not cached** (`OPTION (RECOMPILE)` in Cases 4.1 and 4.2; procedure calls and multi-statement operations):
  - duration comes from the monotonic `sys.dm_os_sys_info.ms_ticks` (1 ms);
  - CPU comes from `sys.dm_exec_requests.cpu_time`.
- **Recorded source.** Every run records its timer source, `query_stats` or `ticks`.
  - The final raw results.csv contains 554 `query_stats` rows and 111 `ticks` rows. The five-pass Group 5 archive is tracked separately.
  - The only zero durations are the do-nothing maintenance step of Group 5 strategy N.
- **Why not `SYSDATETIME()`.** On this host it advances in steps of about 4 ms, and it is wall-clock time.
  - While the host clock was adjusted, it was wrong by up to 366 ms and produced zero durations for 6–7 ms queries.
  - It is recorded for reference only.
- **Measured error against `dm_exec_query_stats`,** 60 runs of a 60–90 ms query:

| Source | Mean error | Max error |
|---|---|---|
| `sys.dm_os_sys_info.ms_ticks` | 0.37–0.50 ms | 1.19 ms |
| `sys.dm_exec_requests.total_elapsed_time` | 0.38–0.41 ms | 1.16 ms |
| `SYSDATETIME()` | 1.18–1.68 ms | 3.72 ms (366 ms while the clock was adjusted) |

- **CPU of parallel plans.** On a parallel plan, CPU time is the sum over all workers, so it can exceed the duration. For example, the Case 1.3 A scan on 4 vCPU uses about 4× its duration.
  - The harness value was checked against `SET STATISTICS TIME` on that query, 5 warm runs at DOP 4:
    - CPU agrees within 1 ms (466–481 ms in both);
    - duration agrees within 1 ms (118–122 ms);
    - CPU / duration = 3.92–3.94.

## Metrics

| Metric | Source |
|---|---|
| Duration, CPU | see Timing |
| Logical and physical reads | `sys.dm_exec_requests` of the session, before and after each run. Physical reads include read-ahead |
| Log volume | `sys.dm_io_virtual_file_stats` for the log file, bytes written during the run |
| Index state | `sys.dm_db_index_physical_stats` (`SAMPLED`): fragmentation, page density, page count, size, depth |
| Plan shape, estimated rows, memory grant, execution mode | actual plans captured with Extended Events (`query_post_execution_showplan`) and stored in the results database |
| Identical results | row count and `CHECKSUM_AGG(BINARY_CHECKSUM(*))` of the result of A and of B; for write cases, of the table after the workload |

**Logical reads are reported from warm runs.** With a cold cache, plans with nested-loops prefetch (`WithUnorderedPrefetch`, `WithOrderedPrefetch`) count extra pages. Examples: Case 1.1 B 885 cold against 321 warm; Case 6.1 A 33,586 against 14,527. Warm logical reads were stable across runs, with small differences in some variants. For example, Case 1.2 B recorded 321 logical reads in four warm runs and 324 in one.

## Quality gates

Verification compares row counts and checksums for the result sets or end-state projections covered by each case script. In Case 2.4, the check covers the read query. The INSERT workload uses a cleanup step to restore the baseline rows.
Every case passed four gates before its numbers were used:

1. **Identical results.** A and B return the same row count and checksum: all 24 cases and all four Group 5 strategies in all passes.
2. **Spread.**
   - REPEAT if the relative spread exceeds 20% **and** its absolute spread exceeds 0.5 ms.; EXPLAIN if it is above 15 %.
   - The 0.5 ms threshold is part of the benchmark protocol. For very short queries, the report emphasizes logical reads.
   - Every variant above 15 % is listed with its cause in the [spread report](Spread-Report.md).
   - All cases were run in two complete passes. The A/B ratio agrees within ±10 % in 34 of 41 comparisons.
3. **Expected plan.** Actual plans are captured for every case except 6.2 (1,000 statements per run) and Group 5.
4. **One environment.** A single environment record: the same version, CU and settings throughout.

## Known measurement effects

- **Bimodal INSERTs.**
  - A 100,000-row INSERT into a table with several nonclustered indexes runs in one of two speeds, 30–45 % apart, with identical work by every counter. It was reproduced on a second host.
  - Ruled out: the parallel plan (same at MAXDOP 1), hypervisor steal time (≈0.1 %), CPU frequency, lock escalation, statistics updates and page allocations.
  - These cases run 11 times, and their medians move with the share of runs in each mode. The A/B direction and size do not change.
- **Short queries** (1.4 prefix B, 1.2 warm B, 3.3): spreads of 15.3–103.7 % at 24–296 µs. The comparison uses logical reads.
- **Cold reads from the virtual disk:** the same physical reads take 1–4 ms more or less from run to run (1.1, 1.2, 4.3, 6.1 cold B).
- **`Group 5 effects vary by strategy and query.** Some changes are comparable to run-to-run variation, especially for the 1–8 ms queries.
  - The whole group was therefore run in 5 complete passes, each strategy from its own restore.
  - The published values are the median over passes, with min–max.
  - The per-cycle probe uses 3 cold runs; the final queries 5 cold runs.

## Disclaimer

- **Scope:** lab data, single-session workloads, one hardware configuration.
- **Hardware:** results depend on the hardware, configuration and software versions described above and may differ in other environments.
- **Out of scope:** concurrency effects, such as blocking during online or offline maintenance.
- **Edition:** SQL Server Developer Edition was used for testing. The same engine features are available in Enterprise Edition. Some behaviours differ in Standard Edition, for example parallel index operations.
