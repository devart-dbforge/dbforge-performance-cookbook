# Case 6.1: Are INCLUDE columns free?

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

|  | A: Key only | B: With INCLUDE |
| --- | --- | --- |
| Table | `sales.big_orders`, 5,000,000 rows | Same table |
| Index | `ix_cov (order_date)` | `ix_cov (order_date) INCLUDE (order_status, total_amount)` |
| Change for B | – | `CREATE INDEX ix_cov ON sales.big_orders (order_date) INCLUDE (order_status, total_amount) WITH (DROP_EXISTING = ON);` |
| Index size (MB) | 77.2 | 125.6 |

Setup for A: `CREATE INDEX ix_cov ON sales.big_orders (order_date);`

**Workload (read)**

```sql
DECLARE @id int, @d datetime2(0), @s char(1), @t decimal(10, 2);
SELECT @id = order_id, @d = order_date, @s = order_status, @t = total_amount
FROM sales.big_orders
WHERE order_date >= '2024-06-01' AND order_date < '2024-06-02';
```

Returns 4,553 rows.

**Workload (write)**

```sql
UPDATE sales.big_orders SET total_amount = total_amount + 1 WHERE order_id BETWEEN 1000001 AND 1100000;
```

Cleanup after the run (not measured):

```sql
UPDATE sales.big_orders SET total_amount = total_amount - 1 WHERE order_id BETWEEN 1000001 AND 1100000;
```

**Method:** read: 5 runs each with cold and warm caches. Write: warm cache. Median with min–max in brackets.

**Result**

| Metric | A: Key only | B: With INCLUDE | Change (B vs A) |
| --- | --- | --- | --- |
| Read duration, cold (ms) | 30.3 (27.8–31.6) | 2.32 (2.24–3.06) | −92% (13× faster) |
| Read duration, warm (ms) | 13.63 (12.79–13.78) | 1.046 (1.011–1.056) | −92% (13× faster) |
| Read logical reads | 14,527 | 19 | −99.9% (765× fewer) |
| Read plan | Index Seek + 4,553 Key Lookups | Index Seek | Key lookups removed |
| UPDATE duration (ms) | 109 (107–111) | 2,556.0 (2,499.7–2,681.5) | +2,245% (23×) |
| UPDATE log (MB) | 10.3 | 31.3 | +206% |
| Index size (MB) | 77.2 | 125.6 | +63% |

**Decision rule:**
- INCLUDE pays off when (read saving per execution × read frequency) > (extra write cost per update × update frequency).
- The break-even point in this test is about 195 reads per 100,000-row UPDATE (warm cache), or 88 with a cold cache. That is roughly one read for every 500 updated rows.

**Finding:** Adding two INCLUDE columns removed 4,553 key lookups and cut reads 765-fold: 13× faster, 13.6 ms → 1.05 ms warm. It made an UPDATE of an included column 23× slower (109 ms → 2,556 ms) with 206% more log, and the index grew by 63%. Each read execution saves approximately 12.6 ms; the write cost is 2,447 ms per 100,000 updated rows. The index pays off above about 195 reads per 100,000-row update.

## Files in this folder

- `case-6-1.sql`: the case script as run in the benchmark
- `00-server-config.sql`, `01-results-db.sql`, `02-bench-db.sql`, `03-harness.sql`, `04-baseline-backup.sql`, `restore-baseline.sql`: setup scripts shared by all cases. They contain the server settings, the results database, the benchmark database and generator, the measurement procedures, and the baseline backup and restore
- `plans/`: actual execution plans captured for this case (.sqlplan)
- `results-compare_ab.csv`: rows for case 6.1 from the final benchmark results
- `results-index_state.csv`: rows for case 6.1 from the final benchmark results
- `findings-excerpt.md`: the findings for case 6.1
