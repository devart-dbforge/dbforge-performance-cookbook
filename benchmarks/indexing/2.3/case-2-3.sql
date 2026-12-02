-- Case 2.3 – UPDATE of a column that sits in three indexes (Group 2)
-- A: no index contains order_status.  B: ix_s1 (order_status), ix_s2 (order_status, order_date), ix_s3 (customer_id) INCLUDE (order_status).
-- Workload: UPDATE order_status for order_id 1,000,001–1,100,000 (100,000 rows); cleanup restores values from the generator. Warm.
-- Expected plan: A – CI Seek -> CI Update; B – plus Split/Sort/Collapse or per-index updates.
USE IndexHealthBench;
GO
EXEC bench.clear_results @case_id = '2.3';
DECLARE @upd nvarchar(max) = N'UPDATE sales.big_orders
SET order_status = CASE order_status WHEN ''C'' THEN ''S'' ELSE ''C'' END
WHERE order_id BETWEEN 1000001 AND 1100000;';
DECLARE @restore nvarchar(max) = N'UPDATE o
SET o.order_status = g.order_status
FROM sales.big_orders AS o
JOIN bench.gen_orders(1000001, 1100000) AS g ON g.order_id = o.order_id;';
DECLARE @v nvarchar(max) = N'SELECT order_id, order_status FROM sales.big_orders WHERE order_id BETWEEN 1000001 AND 1100000';
EXEC bench.capture_index_state @case_id = '2.3', @variant = 'A', @table = N'sales.big_orders';
EXEC bench.run_case @case_id = '2.3', @variant = 'A', @sql = @upd, @cleanup = @restore, @cache_state = 'warm';
EXEC bench.verify_result @case_id = '2.3', @variant = 'A', @workload = 'end-state', @sql = @v;
EXEC bench.capture_plan @case_id = '2.3', @variant = 'A', @sql = @upd, @cleanup = @restore;
CREATE INDEX ix_s1 ON sales.big_orders (order_status);
CREATE INDEX ix_s2 ON sales.big_orders (order_status, order_date);
CREATE INDEX ix_s3 ON sales.big_orders (customer_id) INCLUDE (order_status);
BACKUP LOG IndexHealthBench TO DISK = N'NUL';
EXEC bench.capture_index_state @case_id = '2.3', @variant = 'B', @table = N'sales.big_orders';
EXEC bench.run_case @case_id = '2.3', @variant = 'B', @sql = @upd, @cleanup = @restore, @cache_state = 'warm';
EXEC bench.verify_result @case_id = '2.3', @variant = 'B', @workload = 'end-state', @sql = @v;
EXEC bench.capture_plan @case_id = '2.3', @variant = 'B', @sql = @upd, @cleanup = @restore;
GO
