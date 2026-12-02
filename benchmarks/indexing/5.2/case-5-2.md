# Case 5.2: How much maintenance time do thresholds save over rebuilding everything?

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

|  | A: Rebuild all (R) | B: Thresholds (T) |
| --- | --- | --- |
| Table and indexes | As the shared setup | Same as A |
| Maintenance | `ALTER INDEX ALL ON sales.big_orders REBUILD;` after each cycle | Threshold step after each cycle |

Results are reused from Cases 5.3 (A) and 5.4 (B).

**Workload:** the shared change cycle and queries above.

**Result**

| Metric | A: Rebuild all | B: Thresholds | Change (B vs A) |
| --- | --- | --- | --- |
| Total maintenance time (s) | 67.3 (65.8–68.3) | 22.7 (22.3–23.3) | −66% |
| Total maintenance log (MB) | 9,018 | 2,027 | −78% |
| Range query, cold (ms) | 6.76 (6.69–6.98) | 6.84 (6.69–7.11) | +0.7% (−4.1 to +5.2) |
| Customer lookup, cold (ms) | 0.792 (0.750–0.891) | 0.804 (0.758–1.065) | +1.1% (−1.3 to +34.5) |
| Quarterly aggregate, cold (ms) | 516.0 (508.8–553.8) | 516.6 (509.5–530.5) | +0.1% (−6.7 to +2.8) |
| Wasted maintenance, % (indicative only) | 9.7 (0–19.5) | 0.0 (0–9.9) | – |

**Wasted maintenance** is the share of maintenance time spent on cycles whose per-cycle query gain was under 5%. The 5% threshold is inside the noise of the 7 ms per-cycle probe, so treat this metric as indicative.

**Decision rule:** prefer the strategy with the lowest maintenance time and log among those whose query time is within run-to-run noise of the best.

**Finding:** Threshold-based maintenance used 34% of the time and 22% of the log of a full rebuild. The range query changed by +0.7% and the quarterly aggregate by +0.1%, while the customer lookup changed by +1.1% (median over 5 passes). The difference, 44.6 s of the 67.3 s, corresponds to the clustered-index rebuild that rebuild-all performs every cycle and the threshold strategy skips. That index never exceeded 5% fragmentation.

## Files in this folder

- `case-5-run-strategy.sql`: the Group 5 script as run; the strategy (N, R, S, T) is set by the variables at its top
- `00-server-config.sql`, `01-results-db.sql`, `02-bench-db.sql`, `03-harness.sql`, `04-baseline-backup.sql`, `restore-baseline.sql`: setup scripts shared by all cases. They contain the server settings, the results database, the benchmark database and generator, the measurement procedures, and the baseline backup and restore
- `group5-passes-report.txt`: median and min–max per pass for all four strategies
- `findings-excerpt.md`: the findings for case 5.2
