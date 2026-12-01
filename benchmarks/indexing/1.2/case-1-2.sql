-- Case 1.2 – TOP 100 ORDER BY without a supporting index (Group 1, missing indexes)
-- A: clustered PK on order_id only.  B: + ix_big_orders_order_date (order_date).
-- Workload: TOP (100) ... ORDER BY order_date DESC, order_id DESC. Cold and warm.
-- Expected plan: A – CI Scan -> Top N Sort (memory grant); B – backward Index Scan -> Top -> Key Lookup.
-- Memory grant is read from the captured actual plans (MemoryGrantInfo/@GrantedMemory).
USE IndexHealthBench;
GO
EXEC bench.clear_results @case_id = '1.2';
DECLARE @q nvarchar(max) = N'DECLARE @id int, @d datetime2(0), @t decimal(10, 2);
SELECT TOP (100) @id = order_id, @d = order_date, @t = total_amount
FROM sales.big_orders
ORDER BY order_date DESC, order_id DESC;';
DECLARE @v nvarchar(max) = N'SELECT TOP (100) order_id, order_date, total_amount FROM sales.big_orders ORDER BY order_date DESC, order_id DESC';
EXEC bench.capture_index_state @case_id = '1.2', @variant = 'A', @table = N'sales.big_orders';
EXEC bench.verify_result @case_id = '1.2', @variant = 'A', @sql = @v;
EXEC bench.run_case @case_id = '1.2', @variant = 'A', @sql = @q, @cache_state = 'cold';
EXEC bench.run_case @case_id = '1.2', @variant = 'A', @sql = @q, @cache_state = 'warm';
EXEC bench.capture_plan @case_id = '1.2', @variant = 'A', @sql = @q;
CREATE INDEX ix_big_orders_order_date ON sales.big_orders (order_date);
EXEC bench.capture_index_state @case_id = '1.2', @variant = 'B', @table = N'sales.big_orders';
EXEC bench.verify_result @case_id = '1.2', @variant = 'B', @sql = @v;
EXEC bench.run_case @case_id = '1.2', @variant = 'B', @sql = @q, @cache_state = 'cold';
EXEC bench.run_case @case_id = '1.2', @variant = 'B', @sql = @q, @cache_state = 'warm';
EXEC bench.capture_plan @case_id = '1.2', @variant = 'B', @sql = @q;
-- memory grant from the actual plans
WITH XMLNAMESPACES (DEFAULT 'http://schemas.microsoft.com/sqlserver/2004/07/showplan')
INSERT INTO IndexBenchResults.dbo.extra_metrics (case_id, variant, metric, value)
SELECT p.case_id, p.variant, 'memory_grant_kb', MAX(p.plan_xml.value('(//MemoryGrantInfo/@GrantedMemory)[1]', 'bigint'))
FROM IndexBenchResults.dbo.plans AS p
WHERE p.case_id = '1.2'
GROUP BY p.case_id, p.variant;
GO
