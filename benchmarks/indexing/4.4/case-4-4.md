# Case 4.4: Is REBUILD worth its cost?

Part of SQL Server Index Health Benchmark 2027. Overview of the collection: [README.md](../README.md).

## Common conditions

- **Server:** SQL Server 2025 CU10 (17.0.5035.5), Enterprise Developer Edition, in a Linux container.
- **Host:** 4 vCPU, a virtual SSD disk; max server memory 8,192 MB; MAXDOP 4; cost threshold for parallelism 50.
- **Database:** `IndexHealthBench`, compatibility level 170, FULL recovery. Each case starts from the restored baseline.
- **Runs:** the median of 5 runs per variant, with min–max in brackets. Exceptions: 11 runs for Case 2.1 and the Case 2.4 INSERT; Group 5 uses the median over 5 passes.
- **Cold cache:** `CHECKPOINT` and `DBCC DROPCLEANBUFFERS` before each run.
- **Warm cache:** one untimed run followed by the timed runs.
- **Write workloads:** warm cache. Rows are removed or restored after each run, outside the measured window, and the log is backed up after each run.
- **Change column:** B relative to A, unless the table header says otherwise. Ratios are written as in the findings.

**Setup**

|  | A: Fragmented | B: After REBUILD |
| --- | --- | --- |
| Table | `person.big_person_frag`, 2,000,000 rows | Same table, built as in A |
| Index state | 99.3% fragmentation, 69.0% density, 20,666 pages, depth 4 | 0.0% fragmentation, 99.6% density, 14,391 pages, depth 3 |
| Build | `EXEC bench.build_person_frag;` (procedure in Group 3) | Same build, then the operation below |
| Operation | – | `ALTER INDEX ix_big_person_frag_email ON person.big_person_frag REBUILD;` |

**Workload (effect: range scan)** – as in Case 4.3.

**Workload (cost: the REBUILD itself)**

```sql
ALTER INDEX ix_big_person_frag_email ON person.big_person_frag REBUILD;
```

**Method:** range scan cold and warm, 5 runs each. REBUILD, 5 runs. Log figures apply to FULL recovery only. Median with min–max in brackets.

**Result**

| Metric | A: Fragmented | B: After REBUILD | Change (B vs A) |
| --- | --- | --- | --- |
| Range scan, cold (ms) | 40.5 (39.0–46.6) | 14.4 (13.6–15.5) | −64% (2.8× faster) |
| Range scan, warm (ms) | 11.46 (11.16–11.83) | 11.71 (10.80–12.10) | +2% (no difference) |
| Range scan logical reads | 646 | 455 | −30% |
| REBUILD duration (s) | – | 0.967 (0.919–1.053) | 13× faster than REORGANIZE (Case 4.3) |
| REBUILD CPU (s) | – | 2.48 (parallel plan) | – |
| REBUILD log (MB) | – | 122.0 | 3.6× less than REORGANIZE (Case 4.3) |

**Decision rule:**
- REBUILD is preferable to REORGANIZE when its query performance benefits justify the maintenance time and transaction log volume.
- On heavily fragmented indexes, it is often both faster and cheaper.
- Offline REBUILD blocks access to the index for its duration.

**Finding:** On the same fragmented index, REBUILD took 0.97 s and 122 MB of log, against 12.7 s and 437 MB for REORGANIZE. That is 13× faster with 3.6× less log. The cold range scan also took 21% less time after REBUILD than after REORGANIZE (14.4 ms vs 18.1 ms; 473 vs 545 physical reads), with an index one level shallower.

## Files in this folder

- `case-4-4.sql`: the case script as run in the benchmark
- `00-server-config.sql`, `01-results-db.sql`, `02-bench-db.sql`, `03-harness.sql`, `04-baseline-backup.sql`, `restore-baseline.sql`: setup scripts shared by all cases. They contain the server settings, the results database, the benchmark database and generator, the measurement procedures, and the baseline backup and restore
- `plans/`: actual execution plans captured for this case (.sqlplan)
- `results-compare_ab.csv`: rows for case 4.4 from the final benchmark results
- `results-index_state.csv`: rows for case 4.4 from the final benchmark results
- `findings-excerpt.md`: the findings for case 4.4
