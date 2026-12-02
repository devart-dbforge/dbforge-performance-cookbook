# Case 1.4: Can SQL Server use an index for LIKE searches?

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
| Table | `production.big_products`, 2,000,000 rows | `production.big_products`, 2,000,000 rows |
| Indexes | Clustered primary key on `product_id` only | Clustered primary key and a nonclustered index on `name` |
| Change for B | – | `CREATE INDEX ix_big_products_name ON production.big_products (name);` |

**Workload (prefix search)**

```sql
DECLARE @id int, @n varchar(100);
SELECT @id = product_id, @n = name FROM production.big_products WHERE name LIKE 'Gravel-00012%';
```

Returns 10 rows.

**Workload (leading wildcard)**

```sql
DECLARE @id int, @n varchar(100);
SELECT @id = product_id, @n = name FROM production.big_products WHERE name LIKE '%-00012%';
```

Returns 100 rows.

**Method:** cold and warm, 5 runs each, median with min–max in brackets.

**Result**

| Metric | A: Prefix, no index | B: Prefix, index | A: Leading %, no index | B: Leading %, index |
| --- | --- | --- | --- | --- |
| Duration, warm (ms) | 245.5 (241.1–249.4) | 0.030 (0.028–0.052) | 229.6 (227.3–240.2) | 185.5 (182.9–190.1) |
| Duration, cold (ms) | 413.1 | 1.05 | 424.7 | 228.0 |
| Logical reads | 34,541 | 3 | 34,541 | 6,837 |
| Plan operator | Clustered Index Scan | Index Seek | Clustered Index Scan | Index Scan |

Change (B vs A), warm: prefix 8,182× faster; leading % 19% faster.

**Decision rule:**
- A fixed-prefix LIKE pattern allows an index seek.
- A leading-wildcard pattern generally requires a scan, although scanning a narrower index may still improve performance.

**Finding:** A prefix LIKE search over 2 million products ran 8,182× faster with an index on `name` (245 ms vs 0.030 ms warm; 3 logical reads instead of 34,541). The same index made a leading-wildcard search only 19% faster (230 ms vs 186 ms warm), because the index can only be scanned. It reads 5× fewer pages than the table, but every row still has to be tested.

## Files in this folder

- `case-1-4.sql`: the case script as run in the benchmark
- `00-server-config.sql`, `01-results-db.sql`, `02-bench-db.sql`, `03-harness.sql`, `04-baseline-backup.sql`, `restore-baseline.sql`: setup scripts shared by all cases. They contain the server settings, the results database, the benchmark database and generator, the measurement procedures, and the baseline backup and restore
- `plans/`: actual execution plans captured for this case (.sqlplan)
- `results-compare_ab.csv`: rows for case 1.4 from the final benchmark results
- `results-index_state.csv`: rows for case 1.4 from the final benchmark results
- `findings-excerpt.md`: the findings for case 1.4
