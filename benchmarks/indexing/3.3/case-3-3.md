# Case 3.3: Does index fragmentation slow down singleton lookups?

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

|  | A: Fragmented | B: Rebuilt |
| --- | --- | --- |
| Table | `person.big_person_frag`, 2,000,000 rows | `person.big_person_frag`, 2,000,000 rows |
| Index state | 99.3% fragmentation, 69.0% density, 20,666 pages, depth 4 | 0.0% fragmentation, 99.6% density, 14,390 pages, depth 3 |
| Change for B | – | `ALTER INDEX ix_big_person_frag_email ON person.big_person_frag REBUILD;` |

**Workload**

The `email` value is the one returned by the generator for `person_id` 777,777:

```sql
DECLARE @e varchar(64) = (SELECT email FROM bench.gen_person(777777, 777777));
-- the statement run is built from @e:
DECLARE @id int, @em varchar(64);
SELECT @id = person_id, @em = email
FROM person.big_person_frag
WHERE email = '<value of @e>';
```

**Method:** cold and warm, 5 runs each, median with min–max in brackets.

**Result**

| Metric | A: Fragmented | B: Rebuilt | Change (B vs A) |
| --- | --- | --- | --- |
| Duration, warm (ms) | 0.026 (0.024–0.050) | 0.027 (0.021–0.049) | within noise |
| Duration, cold (ms) | 0.68 (0.63–0.86) | 1.08 (0.92–1.22) | within noise |
| Logical reads | 4 | 3 | −1 (one index level) |
| Index depth | 4 | 3 | −1 |

**Decision rule:**
- Fragmentation does not affect single-row seeks.
- If a workload is mostly point lookups, fragmentation alone is not a reason to rebuild.

**Finding:** A singleton seek on an index with 99.3% fragmentation took 0.026 ms; after a rebuild it took 0.027 ms. The difference is within the run-to-run spread. The seek read one page per index level: 4 pages on the fragmented index, which is one level deeper, and 3 after the rebuild.

## Files in this folder

- `case-3-3.sql`: the case script as run in the benchmark
- `00-server-config.sql`, `01-results-db.sql`, `02-bench-db.sql`, `03-harness.sql`, `04-baseline-backup.sql`, `restore-baseline.sql`: setup scripts shared by all cases. They contain the server settings, the results database, the benchmark database and generator, the measurement procedures, and the baseline backup and restore
- `plans/`: actual execution plans captured for this case (.sqlplan)
- `results-compare_ab.csv`: rows for case 3.3 from the final benchmark results
- `results-index_state.csv`: rows for case 3.3 from the final benchmark results
- `findings-excerpt.md`: the findings for case 3.3
