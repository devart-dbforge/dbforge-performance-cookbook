# Case 4.2: Does REORGANIZE update statistics?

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

|  | A: After REORGANIZE | B: After REBUILD |
| --- | --- | --- |
| Table and index | As Case 4.1 (stale-statistics setup) | Same as A |
| Operation | `ALTER INDEX ix_big_orders_status ON sales.big_orders REORGANIZE;` | Then `ALTER INDEX ix_big_orders_status ON sales.big_orders REBUILD;` |
| Statistics `last_updated` | Not updated: it stayed at the index creation time, before the 1,000,000 new rows | Updated by the REBUILD (full scan) |

**Workload**

Same query as Case 4.1:

```sql
DECLARE @id int, @d datetime2(0), @t decimal(10, 2);
SELECT @id = order_id, @d = order_date, @t = total_amount
FROM sales.big_orders
WHERE order_status = 'H'
OPTION (RECOMPILE);
```

**Method:** cold and warm, 5 runs each, median with min–max in brackets. The query was measured after REORGANIZE and again after REBUILD.

**Result**

| Metric | A: After REORGANIZE | B: After REBUILD | Change (B vs A) |
| --- | --- | --- | --- |
| Statistics updated | No | Yes (full scan) | – |
| Estimated rows | 1 | 1,000,000 | – |
| Plan | Index Seek + Key Lookup | Clustered Index Scan (parallel) | – |
| Duration, warm (ms) | 1,850 (1,770–1,853) | 261 (247–272) | −86% (A is 7.1× slower) |
| Duration, cold (ms) | 2,531 (2,437–2,569) | 713 (652–742) | −72% (A is 3.5× slower) |
| Logical reads | 3,001,403 | 101,014 | −97% (A is 30× higher) |

**Decision rule:**
- If your maintenance relies on REORGANIZE, add an explicit statistics update to the same job. Otherwise a bad plan can survive maintenance.

**Finding:** After REORGANIZE, the statistics were not updated and the query kept the bad plan: an estimate of 1 row, 1,000,000 key lookups and 1,850 ms. After REBUILD, the statistics were refreshed with a full scan and the query ran in 261 ms (7.1× faster).

## Files in this folder

- `case-4-2.sql`: the case script as run in the benchmark
- `00-server-config.sql`, `01-results-db.sql`, `02-bench-db.sql`, `03-harness.sql`, `04-baseline-backup.sql`, `restore-baseline.sql`: setup scripts shared by all cases. They contain the server settings, the results database, the benchmark database and generator, the measurement procedures, and the baseline backup and restore
- `plans/`: actual execution plans captured for this case (.sqlplan)
- `results-compare_ab.csv`: rows for case 4.2 from the final benchmark results
- `results-extra_metrics.csv`: rows for case 4.2 from the final benchmark results
- `findings-excerpt.md`: the findings for case 4.2
