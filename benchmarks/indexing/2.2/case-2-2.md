# Case 2.2: How much do exact duplicate indexes cost?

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

|  | A: Exact duplicate | B: Single index |
| --- | --- | --- |
| Table | `person.big_person`, 2,000,000 rows | `person.big_person`, 2,000,000 rows |
| Indexes | Two identical nonclustered indexes on `last_name` (`ix_ln1`, `ix_ln2`) | One nonclustered index on `last_name` (`ix_ln1`) |
| Change for B | – | `DROP INDEX ix_ln2 ON person.big_person;` |

Creation of the duplicate: `CREATE INDEX ix_ln1 ON person.big_person (last_name);` and `CREATE INDEX ix_ln2 ON person.big_person (last_name);`

**Workload**

```sql
DELETE FROM person.big_person WHERE person_id BETWEEN 1000001 AND 1100000;
```

Restore after each run (not measured):

```sql
INSERT INTO person.big_person (person_id, first_name, last_name, email, city, note)
SELECT person_id, first_name, last_name, email, city, note
FROM bench.gen_person(1000001, 1100000);
EXEC bench.wait_ghosts_table @table = N'person.big_person';
```

**Method:** warm cache, 5 runs, median with min–max in brackets.

**Result**

| Metric | A: Exact duplicate | B: Single index | Change (B vs A) |
| --- | --- | --- | --- |
| DELETE duration (ms) | 1,261.0 (1,222.3–1,298.3) | 655.6 (617.8–711.5) | −48% |
| CPU (ms) | 1,260.5 | 655.3 | −48% |
| Logical reads | 880,993 | 358,340 | −59% |
| Log volume (MB) | 51.4 | 41.3 | −20% |
| Index space (MB) | 98.4 | 49.2 | −49.2 MB |

**Decision rule:**
- An exact duplicate generally provides no additional read benefit. 
- Check for dependencies, such as index hints or forced plans, before dropping it.

**Finding:** SQL Server accepted two identical indexes on `last_name` without a warning. The duplicate added 49.2 MB of space and made a 100,000-row DELETE 92% slower (1,261 ms vs 656 ms) with 25% more log (51.4 MB vs 41.3 MB).

## Files in this folder

- `case-2-2.sql`: the case script as run in the benchmark
- `00-server-config.sql`, `01-results-db.sql`, `02-bench-db.sql`, `03-harness.sql`, `04-baseline-backup.sql`, `restore-baseline.sql`: setup scripts shared by all cases. They contain the server settings, the results database, the benchmark database and generator, the measurement procedures, and the baseline backup and restore
- `plans/`: actual execution plans captured for this case (.sqlplan)
- `results-compare_ab.csv`: rows for case 2.2 from the final benchmark results
- `results-index_state.csv`: rows for case 2.2 from the final benchmark results
- `results-extra_metrics.csv`: rows for case 2.2 from the final benchmark results
- `findings-excerpt.md`: the findings for case 2.2
