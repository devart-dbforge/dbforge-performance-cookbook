# Case 3.4: Does fragmentation matter on a cold-cache full scan?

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
| Index state | 99.3% fragmentation, 20,666 pages | 0.0% fragmentation, 14,390 pages |
| Change for B | – | `ALTER INDEX ix_big_person_frag_email ON person.big_person_frag REBUILD;` |

**Workload**

```sql
DECLARE @c bigint;
SELECT @c = COUNT_BIG(*) FROM person.big_person_frag WITH (INDEX(ix_big_person_frag_email));
```

**Method:** cold cache only, 5 runs, median with min–max in brackets.

**Result**

| Metric | A: Fragmented | B: Rebuilt | Change (B vs A) |
| --- | --- | --- | --- |
| Duration, cold (ms) | 340.5 (331.2–343.7) | 242.9 (237.1–249.3) | −29% (A is 1.40× slower) |
| Logical reads | 20,921 | 14,503 | −31% (A is 1.44× higher) |
| Physical reads, cold | 21,046 | 14,518 | −31% (A is 1.45× higher) |
| Pages in the index | 20,666 | 14,390 | −30% (A is 1.44× larger) |

**Decision rule:**
- On SSD, the cost of fragmentation on full scans comes from extra pages, not from out-of-order reads.
- Monitor page count and density for scan-heavy indexes.

**Finding:** On virtual SSD storage, a cold full scan of the fragmented index took 340.5 ms against 242.9 ms after a rebuild (+40%). The page count was 44% higher, which largely explains the difference in execution time: time per page read was the same in both states (16.3 µs vs 16.7 µs). Out-of-order pages added no measurable cost.

## Files in this folder

- `case-3-4.sql`: the case script as run in the benchmark
- `00-server-config.sql`, `01-results-db.sql`, `02-bench-db.sql`, `03-harness.sql`, `04-baseline-backup.sql`, `restore-baseline.sql`: setup scripts shared by all cases. They contain the server settings, the results database, the benchmark database and generator, the measurement procedures, and the baseline backup and restore
- `plans/`: actual execution plans captured for this case (.sqlplan)
- `results-compare_ab.csv`: rows for case 3.4 from the final benchmark results
- `results-index_state.csv`: rows for case 3.4 from the final benchmark results
- `findings-excerpt.md`: the findings for case 3.4
