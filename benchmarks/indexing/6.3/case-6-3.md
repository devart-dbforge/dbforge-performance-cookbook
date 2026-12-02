# Case 6.3: When does a filtered index beat a full index?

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

|  | A: Full index | B: Filtered index |
| --- | --- | --- |
| Table | `sales.big_orders`, 5,000,000 rows | Same table |
| Index | `ix_status (order_status) INCLUDE (order_date)` over all rows | Same index filtered to `WHERE order_status = 'X'` (1% of rows) |
| Change for B | – | `CREATE INDEX ix_status ON sales.big_orders (order_status) INCLUDE (order_date) WHERE order_status = 'X' WITH (DROP_EXISTING = ON);` |
| Index size (MB) | 82.1 | 0.83 |

Setup for A: `CREATE INDEX ix_status ON sales.big_orders (order_status) INCLUDE (order_date);`

**Workload (read)**

```sql
DECLARE @id int, @d datetime2(0);
SELECT @id = order_id, @d = order_date
FROM sales.big_orders
WHERE order_status = 'X';
```

Returns 50,000 rows.

**Workload (write)**

```sql
INSERT INTO sales.big_orders (order_id, customer_id, order_date, order_status, total_amount, note)
SELECT order_id, customer_id, order_date, order_status, total_amount, note
FROM bench.gen_orders(5000001, 5100000);
```

1% of the inserted rows have status `'X'`. Cleanup after the run (not measured):

```sql
DELETE FROM sales.big_orders WHERE order_id > 5000000; EXEC bench.wait_ghosts_table @table = N'sales.big_orders';
```

**Method:** read cold and warm, 5 runs each. Write warm. Median with min–max in brackets.

**Result**

| Metric | A: Full index | B: Filtered index | Change (B vs A) |
| --- | --- | --- | --- |
| Read duration, warm (ms) | 7.87 (7.60–8.57) | 7.68 (7.61–8.05) | −2.5% |
| Read duration, cold (ms) | 9.62 (9.47–9.87) | 9.11 (8.73–9.22) | −5.3% |
| Read logical reads | 111 | 108 | −2.7% |
| INSERT duration (ms) | 536.4 (515.9–557.6) | 313.3 (294.5–321.6) | −42% |
| INSERT log (MB) | 34.4 | 24.0 | −30% |
| Index size (MB) | 82.1 | 0.83 | −99% (99× smaller) |

**Parameter pitfall**, checked with the actual plans in state B:

| Query form | Filtered index used? |
| --- | --- |
| Literal `WHERE order_status = 'X'` | Yes: Index Seek |
| Local variable `WHERE order_status = @s` | No: Clustered Index Scan with an `UnmatchedIndexes` warning |
| Variable + `OPTION (RECOMPILE)`, query returns a result set | Yes: Index Seek |
| Variable + `OPTION (RECOMPILE)`, query assigns to variables (`SELECT @id = …`) | No: Clustered Index Scan with `UnmatchedIndexes`, although the plan was compiled for `'X'` |

**Decision rule:**
- A filtered index pays off on size and write cost when queries target a small, stable subset. Reads gain little over a full covering index.
- Queries must use a literal for the filtered value, or `OPTION (RECOMPILE)` in a statement that returns rows. With a parameter or variable, the filtered index is not used.
- Check the actual plan for the `UnmatchedIndexes` warning.

**Finding:** A filtered index on the 1% `'X'` status was 99× smaller than a full index (0.83 MB vs 82.1 MB) and made INSERT 42% cheaper with 30% less log. Read time for the same query changed by only 2.5% warm (7.87 ms vs 7.68 ms), with almost the same pages read (108 vs 111). With a variable instead of the literal, the filtered index was not used. `OPTION (RECOMPILE)` fixed that only for a statement that returns a result set, not for one that assigns to variables.

## Files in this folder

- `case-6-3.sql`: the case script as run in the benchmark
- `00-server-config.sql`, `01-results-db.sql`, `02-bench-db.sql`, `03-harness.sql`, `04-baseline-backup.sql`, `restore-baseline.sql`: setup scripts shared by all cases. They contain the server settings, the results database, the benchmark database and generator, the measurement procedures, and the baseline backup and restore
- `plans/`: actual execution plans captured for this case (.sqlplan)
- `results-compare_ab.csv`: rows for case 6.3 from the final benchmark results
- `results-index_state.csv`: rows for case 6.3 from the final benchmark results
- `results-extra_metrics.csv`: rows for case 6.3 from the final benchmark results
- `findings-excerpt.md`: the findings for case 6.3
