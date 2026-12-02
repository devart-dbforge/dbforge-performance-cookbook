-- Case 6.3 – Full index vs filtered index (Group 6, choosing an index structure)
-- A: ix_status (order_status) INCLUDE (order_date).  B: the same WHERE order_status = 'X'.
-- Workloads: read – order_status = 'X' as a literal (50,000 rows), cold and warm;
--            write – INSERT of 100,000 rows as in Case 2.1 (1% of them have status 'X'), cleanup DELETE (not measured), warm.
-- Expected plan: read – A and B both seek/scan ix_status, no lookups.
-- Parameter pitfall (state B): with a variable the filtered index is not used, with OPTION (RECOMPILE) it is;
-- the index used by each plan is recorded as metric 'index_used'.
USE IndexHealthBench;
GO
EXEC bench.clear_results @case_id = '6.3';
DECLARE @q nvarchar(max) = N'DECLARE @id int, @d datetime2(0);
SELECT @id = order_id, @d = order_date
FROM sales.big_orders
WHERE order_status = ''X'';';
DECLARE @v nvarchar(max) = N'SELECT order_id, order_date FROM sales.big_orders WHERE order_status = ''X''';
DECLARE @ins nvarchar(max) = N'INSERT INTO sales.big_orders (order_id, customer_id, order_date, order_status, total_amount, note)
SELECT order_id, customer_id, order_date, order_status, total_amount, note
FROM bench.gen_orders(5000001, 5100000);';
DECLARE @del nvarchar(max) = N'DELETE FROM sales.big_orders WHERE order_id > 5000000; EXEC bench.wait_ghosts_table @table = N''sales.big_orders'';';
DECLARE @ve nvarchar(max) = N'SELECT order_id, order_status, total_amount FROM sales.big_orders';
DECLARE @pv nvarchar(max) = N'DECLARE @s char(1) = ''X'', @id int, @d datetime2(0);
SELECT @id = order_id, @d = order_date FROM sales.big_orders WHERE order_status = @s;';
DECLARE @pr nvarchar(max) = N'DECLARE @s char(1) = ''X'', @id int, @d datetime2(0);
SELECT @id = order_id, @d = order_date FROM sales.big_orders WHERE order_status = @s OPTION (RECOMPILE);';
CREATE INDEX ix_status ON sales.big_orders (order_status) INCLUDE (order_date);
BACKUP LOG IndexHealthBench TO DISK = N'NUL';
EXEC bench.capture_index_state @case_id = '6.3', @variant = 'A', @table = N'sales.big_orders';
EXEC bench.verify_result @case_id = '6.3', @variant = 'A', @workload = 'read', @sql = @v;
EXEC bench.run_case @case_id = '6.3', @variant = 'A', @workload = 'read',  @sql = @q, @cache_state = 'cold';
EXEC bench.run_case @case_id = '6.3', @variant = 'A', @workload = 'read',  @sql = @q, @cache_state = 'warm';
EXEC bench.run_case @case_id = '6.3', @variant = 'A', @workload = 'write', @sql = @ins, @cleanup = @del, @cache_state = 'warm';
EXEC bench.verify_result @case_id = '6.3', @variant = 'A', @workload = 'end-state', @sql = @ve;
EXEC bench.capture_plan @case_id = '6.3', @variant = 'A', @workload = 'read',  @sql = @q;
EXEC bench.capture_plan @case_id = '6.3', @variant = 'A', @workload = 'write', @sql = @ins, @cleanup = @del;
CREATE INDEX ix_status ON sales.big_orders (order_status) INCLUDE (order_date) WHERE order_status = 'X' WITH (DROP_EXISTING = ON);
BACKUP LOG IndexHealthBench TO DISK = N'NUL';
EXEC bench.capture_index_state @case_id = '6.3', @variant = 'B', @table = N'sales.big_orders';
EXEC bench.verify_result @case_id = '6.3', @variant = 'B', @workload = 'read', @sql = @v;
EXEC bench.run_case @case_id = '6.3', @variant = 'B', @workload = 'read',  @sql = @q, @cache_state = 'cold';
EXEC bench.run_case @case_id = '6.3', @variant = 'B', @workload = 'read',  @sql = @q, @cache_state = 'warm';
EXEC bench.run_case @case_id = '6.3', @variant = 'B', @workload = 'write', @sql = @ins, @cleanup = @del, @cache_state = 'warm';
EXEC bench.verify_result @case_id = '6.3', @variant = 'B', @workload = 'end-state', @sql = @ve;
EXEC bench.capture_plan @case_id = '6.3', @variant = 'B', @workload = 'read',  @sql = @q;
EXEC bench.capture_plan @case_id = '6.3', @variant = 'B', @workload = 'write', @sql = @ins, @cleanup = @del;
-- parameter pitfall demonstration (state B), not timed
EXEC bench.capture_plan @case_id = '6.3', @variant = 'B', @workload = 'param',           @sql = @pv;
EXEC bench.capture_plan @case_id = '6.3', @variant = 'B', @workload = 'param-recompile', @sql = @pr;
WITH XMLNAMESPACES (DEFAULT 'http://schemas.microsoft.com/sqlserver/2004/07/showplan')
INSERT INTO IndexBenchResults.dbo.extra_metrics (case_id, variant, metric, text_value)
SELECT p.case_id, p.variant, 'index_used',
       p.workload + N': ' + ISNULL(p.plan_xml.value('(//RelOp/IndexScan/Object/@Index)[1]', 'nvarchar(200)'), N'?')
       + N' (' + ISNULL(p.plan_xml.value('(//RelOp[IndexScan]/@PhysicalOp)[1]', 'nvarchar(100)'), N'?') + N')'
FROM IndexBenchResults.dbo.plans AS p
WHERE p.case_id = '6.3' AND p.workload IN ('read', 'param', 'param-recompile');
GO
