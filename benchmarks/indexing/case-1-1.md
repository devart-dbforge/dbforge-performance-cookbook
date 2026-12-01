# Case 1.1: How much does a missing index on a search column cost?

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
| Table | `person.big_person`, 2,000,000 rows | `person.big_person`, 2,000,000 rows |
| Indexes | Clustered primary key only | Clustered primary key and a nonclustered index on `last_name` |
| Change for B | – | `CREATE INDEX ix_big_person_last_name ON person.big_person (last_name);` |

**Workload**

```sql
DECLARE @id int, @fn varchar(50), @ln varchar(50);
SELECT @id = person_id, @fn = first_name, @ln = last_name
FROM person.big_person
WHERE last_name = 'Surname1234';
```

Returns 100 of 2,000,000 rows (0.005%).

**Method:** cold and warm, 5 runs each, median with min–max in brackets.

**Result**

| Metric | A: No index | B: Index on `last_name` | Change (B vs A) |
| --- | --- | --- | --- |
| Duration, cold (ms) | 504.9 (472.2–520.3) | 9.48 (8.05–10.24) | 53× faster |
| Duration, warm (ms) | 235.1 (232.1–239.9) | 0.515 (0.514–0.527) | 456× faster |
| CPU, warm (ms) | 235.0 | 0.515 | 456× less |
| Logical reads | 48,331 | 321 | 151× fewer |
| Index size (MB) | – | 49.2 | +49.2 MB |

**Decision rule:** the index is worth it when:
- the column is filtered by equality;
- the filter returns a small share of rows;
- the query runs more often than the table is bulk-loaded.

**Finding:** On a 2,000,000-row table, an equality search returning 0.005% of rows took 235 ms with a clustered index scan and 0.52 ms with an index seek on `last_name` (warm cache). That is 456× faster with 151× fewer logical reads. With a cold cache the gap was 53× (505 ms vs 9.5 ms). The index costs 49.2 MB.

## Files in this folder

- `case-1-1.sql`: the case script as run in the benchmark
- `00-server-config.sql`, `01-results-db.sql`, `02-bench-db.sql`, `03-harness.sql`, `04-baseline-backup.sql`, `restore-baseline.sql`: setup scripts shared by all cases. They contain the server settings, the results database, the benchmark database and generator, the measurement procedures, and the baseline backup and restore
- `plans/`: actual execution plans captured for this case (.sqlplan)
- `results-compare_ab.csv`: rows for case 1.1 from the final benchmark results
- `results-index_state.csv`: rows for case 1.1 from the final benchmark results
- `findings-excerpt.md`: the findings for case 1.1
