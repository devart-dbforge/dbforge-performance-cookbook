-- Case 4.1 – Stale statistics vs updated statistics (Group 4)
-- A: ix_big_orders_status created WITH (STATISTICS_NORECOMPUTE = ON), then 1M rows with order_status = 'H' inserted.
-- B: the same after UPDATE STATISTICS sales.big_orders ix_big_orders_status WITH FULLSCAN.
-- Workload: order_status = 'H' OPTION (RECOMPILE) – 1,000,000 of 6,000,000 rows. Cold and warm.
-- Expected plan: A – Index Seek + Key Lookup, estimated ≈ 1, actual 1,000,000; B – Clustered Index Scan, estimated ≈ actual.
-- Check: the histogram must have steps for C, P, S, X and none for H. Estimated rows are read from the captured plans.
USE IndexHealthBench;
GO
EXEC bench.clear_results @case_id = '4.1';
CREATE INDEX ix_big_orders_status ON sales.big_orders (order_status) WITH (STATISTICS_NORECOMPUTE = ON);
INSERT INTO sales.big_orders (order_id, customer_id, order_date, order_status, total_amount, note)
SELECT order_id, customer_id, order_date, 'H', total_amount, note
FROM bench.gen_orders(5000001, 6000000);
BACKUP LOG IndexHealthBench TO DISK = N'NUL';
GO
SELECT sp.last_updated, sp.rows, sp.rows_sampled, sp.modification_counter
FROM sys.stats AS s
CROSS APPLY sys.dm_db_stats_properties(s.object_id, s.stats_id) AS sp
WHERE s.object_id = OBJECT_ID(N'sales.big_orders') AND s.name = N'ix_big_orders_status';
DBCC SHOW_STATISTICS (N'sales.big_orders', ix_big_orders_status) WITH HISTOGRAM;
GO
DECLARE @q nvarchar(max) = N'DECLARE @id int, @d datetime2(0), @t decimal(10, 2);
SELECT @id = order_id, @d = order_date, @t = total_amount
FROM sales.big_orders
WHERE order_status = ''H''
OPTION (RECOMPILE);';
DECLARE @v nvarchar(max) = N'SELECT order_id, order_date, total_amount FROM sales.big_orders WHERE order_status = ''H''';
DECLARE @op nvarchar(max) = N'UPDATE STATISTICS sales.big_orders ix_big_orders_status WITH FULLSCAN;';
EXEC bench.verify_result @case_id = '4.1', @variant = 'A', @sql = @v;
EXEC bench.run_case @case_id = '4.1', @variant = 'A', @sql = @q, @cache_state = 'cold';
EXEC bench.run_case @case_id = '4.1', @variant = 'A', @sql = @q, @cache_state = 'warm';
EXEC bench.capture_plan @case_id = '4.1', @variant = 'A', @sql = @q;
EXEC bench.run_case @case_id = '4.1', @variant = 'B', @workload = 'operation', @sql = @op, @runs = 1, @cache_state = 'asis';
EXEC bench.verify_result @case_id = '4.1', @variant = 'B', @sql = @v;
EXEC bench.run_case @case_id = '4.1', @variant = 'B', @sql = @q, @cache_state = 'cold';
EXEC bench.run_case @case_id = '4.1', @variant = 'B', @sql = @q, @cache_state = 'warm';
EXEC bench.capture_plan @case_id = '4.1', @variant = 'B', @sql = @q;
-- estimated rows and plan shape from the actual plans
WITH XMLNAMESPACES (DEFAULT 'http://schemas.microsoft.com/sqlserver/2004/07/showplan')
INSERT INTO IndexBenchResults.dbo.extra_metrics (case_id, variant, metric, value, text_value)
SELECT p.case_id, p.variant, 'estimated_rows',
       p.plan_xml.value('(//StmtSimple/@StatementEstRows)[1]', 'float'),
       p.plan_xml.value('(//RelOp/@PhysicalOp)[1]', 'nvarchar(100)') + N' / ' + ISNULL(p.plan_xml.value('(//RelOp/@PhysicalOp)[2]', 'nvarchar(100)'), N'')
FROM IndexBenchResults.dbo.plans AS p
WHERE p.case_id = '4.1';
GO
