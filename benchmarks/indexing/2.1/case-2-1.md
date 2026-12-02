# Case 2.1: What does an unused index cost on INSERT?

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

|  | A: No nonclustered indexes | B: 10 unused nonclustered indexes |
| --- | --- | --- |
| Table | `sales.big_orders`, 5,000,000 rows | `sales.big_orders`, 5,000,000 rows |
| Indexes | Clustered primary key only | Clustered primary key and ten nonclustered indexes that are not used by read queries in the tested workload (893.4 MB in total) |
| Change for B | – | `CREATE INDEX ix_u01 ON sales.big_orders (customer_id);`<br>`CREATE INDEX ix_u02 ON sales.big_orders (order_date);`<br>`CREATE INDEX ix_u03 ON sales.big_orders (order_status);`<br>`CREATE INDEX ix_u04 ON sales.big_orders (total_amount);`<br>`CREATE INDEX ix_u05 ON sales.big_orders (customer_id, order_date);`<br>`CREATE INDEX ix_u06 ON sales.big_orders (order_date, total_amount);`<br>`CREATE INDEX ix_u07 ON sales.big_orders (order_status, order_date);`<br>`CREATE INDEX ix_u08 ON sales.big_orders (total_amount, customer_id);`<br>`CREATE INDEX ix_u09 ON sales.big_orders (customer_id) INCLUDE (total_amount);`<br>`CREATE INDEX ix_u10 ON sales.big_orders (order_date) INCLUDE (order_status);` |

**Workload**

```sql
INSERT INTO sales.big_orders (order_id, customer_id, order_date, order_status, total_amount, note)
SELECT order_id, customer_id, order_date, order_status, total_amount, note
FROM bench.gen_orders(5000001, 5100000);
```

Cleanup after each run (not measured):

```sql
DELETE FROM sales.big_orders WHERE order_id > 5000000;
EXEC bench.wait_ghosts_table @table = N'sales.big_orders';
```

**Method:** warm cache, 11 runs (the INSERT is bimodal), median with min–max in brackets.

**Result**

| Metric | A: No nonclustered indexes | B: 10 unused indexes | Change (B vs A) |
| --- | --- | --- | --- |
| Duration (ms) | 293.6 (287.0–325.6) | 4,941.9 (4,453.5–5,919.8) | +1,583% (16.8× longer) |
| CPU (ms) | 276.3 | 4,996.9 | 18.1× |
| Rows per second | 340,600 | 20,200 | −94% |
| Logical reads | 49,806 | 3,283,972 | 66× |
| Log volume (MB) | 23.9 | 126.9 | +103 MB (5.3×) |
| Index space (MB) | 0 | 893.4 | +893.4 MB |

**Decision rule:**
- Drop or disable an index when its maintenance cost (write frequency × per-write overhead) exceeds its read benefit over a full business cycle.
- Zero reads in usage statistics is a signal, not proof.

**Finding:** Inserting 100,000 rows into a 5-million-row table took 294 ms with no nonclustered indexes and 4,942 ms with 10 unused ones. That is 16.8× longer: throughput fell from 340,600 to 20,200 rows per second (−94%), and the INSERT wrote 5.3× more log (127 MB instead of 24 MB).

## Files in this folder

- `case-2-1.sql`: the case script as run in the benchmark
- `00-server-config.sql`, `01-results-db.sql`, `02-bench-db.sql`, `03-harness.sql`, `04-baseline-backup.sql`, `restore-baseline.sql`: setup scripts shared by all cases. They contain the server settings, the results database, the benchmark database and generator, the measurement procedures, and the baseline backup and restore
- `plans/`: actual execution plans captured for this case (.sqlplan)
- `results-compare_ab.csv`: rows for case 2.1 from the final benchmark results
- `results-index_state.csv`: rows for case 2.1 from the final benchmark results
- `findings-excerpt.md`: the findings for case 2.1
