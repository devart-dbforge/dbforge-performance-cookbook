-- Case 4.2 – REORGANIZE vs REBUILD for statistics (Group 4)
-- A: Case 4.1 setup, then ALTER INDEX ix_big_orders_status ON sales.big_orders REORGANIZE.
-- B: then ALTER INDEX ix_big_orders_status ON sales.big_orders REBUILD.
-- Workload: the query from Case 4.1. Cold and warm. Statistics last_updated captured after each operation.
-- Do not run any query that could trigger an automatic update between the two operations.
USE IndexHealthBench;
GO
EXEC bench.clear_results @case_id = '4.2';
CREATE INDEX ix_big_orders_status ON sales.big_orders (order_status) WITH (STATISTICS_NORECOMPUTE = ON);
INSERT INTO sales.big_orders (order_id, customer_id, order_date, order_status, total_amount, note)
SELECT order_id, customer_id, order_date, 'H', total_amount, note
FROM bench.gen_orders(5000001, 6000000);
BACKUP LOG IndexHealthBench TO DISK = N'NUL';
GO
DECLARE @q nvarchar(max) = N'DECLARE @id int, @d datetime2(0), @t decimal(10, 2);
SELECT @id = order_id, @d = order_date, @t = total_amount
FROM sales.big_orders
WHERE order_status = ''H''
OPTION (RECOMPILE);';
DECLARE @v nvarchar(max) = N'SELECT order_id, order_date, total_amount FROM sales.big_orders WHERE order_status = ''H''';
DECLARE @stats_updated datetime2(3);
ALTER INDEX ix_big_orders_status ON sales.big_orders REORGANIZE;
BACKUP LOG IndexHealthBench TO DISK = N'NUL';
SELECT @stats_updated = sp.last_updated
FROM sys.stats AS s
CROSS APPLY sys.dm_db_stats_properties(s.object_id, s.stats_id) AS sp
WHERE s.object_id = OBJECT_ID(N'sales.big_orders') AND s.name = N'ix_big_orders_status';
EXEC bench.record_metric @case_id = '4.2', @variant = 'A', @metric = 'stats_last_updated', @text_value = @stats_updated;
EXEC bench.verify_result @case_id = '4.2', @variant = 'A', @sql = @v;
EXEC bench.run_case @case_id = '4.2', @variant = 'A', @sql = @q, @cache_state = 'cold';
EXEC bench.run_case @case_id = '4.2', @variant = 'A', @sql = @q, @cache_state = 'warm';
EXEC bench.capture_plan @case_id = '4.2', @variant = 'A', @sql = @q;
ALTER INDEX ix_big_orders_status ON sales.big_orders REBUILD;
BACKUP LOG IndexHealthBench TO DISK = N'NUL';
SELECT @stats_updated = sp.last_updated
FROM sys.stats AS s
CROSS APPLY sys.dm_db_stats_properties(s.object_id, s.stats_id) AS sp
WHERE s.object_id = OBJECT_ID(N'sales.big_orders') AND s.name = N'ix_big_orders_status';
EXEC bench.record_metric @case_id = '4.2', @variant = 'B', @metric = 'stats_last_updated', @text_value = @stats_updated;
EXEC bench.verify_result @case_id = '4.2', @variant = 'B', @sql = @v;
EXEC bench.run_case @case_id = '4.2', @variant = 'B', @sql = @q, @cache_state = 'cold';
EXEC bench.run_case @case_id = '4.2', @variant = 'B', @sql = @q, @cache_state = 'warm';
EXEC bench.capture_plan @case_id = '4.2', @variant = 'B', @sql = @q;
WITH XMLNAMESPACES (DEFAULT 'http://schemas.microsoft.com/sqlserver/2004/07/showplan')
INSERT INTO IndexBenchResults.dbo.extra_metrics (case_id, variant, metric, value, text_value)
SELECT p.case_id, p.variant, 'estimated_rows',
       p.plan_xml.value('(//StmtSimple/@StatementEstRows)[1]', 'float'),
       p.plan_xml.value('(//RelOp/@PhysicalOp)[1]', 'nvarchar(100)') + N' / ' + ISNULL(p.plan_xml.value('(//RelOp/@PhysicalOp)[2]', 'nvarchar(100)'), N'')
FROM IndexBenchResults.dbo.plans AS p
WHERE p.case_id = '4.2';
GO
