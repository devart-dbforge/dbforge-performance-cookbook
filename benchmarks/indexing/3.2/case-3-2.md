# Case 3.2: Fragmentation or page density: which one should you monitor?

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

## Group 3 – Fragmentation and page density

All cases in this group use the table built by the procedure below. Its nonclustered index on `email` is fragmented by a load in random key order.

```sql
CREATE OR ALTER PROCEDURE bench.build_person_frag
AS
BEGIN
    SET NOCOUNT ON;
    DROP TABLE IF EXISTS person.big_person_frag;
    CREATE TABLE person.big_person_frag
    (
        person_id  int          NOT NULL CONSTRAINT pk_big_person_frag PRIMARY KEY CLUSTERED,
        first_name varchar(50)  NOT NULL,
        last_name  varchar(50)  NOT NULL,
        email      varchar(64)  NOT NULL,
        city       varchar(50)  NOT NULL,
        note       char(100)    NOT NULL
    );
    CREATE INDEX ix_big_person_frag_email ON person.big_person_frag (email);
    DECLARE @from bigint = 1;
    WHILE @from <= 2000000
    BEGIN
        INSERT INTO person.big_person_frag (person_id, first_name, last_name, email, city, note)
        SELECT person_id, first_name, last_name, email, city, note
        FROM bench.gen_person(@from, @from + 9999);
        SET @from += 10000;
        IF @from % 200000 = 1
            BACKUP LOG IndexHealthBench TO DISK = N'NUL';
    END;
END;
```

Index states, from `sys.dm_db_index_physical_stats`:

| State | Fragmentation | Page density | Leaf pages | Depth |
| --- | --- | --- | --- | --- |
| Fragmented (after the load) | 99.3% | 69.0% | 20,666 | 4 |
| Rebuilt | 0.0% | 99.6% | 14,390 | 3 |
| Half empty (rebuilt, then every second row deleted) | 0.0% | 50.0% | 14,390 | 3 |
| Rebuilt after the delete | 0.0% | 99.6% | 7,196 | 3 |

**Setup**

|  | A: 50% density | B: 100% density |
| --- | --- | --- |
| Table | `person.big_person_frag`, 2,000,000 rows before the delete, 1,000,000 after | Same table |
| Index state | 0.0% fragmentation, 50.0% density, 14,390 pages | 0.0% fragmentation, 99.6% density, 7,196 pages |
| Setup for A | Rebuild, then `DELETE FROM person.big_person_frag WHERE person_id % 2 = 0;`, then ghost cleanup | Same as A |
| Change for B | – | `ALTER INDEX ix_big_person_frag_email ON person.big_person_frag REBUILD;` after the same delete |

**Workload (range)**

```sql
DECLARE @id int, @em varchar(64);
SELECT @id = person_id, @em = email
FROM person.big_person_frag
WHERE email >= 'A0' AND email < 'A8';
```

Returns 31,334 rows after the delete.

**Workload (full)**

```sql
DECLARE @c bigint;
SELECT @c = COUNT_BIG(*) FROM person.big_person_frag WITH (INDEX(ix_big_person_frag_email));
```

**Method:** range cold and warm, full cold, 5 runs each, median with min–max in brackets.

**Result**

| Metric | A: 50% density | B: 100% density | Change (B vs A) |
| --- | --- | --- | --- |
| Fragmentation (%) | 0.0 | 0.0 | – |
| Range scan, cold (ms) | 9.15 (8.80–9.53) | 7.74 (7.54–8.20) | −15% (A is 18% slower) |
| Range scan, warm (ms) | 5.98 (5.91–6.15) | 5.26 (5.25–5.74) | −12% (A is 14% slower) |
| Range scan logical reads | 455 | 231 | −49% (A is 1.97× higher) |
| Buffer pool pages after range scan | 473 | 249 | −47% (A is 1.90× higher) |
| Full scan, cold (ms) | 168.8 (166.6–174.1) | 123.4 (115.4–127.0) | −27% (A is 37% slower) |
| Full scan logical reads | 14,503 | 7,254 | −50% (A is 2.00× higher) |
| Index pages | 14,390 | 7,196 | −50% (A is 2.00× larger) |

**Decision rule:**
- Include `avg_page_space_used_in_percent` in monitoring. Fragmentation thresholds alone miss indexes that are in order but half empty.
- Do not expect a rebuild for density alone to give the large cold-cache gains of Case 3.1. Those come from fragmentation.

**Finding:** An index that fragmentation reports as healthy (0.0%) but at 50% page density needed 1.97× more logical reads for the same range scan. It ran 14% slower warm and 18% slower cold than after a rebuild. A full scan read twice the pages and was 37% slower.

## Files in this folder

- `case-3-2.sql`: the case script as run in the benchmark
- `00-server-config.sql`, `01-results-db.sql`, `02-bench-db.sql`, `03-harness.sql`, `04-baseline-backup.sql`, `restore-baseline.sql`: setup scripts shared by all cases. They contain the server settings, the results database, the benchmark database and generator, the measurement procedures, and the baseline backup and restore
- `plans/`: actual execution plans captured for this case (.sqlplan)
- `results-compare_ab.csv`: rows for case 3.2 from the final benchmark results
- `results-index_state.csv`: rows for case 3.2 from the final benchmark results
- `results-extra_metrics.csv`: rows for case 3.2 from the final benchmark results
- `findings-excerpt.md`: the findings for case 3.2
