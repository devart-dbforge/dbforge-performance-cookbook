# Case 6.4: Is columnstore only for data warehouses?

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

|  | A: Rowstore | B: Rowstore + columnstore |
| --- | --- | --- |
| Table | `sales.big_orders`, 5,000,000 rows | Same table |
| Indexes | Clustered primary key only | Clustered primary key and a nonclustered columnstore index |
| Change for B | – | `CREATE NONCLUSTERED COLUMNSTORE INDEX ncci_big_orders ON sales.big_orders (order_status, total_amount);` |
| Index size (MB) | – | 30.4 (6 row groups, 5,000,000 rows) |

**Workload**

```sql
DECLARE @s char(1), @t decimal(38, 2), @c bigint;
SELECT @s = order_status, @t = SUM(total_amount), @c = COUNT_BIG(*)
FROM sales.big_orders
GROUP BY order_status;
```

Returns 4 groups.

**Method:** cold and warm, 5 runs each, median with min–max in brackets.

**Result**

| Metric | A: Rowstore | B: Nonclustered columnstore | Change (B vs A) |
| --- | --- | --- | --- |
| Duration, cold (ms) | 531.4 (479.9–543.8) | 52.9 (52.4–56.0) | −90% (10× faster) |
| Duration, warm (ms) | 158.3 (156.1–159.7) | 8.38 (7.64–12.16) | −95% (18.9× faster) |
| CPU, warm (ms) | 617.9 | 8.37 | −99% (74× less) |
| Logical reads, warm | 84,004 | 4,021 | −95% (21× fewer) |
| Execution mode | Batch (batch mode on rowstore, parallel) | Batch (serial) | – |
| Index size (MB) | – | 30.4 | +30.4 MB |

**Decision rule:** add a nonclustered columnstore to an OLTP table when reporting aggregates over many rows run regularly against it and the write rate allows the delta store to keep up.

**Finding:** On a 5-million-row OLTP table, an aggregate by status ran 18.9× faster with a nonclustered columnstore index (8.4 ms vs 158 ms warm; 10× cold) at 30.4 MB of extra space. A already ran in batch mode on rowstore with a parallel plan, so the gain comes from reading two compressed columns instead of the whole row. The write cost of the columnstore is not measured in this case.

## Files in this folder

- `case-6-4.sql`: the case script as run in the benchmark
- `00-server-config.sql`, `01-results-db.sql`, `02-bench-db.sql`, `03-harness.sql`, `04-baseline-backup.sql`, `restore-baseline.sql`: setup scripts shared by all cases. They contain the server settings, the results database, the benchmark database and generator, the measurement procedures, and the baseline backup and restore
- `plans/`: actual execution plans captured for this case (.sqlplan)
- `results-compare_ab.csv`: rows for case 6.4 from the final benchmark results
- `results-index_state.csv`: rows for case 6.4 from the final benchmark results
- `results-extra_metrics.csv`: rows for case 6.4 from the final benchmark results
- `findings-excerpt.md`: the findings for case 6.4
