-- Group 5 – Maintenance automation: one strategy, run after restore-baseline.sql.
-- Cases 5.1–5.4 compare pairs of strategies from the same results.
-- Change the two variables below to run one strategy:
--   N / maint_none, R / maint_rebuild_all, S / maint_stats_only, T / maint_threshold.
-- Setup: ix_mx_order_date (order_date) and ix_mx_customer (customer_id) INCLUDE (total_amount) on sales.big_orders.
-- 10 change cycles (bench.churn_cycle: UPDATE 2%, DELETE 1%, INSERT 50,000); after each cycle the maintenance step
-- (maint-NN, asis) and the one-week range query (cycle-NN, 3 cold runs); after the last cycle q-range, q-customer,
-- q-agg, 5 cold runs each. The end-state checksum must be equal for N, R, S and T.
USE IndexHealthBench;
GO
DECLARE @variant char(1) = 'N';
DECLARE @strategy sysname = N'maint_none';
DELETE FROM IndexBenchResults.dbo.results       WHERE case_id = '5' AND variant = @variant;
DELETE FROM IndexBenchResults.dbo.index_state   WHERE case_id = '5' AND variant = @variant;
DELETE FROM IndexBenchResults.dbo.verify        WHERE case_id = '5' AND variant = @variant;
DELETE FROM IndexBenchResults.dbo.extra_metrics WHERE case_id = '5' AND variant = @variant;
DELETE FROM IndexBenchResults.dbo.plans         WHERE case_id = '5' AND variant = @variant;
CREATE INDEX ix_mx_order_date ON sales.big_orders (order_date);
CREATE INDEX ix_mx_customer ON sales.big_orders (customer_id) INCLUDE (total_amount);
BACKUP LOG IndexHealthBench TO DISK = N'NUL';
EXEC bench.capture_index_state @case_id = '5', @variant = @variant, @table = N'sales.big_orders';
EXEC bench.run_strategy @variant = @variant, @strategy = @strategy, @cycles = 10;
EXEC bench.verify_result @case_id = '5', @variant = @variant, @workload = 'end-state',
     @sql = N'SELECT order_id, order_date, total_amount FROM sales.big_orders';
GO
