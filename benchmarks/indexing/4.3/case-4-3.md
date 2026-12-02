# Case 4.3: What does REORGANIZE actually give you?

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

|  | A: Fragmented | B: After REORGANIZE |
| --- | --- | --- |
| Table | `person.big_person_frag`, 2,000,000 rows | Same table, built as in A |
| Index state | 99.3% fragmentation, 69.0% density, 20,666 pages, depth 4 | 1.1% fragmentation, 99.5% density, 14,525 pages, depth 4 |
| Build | `EXEC bench.build_person_frag;` (procedure in Group 3) | Same build, then the operation below |
| Operation | – | `ALTER INDEX ix_big_person_frag_email ON person.big_person_frag REORGANIZE;` |

**Workload (effect: range scan)**

```sql
DECLARE @id int, @em varchar(64);
SELECT @id = person_id, @em = email
FROM person.big_person_frag
WHERE email >= 'A0' AND email < 'A8';
```

**Workload (cost: the REORGANIZE itself)**

```sql
ALTER INDEX ix_big_person_frag_email ON person.big_person_frag REORGANIZE;
```

Run 5 times, each on a freshly built fragmented table.

**Method:** range scan cold and warm, 5 runs each. REORGANIZE, 5 runs. Median with min–max in brackets.

**Result**

| Metric | A: Fragmented | B: After REORGANIZE | Change (B vs A) |
| --- | --- | --- | --- |
| Range scan, cold (ms) | 48.2 (43.5–50.0) | 18.1 (16.7–20.9) | −62% (2.7× faster) |
| Range scan, warm (ms) | 11.36 (11.06–11.87) | 11.24 (10.76–12.61) | −1% (no difference) |
| Range scan logical reads | 646 | 465 | −28% |
| REORGANIZE duration (s) | – | 12.70 (12.34–13.60) | – |
| REORGANIZE CPU (s) | – | 8.37 | – |
| REORGANIZE log (MB) | – | 437.4 | – |

**Decision rule:**
- Use REORGANIZE when you need an online, interruptible operation and the index is only moderately fragmented.
- Before making it the default, compare its time and log volume with REBUILD (Case 4.4).

**Finding:** REORGANIZE took the index from 99.3% fragmentation and 69% density to 1.1% and 99.5%, and made the cold range scan 2.7× faster (48.2 ms → 18.1 ms). The warm range scan did not change measurably. On a 2-million-row index the operation took 12.7 s and wrote 437 MB of log. Unlike REBUILD, it compacted the leaf level but left the index one level deeper (4 levels).

## Files in this folder

- `case-4-3.sql`: the case script as run in the benchmark
- `00-server-config.sql`, `01-results-db.sql`, `02-bench-db.sql`, `03-harness.sql`, `04-baseline-backup.sql`, `restore-baseline.sql`: setup scripts shared by all cases. They contain the server settings, the results database, the benchmark database and generator, the measurement procedures, and the baseline backup and restore
- `plans/`: actual execution plans captured for this case (.sqlplan)
- `results-compare_ab.csv`: rows for case 4.3 from the final benchmark results
- `results-index_state.csv`: rows for case 4.3 from the final benchmark results
- `findings-excerpt.md`: the findings for case 4.3
