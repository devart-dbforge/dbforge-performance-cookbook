# Case 2.4: Should you drop a left-prefix duplicate index?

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

|  | A: Prefix duplicate | B: Composite index only |
| --- | --- | --- |
| Table | `sales.big_orders`, 5,000,000 rows | `sales.big_orders`, 5,000,000 rows |
| Indexes | `ix_d1 (order_date)` and `ix_d2 (order_date, order_status)` | `ix_d2 (order_date, order_status)` only, rebuilt before the B runs |
| Change for B | – | `DROP INDEX ix_d1 ON sales.big_orders;`<br>`ALTER INDEX ix_d2 ON sales.big_orders REBUILD;` |

**Workload (read)**

```sql
DECLARE @id int, @d datetime2(0);
SELECT @id = order_id, @d = order_date
FROM sales.big_orders
WHERE order_date >= '2025-03-01' AND order_date < '2025-03-08';
```

Returns 31,875 rows.

**Workload (write)**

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

**Method:** read cold and warm, 5 runs each. Write warm, 11 runs. Median with min–max in brackets.

**Result**

| Metric | A: Prefix duplicate | B: Composite only | Change (B vs A) |
| --- | --- | --- | --- |
| Read duration, warm (ms) | 5.40 (5.34–5.48) | 5.39 (5.33–5.90) | −0.3% |
| Read duration, cold (ms) | 7.00 (6.81–7.20) | 6.95 (6.67–7.39) | −0.8% |
| Read logical reads | 68 | 71 | +4.4% (+3 pages) |
| INSERT duration (ms) | 1,191.0 (1,106.0–1,527.9) | 637.9 (614.3–725.4) | −46% |
| INSERT log (MB) | 44.3 | 34.1 | −23% |
| Index space (MB) | 159.3 | 82.1 | −77.2 MB |

**Decision rule:**
- Drop the left-prefix index when the wider index serves the same seeks and the read difference stays within run-to-run noise.
- Keep it only if the wider index is much larger and the narrow one serves very frequent scans.

**Finding:** Removing the `(order_date)` index that duplicated the prefix of `(order_date, order_status)` changed read time by less than 1% and logical reads by 3 pages (68 → 71). The INSERT of 100,000 rows became 46% faster (1,191 ms → 638 ms) with 23% less log, and 77.2 MB of space was freed.

## Files in this folder

- `case-2-4.sql`: the case script as run in the benchmark
- `00-server-config.sql`, `01-results-db.sql`, `02-bench-db.sql`, `03-harness.sql`, `04-baseline-backup.sql`, `restore-baseline.sql`: setup scripts shared by all cases. They contain the server settings, the results database, the benchmark database and generator, the measurement procedures, and the baseline backup and restore
- `plans/`: actual execution plans captured for this case (.sqlplan)
- `results-compare_ab.csv`: rows for case 2.4 from the final benchmark results
- `results-index_state.csv`: rows for case 2.4 from the final benchmark results
- `findings-excerpt.md`: the findings for case 2.4
