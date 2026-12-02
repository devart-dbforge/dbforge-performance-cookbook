# Case 2.3: How much do extra indexes slow down UPDATE?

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

|  | A: Column not indexed | B: Column in three indexes |
| --- | --- | --- |
| Table | `sales.big_orders`, 5,000,000 rows | `sales.big_orders`, 5,000,000 rows |
| Indexes | Clustered primary key only; no index contains `order_status` | Clustered primary key plus three indexes that contain `order_status` (207.7 MB in total) |
| Change for B | – | `CREATE INDEX ix_s1 ON sales.big_orders (order_status);`<br>`CREATE INDEX ix_s2 ON sales.big_orders (order_status, order_date);`<br>`CREATE INDEX ix_s3 ON sales.big_orders (customer_id) INCLUDE (order_status);` |

**Workload**

```sql
UPDATE sales.big_orders
SET order_status = CASE order_status WHEN 'C' THEN 'S' ELSE 'C' END
WHERE order_id BETWEEN 1000001 AND 1100000;
```

Cleanup after each run (not measured), restores the values from the generator:

```sql
UPDATE o
SET o.order_status = g.order_status
FROM sales.big_orders AS o
JOIN bench.gen_orders(1000001, 1100000) AS g ON g.order_id = o.order_id;
```

**Method:** warm cache, 5 runs, median with min–max in brackets.

**Result**

| Metric | A: Column not indexed | B: Column in three indexes | Change (B vs A) |
| --- | --- | --- | --- |
| Duration (ms) | 118 (115–119) | 6,021.8 (5,848.9–6,389.3) | +5,003% (51× longer) |
| CPU (ms) | 118 | 6,018.4 | 51× |
| Logical reads | 1,674 | 2,473,061 | 1,477× |
| Log volume (MB) | 10.3 | 68.2 | +565% (6.7×) |
| Rows per second | 847,500 | 16,600 | −98% |
| Extra index space (MB) | 0 | 207.7 | +207.7 MB |

**Decision rule:**
- Every index that contains an updated column is updated too, as a delete plus an insert of the index row.
- Keep frequently updated columns out of index keys and INCLUDE lists unless a query needs them there.

**Finding:** Updating one column in 100,000 rows wrote 10.3 MB of log when the column was in no index and 68.2 MB when it was in three. That is 6.7× more log, and the duration was 51× longer (118 ms vs 6,022 ms).

## Files in this folder

- `case-2-3.sql`: the case script as run in the benchmark
- `00-server-config.sql`, `01-results-db.sql`, `02-bench-db.sql`, `03-harness.sql`, `04-baseline-backup.sql`, `restore-baseline.sql`: setup scripts shared by all cases. They contain the server settings, the results database, the benchmark database and generator, the measurement procedures, and the baseline backup and restore
- `plans/`: actual execution plans captured for this case (.sqlplan)
- `results-compare_ab.csv`: rows for case 2.3 from the final benchmark results
- `results-index_state.csv`: rows for case 2.3 from the final benchmark results
- `findings-excerpt.md`: the findings for case 2.3
