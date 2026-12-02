# Case 5.4: Do the classic 5% / 30% thresholds pay off?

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

-- One change cycle, bench.churn_cycle @cycle = 1 … 10 (each cycle represents one day of changes)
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
| N – none | None |
| R – rebuild all | `ALTER INDEX ALL ON sales.big_orders REBUILD;` |
| S – statistics only | `UPDATE STATISTICS sales.big_orders;` |
| T – thresholds | For each index with more than 1,000 in-row pages: fragmentation above 30% → `ALTER INDEX [name] ON sales.big_orders REBUILD;`; fragmentation above 5% and up to 30% → `ALTER INDEX [name] ON sales.big_orders REORGANIZE;` followed by `UPDATE STATISTICS sales.big_orders [name];` |

**Method:** median over 5 complete passes. Min–max over passes in brackets. "Change" is the median over passes of the per-pass change, with its min–max in brackets.

**Setup**

|  | A: No maintenance (N) | B: 5/30% thresholds (T) |
| --- | --- | --- |
| Table and indexes | As the shared setup | Same as A |
| Maintenance | None | Threshold step (see the table at the start of Group 5) after each cycle |

**Workload:** the shared change cycle and queries above.

**Result**

| Metric | A: No maintenance | B: 5/30% thresholds | Change (B vs A) |
| --- | --- | --- | --- |
| Total maintenance time (s) | 0 | 22.7 (22.3–23.3) | – |
| Total maintenance log (MB) | 0 | 2,027 | – |
| Rebuilds / reorganizes | – | 20 / 0 (in every pass) | – |
| Range query, cold (ms) | 7.73 (7.52–7.97) | 6.84 (6.69–7.11) | −13.0% (−14.2 to −5.5) |
| Customer lookup, cold (ms) | 1.017 (0.909–1.276) | 0.804 (0.758–1.065) | −24.3% (−37.0 to +4.7) |
| Quarterly aggregate, cold (ms) | 639.0 (612.4–684.8) | 516.6 (509.5–530.5) | −18.7% (−22.5 to −15.6) |

**Decision rule:** thresholds are a starting point. Validate them against measured query gains on your own workload, and include page density in the decision.

**Finding:** The 5/30% rule triggered 20 rebuilds and 0 reorganizes over 10 cycles in each pass. One cycle of this churn takes both nonclustered indexes past 30% fragmentation, so the 5–30% REORGANIZE band was never used. The clustered index stayed below 5% and was never touched. The rule cost 22.7 s of maintenance and 2.0 GB of log, and reduced query execution times by 13–24% compared with no maintenance.

## Files in this folder

- `case-5-run-strategy.sql`: the Group 5 script as run; the strategy (N, R, S, T) is set by the variables at its top
- `00-server-config.sql`, `01-results-db.sql`, `02-bench-db.sql`, `03-harness.sql`, `04-baseline-backup.sql`, `restore-baseline.sql`: setup scripts shared by all cases. It holds the server settings, the results database, the benchmark database and generator, the measurement procedures, and the baseline backup and restore
- `group5-passes-report.txt`: median and minimum–maximum values per pass for all four strategies
- `findings-excerpt.md`: the findings for case 5.4
