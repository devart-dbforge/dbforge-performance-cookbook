# Case 1.3: Does a date-range query need its own index?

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
DECLARE @id int, @d datetime2(0);
SELECT @id = order_id, @d = order_date
FROM sales.big_orders
WHERE order_date >= '2025-03-01' AND order_date < '2025-03-08';
```

Returns 31,875 rows (0.6%).

**Method:** cold and warm, 5 runs each, median with min–max in brackets.

**Result**

| Metric | A: No index | B: Index on `order_date` | Change (B vs A) |
| --- | --- | --- | --- |
| Duration, cold (ms) | 465.2 (462.1–477.8) | 7.15 (7.08–7.44) | 65× faster |
| Duration, warm (ms) | 119.7 (118.6–122.3) | 5.36 (5.29–5.55) | 22× faster |
| CPU, warm (ms) | 471.8 | 5.36 | 88× less |
| Logical reads | 84,004 | 68 | 1,235× fewer |
| Physical reads, cold | 83,470 | 95 | 879× fewer |
| Index size (MB) | – | 77.2 | +77.2 MB |

**Decision rule:** the index is worth it when range queries on the column run regularly and return well under the share of rows at which a scan becomes cheaper.

**Finding:** A one-week range over 5 million orders read 84,004 pages with a full clustered scan and 68 pages with a range seek on `order_date`. That is 1,235× fewer reads and a 65× shorter cold-cache duration (465 ms vs 7.1 ms). The index costs 77.2 MB.

## Files in this folder

- `case-1-3.sql`: the case script as run in the benchmark
- `00-server-config.sql`, `01-results-db.sql`, `02-bench-db.sql`, `03-harness.sql`, `04-baseline-backup.sql`, `restore-baseline.sql`: setup scripts shared by all cases. They contain the server settings, the results database, the benchmark database and generator, the measurement procedures, and the baseline backup and restore
- `plans/`: actual execution plans captured for this case (.sqlplan)
- `results-compare_ab.csv`: rows for case 1.3 from the final benchmark results
- `results-index_state.csv`: rows for case 1.3 from the final benchmark results
- `findings-excerpt.md`: the findings for case 1.3
