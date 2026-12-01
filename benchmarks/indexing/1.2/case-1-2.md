# Case 1.2: Why is TOP 100 … ORDER BY slow without an index?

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

|  | A: No index | B: Nonclustered index |
| --- | --- | --- |
| Table | `sales.big_orders`, 5,000,000 rows | `sales.big_orders`, 5,000,000 rows |
| Indexes | Clustered primary key on `order_id` only | Clustered primary key and a nonclustered index on `order_date` |
| Change for B | – | `CREATE INDEX ix_big_orders_order_date ON sales.big_orders (order_date);` |

**Workload**

```sql
DECLARE @id int, @d datetime2(0), @t decimal(10, 2);
SELECT TOP (100) @id = order_id, @d = order_date, @t = total_amount
FROM sales.big_orders
ORDER BY order_date DESC, order_id DESC;
```

**Method:** cold and warm, 5 runs each, median with min–max in brackets. Memory grant is read from the captured actual plans.

**Result**

| Metric | A: No index | B: Index on `order_date` | Change (B vs A) |
| --- | --- | --- | --- |
| Duration, cold (ms) | 582.1 (565.3–590.8) | 16.7 (15.8–18.3) | 35× faster |
| Duration, warm (ms) | 337.9 (330.5–340.8) | 0.476 (0.452–0.525) | 710× faster |
| CPU, warm (ms) | 1,326.5 | 0.476 | 2,787× less |
| Logical reads | 84,004 | 321 | 262× fewer |
| Memory grant (KB) | 1,024 | 0 | −1,024 KB (−100%) |
| Index size (MB) | – | 77.2 | +77.2 MB |

**Decision rule:** the index is worth it when a "latest N" or "top N" query runs often. Without an index in the sort order, SQL Server reads and sorts every row to return the first 100.

**Finding:** Without an index on `order_date`, a TOP 100 query read all 5 million rows (84,004 pages) and needed a 1 MB memory grant for a Top N Sort. The sort operator used about 790 ms of CPU on top of the 739 ms spent scanning. With the index, the query read 321 pages and finished in 0.48 ms warm: 710× faster (35× with a cold cache).

## Files in this folder

- `case-1-2.sql`: the case script as run in the benchmark
- `00-server-config.sql`, `01-results-db.sql`, `02-bench-db.sql`, `03-harness.sql`, `04-baseline-backup.sql`, `restore-baseline.sql`: setup scripts shared by all cases. They contain the server settings, the results database, the benchmark database and generator, the measurement procedures, and the baseline backup and restore
- `plans/`: actual execution plans captured for this case (.sqlplan)
- `results-compare_ab.csv`: rows for case 1.2 from the final benchmark results
- `results-index_state.csv`: rows for case 1.2 from the final benchmark results
- `results-extra_metrics.csv`: rows for case 1.2 from the final benchmark results
- `findings-excerpt.md`: the findings for case 1.2
