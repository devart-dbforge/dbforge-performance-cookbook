# Case 4.1: How much do stale statistics cost?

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

|  | A: Stale statistics | B: Updated statistics |
| --- | --- | --- |
| Table | `sales.big_orders`, 6,000,000 rows (1,000,000 with `order_status = 'H'`) | Same table |
| Index | `ix_big_orders_status (order_status)` created `WITH (STATISTICS_NORECOMPUTE = ON)`; 1,000,000 rows inserted with `'H'`, so the histogram has no step for `'H'` | Same index |
| Change for B | – | `UPDATE STATISTICS sales.big_orders ix_big_orders_status WITH FULLSCAN;` |

Setup for both states:

```sql
CREATE INDEX ix_big_orders_status ON sales.big_orders (order_status) WITH (STATISTICS_NORECOMPUTE = ON);

INSERT INTO sales.big_orders (order_id, customer_id, order_date, order_status, total_amount, note)
SELECT order_id, customer_id, order_date, 'H', total_amount, note
FROM bench.gen_orders(5000001, 6000000);
```

**Workload**

```sql
DECLARE @id int, @d datetime2(0), @t decimal(10, 2);
SELECT @id = order_id, @d = order_date, @t = total_amount
FROM sales.big_orders
WHERE order_status = 'H'
OPTION (RECOMPILE);
```

Returns 1,000,000 of 6,000,000 rows.

**Method:** cold and warm, 5 runs each, median with min–max in brackets. The statistics update in B takes 1.97 s and is a one-time maintenance cost.

**Result**

| Metric | A: Stale statistics | B: Updated statistics | Change (B vs A) |
| --- | --- | --- | --- |
| Estimated rows | 1 | 1,000,000 | – |
| Actual rows | 1,000,000 | 1,000,000 | – |
| Plan | Index Seek + Key Lookup (nested loops) | Clustered Index Scan (parallel) | – |
| Duration, warm (ms) | 1,850 (1,814–1,853) | 238 (232–284) | −87% (A is 7.8× slower) |
| Duration, cold (ms) | 2,509 (2,506–2,554) | 670 (644–724) | −73% (A is 3.7× slower) |
| CPU, warm (ms) | 1,849 | 841 | −55% (A is 2.2× higher) |
| Logical reads | 3,001,403 | 101,014 | −97% (A is 30× higher) |
| UPDATE STATISTICS duration (s) | – | 1.97 | – |

**Decision rule:**
- Refresh statistics explicitly after bulk loads and after data changes that add new values or shift the distribution.
- The auto-update threshold may not trigger in time, and it can be switched off per statistic.

**Finding:** With stale statistics, SQL Server estimated 1 row for a value that matched 1,000,000 rows. It chose an index seek with 1,000,000 key lookups (3.0 million logical reads) and ran 7.8× slower warm (1,850 ms vs 238 ms) and 3.7× slower cold. `UPDATE STATISTICS … WITH FULLSCAN` took 1.97 s and fixed the plan.

## Files in this folder

- `case-4-1.sql`: the case script as run in the benchmark
- `00-server-config.sql`, `01-results-db.sql`, `02-bench-db.sql`, `03-harness.sql`, `04-baseline-backup.sql`, `restore-baseline.sql`: setup scripts shared by all cases. They contain the server settings, the results database, the benchmark database and generator, the measurement procedures, and the baseline backup and restore
- `plans/`: actual execution plans captured for this case (.sqlplan)
- `results-compare_ab.csv`: rows for case 4.1 from the final benchmark results
- `results-extra_metrics.csv`: rows for case 4.1 from the final benchmark results
- `findings-excerpt.md`: the findings for case 4.1
