-- Case 6.4 – Rowstore vs nonclustered columnstore for an aggregate (Group 6, choosing an index structure)
-- A: baseline, rowstore clustered index only.  B: + NONCLUSTERED COLUMNSTORE INDEX ncci_big_orders (order_status, total_amount).
-- Workload: SELECT order_status, SUM(total_amount), COUNT_BIG(*) ... GROUP BY order_status. Cold and warm.
-- Expected plan: A – Clustered Index Scan -> Hash or Stream Aggregate (row mode, possibly batch mode on rowstore);
--                B – Columnstore Index Scan -> Hash Aggregate in batch mode, possibly aggregate pushdown.
-- Logical reads come from sys.dm_exec_requests.logical_reads, which includes columnstore LOB reads.
-- Extra metrics: ncci_size_mb; exec_mode of the scan and aggregate operators from the actual plans.
USE IndexHealthBench;
GO
EXEC bench.clear_results @case_id = '6.4';
DECLARE @q nvarchar(max) = N'DECLARE @s char(1), @t decimal(38, 2), @c bigint;
SELECT @s = order_status, @t = SUM(total_amount), @c = COUNT_BIG(*)
FROM sales.big_orders
GROUP BY order_status;';
DECLARE @v nvarchar(max) = N'SELECT order_status, total = SUM(total_amount), n = COUNT_BIG(*) FROM sales.big_orders GROUP BY order_status';
EXEC bench.capture_index_state @case_id = '6.4', @variant = 'A', @table = N'sales.big_orders';
EXEC bench.verify_result @case_id = '6.4', @variant = 'A', @sql = @v;
EXEC bench.run_case @case_id = '6.4', @variant = 'A', @sql = @q, @cache_state = 'cold';
EXEC bench.run_case @case_id = '6.4', @variant = 'A', @sql = @q, @cache_state = 'warm';
EXEC bench.capture_plan @case_id = '6.4', @variant = 'A', @sql = @q;
CREATE NONCLUSTERED COLUMNSTORE INDEX ncci_big_orders ON sales.big_orders (order_status, total_amount);
BACKUP LOG IndexHealthBench TO DISK = N'NUL';
EXEC bench.capture_index_state @case_id = '6.4', @variant = 'B', @table = N'sales.big_orders';
EXEC bench.verify_result @case_id = '6.4', @variant = 'B', @sql = @v;
EXEC bench.run_case @case_id = '6.4', @variant = 'B', @sql = @q, @cache_state = 'cold';
EXEC bench.run_case @case_id = '6.4', @variant = 'B', @sql = @q, @cache_state = 'warm';
EXEC bench.capture_plan @case_id = '6.4', @variant = 'B', @sql = @q;
DECLARE @mb decimal(38, 4), @rg int, @rows bigint;
SELECT @mb = SUM(size_in_bytes) / 1048576.0, @rg = COUNT(*), @rows = SUM(total_rows)
FROM sys.column_store_row_groups
WHERE object_id = OBJECT_ID(N'sales.big_orders');
EXEC bench.record_metric @case_id = '6.4', @variant = 'B', @metric = 'ncci_size_mb', @value = @mb,
     @text_value = N'row groups and rows in sys.column_store_row_groups';
EXEC bench.record_metric @case_id = '6.4', @variant = 'B', @metric = 'ncci_row_groups', @value = @rg;
EXEC bench.record_metric @case_id = '6.4', @variant = 'B', @metric = 'ncci_rows', @value = @rows;
-- execution mode of every scan and aggregate operator, from the actual plans
WITH XMLNAMESPACES (DEFAULT 'http://schemas.microsoft.com/sqlserver/2004/07/showplan')
INSERT INTO IndexBenchResults.dbo.extra_metrics (case_id, variant, metric, text_value)
SELECT p.case_id, p.variant, 'exec_mode',
       STRING_AGG(r.n.value('@PhysicalOp', 'nvarchar(100)') + N'=' + ISNULL(r.n.value('@EstimatedExecutionMode', 'nvarchar(20)'), N'?'), N'; ')
FROM IndexBenchResults.dbo.plans AS p
CROSS APPLY p.plan_xml.nodes('//RelOp') AS r(n)
WHERE p.case_id = '6.4'
  AND (r.n.value('@PhysicalOp', 'nvarchar(100)') LIKE N'%Scan%' OR r.n.value('@LogicalOp', 'nvarchar(100)') LIKE N'%Aggregate%')
GROUP BY p.case_id, p.variant;
GO
