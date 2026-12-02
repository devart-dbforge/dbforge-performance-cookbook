-- Case 6.1 – Key-only index vs index with INCLUDE (Group 6, choosing an index structure)
-- A: ix_cov (order_date).  B: ix_cov (order_date) INCLUDE (order_status, total_amount).
-- Workloads: read – orders of one day (~4,500 rows) with order_status and total_amount, cold and warm;
--            write – UPDATE total_amount + 1 for 100,000 rows, cleanup subtracts 1 (not measured), warm.
-- Expected plan: read  A – Index Seek + Key Lookup (Nested Loops); B – Index Seek only.
--                write A – Clustered Index Update only; B – plus update of ix_cov.
-- Break-even (reads per updated row) is computed from the results in this folder.
USE IndexHealthBench;
GO
EXEC bench.clear_results @case_id = '6.1';
DECLARE @q nvarchar(max) = N'DECLARE @id int, @d datetime2(0), @s char(1), @t decimal(10, 2);
SELECT @id = order_id, @d = order_date, @s = order_status, @t = total_amount
FROM sales.big_orders
WHERE order_date >= ''2024-06-01'' AND order_date < ''2024-06-02'';';
DECLARE @v nvarchar(max) = N'SELECT order_id, order_date, order_status, total_amount FROM sales.big_orders WHERE order_date >= ''2024-06-01'' AND order_date < ''2024-06-02''';
DECLARE @upd nvarchar(max) = N'UPDATE sales.big_orders SET total_amount = total_amount + 1 WHERE order_id BETWEEN 1000001 AND 1100000;';
DECLARE @undo nvarchar(max) = N'UPDATE sales.big_orders SET total_amount = total_amount - 1 WHERE order_id BETWEEN 1000001 AND 1100000;';
DECLARE @ve nvarchar(max) = N'SELECT order_id, total_amount FROM sales.big_orders WHERE order_id BETWEEN 1000001 AND 1100000';
CREATE INDEX ix_cov ON sales.big_orders (order_date);
BACKUP LOG IndexHealthBench TO DISK = N'NUL';
EXEC bench.capture_index_state @case_id = '6.1', @variant = 'A', @table = N'sales.big_orders';
EXEC bench.verify_result @case_id = '6.1', @variant = 'A', @workload = 'read', @sql = @v;
EXEC bench.run_case @case_id = '6.1', @variant = 'A', @workload = 'read',  @sql = @q, @cache_state = 'cold';
EXEC bench.run_case @case_id = '6.1', @variant = 'A', @workload = 'read',  @sql = @q, @cache_state = 'warm';
EXEC bench.run_case @case_id = '6.1', @variant = 'A', @workload = 'write', @sql = @upd, @cleanup = @undo, @cache_state = 'warm';
EXEC bench.verify_result @case_id = '6.1', @variant = 'A', @workload = 'end-state', @sql = @ve;
EXEC bench.capture_plan @case_id = '6.1', @variant = 'A', @workload = 'read',  @sql = @q;
EXEC bench.capture_plan @case_id = '6.1', @variant = 'A', @workload = 'write', @sql = @upd, @cleanup = @undo;
CREATE INDEX ix_cov ON sales.big_orders (order_date) INCLUDE (order_status, total_amount) WITH (DROP_EXISTING = ON);
BACKUP LOG IndexHealthBench TO DISK = N'NUL';
EXEC bench.capture_index_state @case_id = '6.1', @variant = 'B', @table = N'sales.big_orders';
EXEC bench.verify_result @case_id = '6.1', @variant = 'B', @workload = 'read', @sql = @v;
EXEC bench.run_case @case_id = '6.1', @variant = 'B', @workload = 'read',  @sql = @q, @cache_state = 'cold';
EXEC bench.run_case @case_id = '6.1', @variant = 'B', @workload = 'read',  @sql = @q, @cache_state = 'warm';
EXEC bench.run_case @case_id = '6.1', @variant = 'B', @workload = 'write', @sql = @upd, @cleanup = @undo, @cache_state = 'warm';
EXEC bench.verify_result @case_id = '6.1', @variant = 'B', @workload = 'end-state', @sql = @ve;
EXEC bench.capture_plan @case_id = '6.1', @variant = 'B', @workload = 'read',  @sql = @q;
EXEC bench.capture_plan @case_id = '6.1', @variant = 'B', @workload = 'write', @sql = @upd, @cleanup = @undo;
GO
