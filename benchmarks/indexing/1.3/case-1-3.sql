-- Case 1.3 – Date range on a non-key column (Group 1, missing indexes)
-- A: clustered PK on order_id only.  B: + ix_big_orders_order_date (order_date).
-- Workload: one week 2025-03-01..2025-03-08 (~32,000 of 5M rows), cold and warm.
-- Expected plan: A – Clustered Index Scan with residual predicate; B – Index Seek (range), no lookups.
USE IndexHealthBench;
GO
EXEC bench.clear_results @case_id = '1.3';
DECLARE @q nvarchar(max) = N'DECLARE @id int, @d datetime2(0);
SELECT @id = order_id, @d = order_date
FROM sales.big_orders
WHERE order_date >= ''2025-03-01'' AND order_date < ''2025-03-08'';';
DECLARE @v nvarchar(max) = N'SELECT order_id, order_date FROM sales.big_orders WHERE order_date >= ''2025-03-01'' AND order_date < ''2025-03-08''';
EXEC bench.capture_index_state @case_id = '1.3', @variant = 'A', @table = N'sales.big_orders';
EXEC bench.verify_result @case_id = '1.3', @variant = 'A', @sql = @v;
EXEC bench.run_case @case_id = '1.3', @variant = 'A', @sql = @q, @cache_state = 'cold';
EXEC bench.run_case @case_id = '1.3', @variant = 'A', @sql = @q, @cache_state = 'warm';
EXEC bench.capture_plan @case_id = '1.3', @variant = 'A', @sql = @q;
CREATE INDEX ix_big_orders_order_date ON sales.big_orders (order_date);
EXEC bench.capture_index_state @case_id = '1.3', @variant = 'B', @table = N'sales.big_orders';
EXEC bench.verify_result @case_id = '1.3', @variant = 'B', @sql = @v;
EXEC bench.run_case @case_id = '1.3', @variant = 'B', @sql = @q, @cache_state = 'cold';
EXEC bench.run_case @case_id = '1.3', @variant = 'B', @sql = @q, @cache_state = 'warm';
EXEC bench.capture_plan @case_id = '1.3', @variant = 'B', @sql = @q;
GO
