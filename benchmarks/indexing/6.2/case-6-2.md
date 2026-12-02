# Case 6.2: IDENTITY or GUID as a clustered key?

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

|  | A: IDENTITY key | B: Random GUID key |
| --- | --- | --- |
| Table | `sales.k_identity`: `id int IDENTITY(1,1)`, clustered primary key | `sales.k_guid`: `id uniqueidentifier`, clustered primary key |
| Key values | Assigned by IDENTITY | `CAST(HASHBYTES('MD5', CAST(order_id AS varchar(20))) AS uniqueidentifier)`: random order, identical for every reader |
| Other columns | `customer_id`, `order_date`, `total_amount`, `note` | Same |

**Workload**

```sql
-- Setup before every run:
TRUNCATE TABLE sales.k_identity;   -- variant A
TRUNCATE TABLE sales.k_guid;       -- variant B

-- Measured:
EXEC bench.load_keys @kind = 'identity';   -- variant A
EXEC bench.load_keys @kind = 'guid';       -- variant B
```

`bench.load_keys` loads 1,000,000 rows in 1,000 INSERT statements of 1,000 rows each:

```sql
CREATE OR ALTER PROCEDURE bench.load_keys
    @kind  varchar(10),
    @rows  int = 1000000,
    @batch int = 1000
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @from int = 1;
    WHILE @from <= @rows
    BEGIN
        IF @kind = 'identity'
            INSERT INTO sales.k_identity (customer_id, order_date, total_amount, note)
            SELECT customer_id, order_date, total_amount, note
            FROM bench.gen_orders(@from, @from + @batch - 1);
        ELSE
            INSERT INTO sales.k_guid (id, customer_id, order_date, total_amount, note)
            SELECT CAST(HASHBYTES('MD5', CAST(order_id AS varchar(20))) AS uniqueidentifier),
                   customer_id, order_date, total_amount, note
            FROM bench.gen_orders(@from, @from + @batch - 1);
        SET @from += @batch;
    END;
END;
```

**Method:** asis cache (no cache action), 5 runs per variant. Duration is the whole procedure call, from the monotonic 1 ms timer. Leaf page allocations come from one extra load per variant, compared between A and B.

**Result**

| Metric | A: IDENTITY | B: Random GUID | Change (B vs A) |
| --- | --- | --- | --- |
| Load duration (s) | 5.08 (4.93–5.17) | 18.28 (18.06–18.36) | +260% (3.6× longer) |
| CPU (s) | 4.79 | 17.87 | 3.7× |
| Log volume (MB) | 246.3 | 388.0 | +58% (1.58×) |
| Leaf page allocations | 16,394 | 25,936 | +58% (1.58×) |
| Fragmentation after load (%) | 0.4 | 99.2 | +98.8 points |
| Page density after load (%) | 99.5 | 69.0 | −30.5 points |
| Table size (MB) | 128.1 | 202.6 | +58% (1.58×) |

**Decision rule:**
- Use an ever-increasing clustered key for insert-heavy tables.
- If a GUID is required, generate it sequentially (`NEWSEQUENTIALID()` or a time-ordered UUID in the application), or keep it as a nonclustered key.

**Finding:** Loading 1 million rows into a table clustered on a random GUID took 3.6× longer (18.3 s vs 5.1 s). It produced 1.58× more leaf page allocations (25,936 vs 16,394) and 1.58× more log. It ended at 99.2% fragmentation and 69% page density, against 0.4% and 99.5% with IDENTITY. The table was 58% larger for the same rows.

## Files in this folder

- `case-6-2.sql`: the case script as run in the benchmark
- `00-server-config.sql`, `01-results-db.sql`, `02-bench-db.sql`, `03-harness.sql`, `04-baseline-backup.sql`, `restore-baseline.sql`: setup scripts shared by all cases. They contain the server settings, the results database, the benchmark database and generator, the measurement procedures, and the baseline backup and restore
- `results-compare_ab.csv`: rows for case 6.2 from the final benchmark results
- `results-index_state.csv`: rows for case 6.2 from the final benchmark results
- `results-extra_metrics.csv`: rows for case 6.2 from the final benchmark results
- `findings-excerpt.md`: the findings for case 6.2
