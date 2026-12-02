# Case 5.3: Is a nightly rebuild of every index worth it?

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

## Group 5 – Maintenance automation

The following setup and change cycle apply to Cases 5.1–5.4. Each strategy starts from the same restored baseline.

```sql
-- Setup
CREATE INDEX ix_mx_order_date ON sales.big_orders (order_date);
CREATE INDEX ix_mx_customer ON sales.big_orders (customer_id) INCLUDE (total_amount);

-- One change cycle, bench.churn_cycle @cycle = 1 … 10 (one day of changes each)
UPDATE sales.big_orders
   SET order_date   = DATEADD(MINUTE, CAST((order_id * 53 + @cycle * 7919) % 1576800 AS int), CAST('2023-01-01' AS datetime2(0))),
       total_amount = total_amount + 1
 WHERE order_id % 50 = @cycle % 50;
DELETE FROM sales.big_orders
 WHERE order_id % 100 = (@cycle + 50) % 100;
INSERT INTO sales.big_orders (order_id, customer_id, order_date, order_status, total_amount, note)
SELECT order_id, customer_id, order_date, order_status, total_amount, note
FROM bench.gen_orders(5000001 + (@cycle - 1) * 50000, 5000000 + @cycle * 50000);

-- After each cycle: the maintenance step for the strategy (asis, 1 run),
-- then the one-week range query (cold, 3 runs).
```

Queries after the last cycle (cold, 5 runs each):

```sql
-- q-range
DECLARE @a int, @b datetime2(0); SELECT @a = order_id, @b = order_date FROM sales.big_orders WHERE order_date >= '2024-06-01' AND order_date < '2024-06-08';

-- q-customer
DECLARE @a int, @t decimal(10, 2); SELECT @a = order_id, @t = total_amount FROM sales.big_orders WHERE customer_id = 4242;

-- q-agg
DECLARE @s decimal(38, 2); SELECT @s = SUM(total_amount) FROM sales.big_orders WHERE order_date >= '2024-01-01' AND order_date < '2024-04-01';
```

Maintenance step per strategy:

| Strategy | Maintenance statement |
| --- | --- |
| N – none | none |
| R – rebuild all | `ALTER INDEX ALL ON sales.big_orders REBUILD;` |
| S – statistics only | `UPDATE STATISTICS sales.big_orders;` |
| T – thresholds | For each index with more than 1,000 in-row pages: fragmentation above 30% → `ALTER INDEX [name] ON sales.big_orders REBUILD;`; fragmentation above 5% and up to 30% → `ALTER INDEX [name] ON sales.big_orders REORGANIZE;` followed by `UPDATE STATISTICS sales.big_orders [name];` |

**Method:** median over 5 complete passes. Min–max over passes in brackets. "Change" is the median over passes of the per-pass change, with its min–max in brackets.

**Setup**

|  | A: No maintenance (N) | B: Rebuild all (R) |
| --- | --- | --- |
| Table and indexes | As the shared setup | Same as A |
| Maintenance | none | `ALTER INDEX ALL ON sales.big_orders REBUILD;` after each cycle |

**Workload:** the shared change cycle and queries above.

**Result**

| Metric | A: No maintenance | B: Rebuild all | Change (B vs A) |
| --- | --- | --- | --- |
| Total maintenance time (s) | 0 | 67.3 (65.8–68.3) | – |
| Total maintenance log (MB) | 0 | 9,018 | – |
| Range query, cold (ms) | 7.73 (7.52–7.97) | 6.76 (6.69–6.98) | −12.6% (−14.1 to −9.3) |
| Customer lookup, cold (ms) | 1.017 (0.909–1.276) | 0.792 (0.750–0.891) | −25.4% (−37.3 to −2.0) |
| Quarterly aggregate, cold (ms) | 639.0 (612.4–684.8) | 516.0 (508.8–553.8) | −18.4% (−24.7 to −9.6) |

**Decision rule:** a full nightly rebuild pays off only if the query gain over no maintenance justifies its total time and log. The log also lands in log backups and replicas.

**Finding:** Over 10 change cycles, rebuilding every index after each cycle cost 67.3 s and 9.0 GB of log. It reduced execution times for the three queries by an average of 18.8%: 12.6% for the range query, 25.4% for the customer lookup, and 18.4% for the aggregate. The gain came from the nonclustered indexes. Without maintenance, the nonclustered indexes reached 96% fragmentation and 51% page density, nearly doubling in size. 

## Files in this folder

- `case-5-run-strategy.sql`: the Group 5 script as run; the strategy (N, R, S, T) is set by the variables at its top
- `00-server-config.sql`, `01-results-db.sql`, `02-bench-db.sql`, `03-harness.sql`, `04-baseline-backup.sql`, `restore-baseline.sql`: setup scripts shared by all cases. They contain the server settings, the results database, the benchmark database and generator, the measurement procedures, and the baseline backup and restore
- `group5-passes-report.txt`: median and min–max per pass for all four strategies
- `findings-excerpt.md`: the findings for case 5.3
