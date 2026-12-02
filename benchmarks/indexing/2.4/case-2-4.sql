-- Case 2.4 – Left-prefix duplicate index (Group 2)
-- A: ix_d1 (order_date) + ix_d2 (order_date, order_status).  B: only ix_d2.
-- Workloads: read – one-week range as in Case 1.3 (cold, warm); write – INSERT of 100,000 rows as in Case 2.1, cleanup DELETE (warm, 11 runs – see Case 2.1).
-- Expected plan: read A – Index Seek on ix_d1; B – Index Seek on ix_d2.
USE IndexHealthBench;
GO
EXEC bench.clear_results @case_id = '2.4';
DECLARE @q nvarchar(max) = N'DECLARE @id int, @d datetime2(0);
SELECT @id = order_id, @d = order_date
FROM sales.big_orders
WHERE order_date >= ''2025-03-01'' AND order_date < ''2025-03-08'';';
DECLARE @v nvarchar(max) = N'SELECT order_id, order_date FROM sales.big_orders WHERE order_date >= ''2025-03-01'' AND order_date < ''2025-03-08''';
DECLARE @ins nvarchar(max) = N'INSERT INTO sales.big_orders (order_id, customer_id, order_date, order_status, total_amount, note)
SELECT order_id, customer_id, order_date, order_status, total_amount, note
FROM bench.gen_orders(5000001, 5100000);';
DECLARE @del nvarchar(max) = N'DELETE FROM sales.big_orders WHERE order_id > 5000000; EXEC bench.wait_ghosts_table @table = N''sales.big_orders'';';
CREATE INDEX ix_d1 ON sales.big_orders (order_date);
CREATE INDEX ix_d2 ON sales.big_orders (order_date, order_status);
BACKUP LOG IndexHealthBench TO DISK = N'NUL';
EXEC bench.capture_index_state @case_id = '2.4', @variant = 'A', @table = N'sales.big_orders';
EXEC bench.verify_result @case_id = '2.4', @variant = 'A', @workload = 'read', @sql = @v;
EXEC bench.run_case @case_id = '2.4', @variant = 'A', @workload = 'read',  @sql = @q, @cache_state = 'cold';
EXEC bench.run_case @case_id = '2.4', @variant = 'A', @workload = 'read',  @sql = @q, @cache_state = 'warm';
EXEC bench.run_case @case_id = '2.4', @variant = 'A', @workload = 'write', @sql = @ins, @cleanup = @del, @cache_state = 'warm', @runs = 11;
EXEC bench.capture_plan @case_id = '2.4', @variant = 'A', @workload = 'read', @sql = @q;
DROP INDEX ix_d1 ON sales.big_orders;
-- The write runs of A insert 100,000 rows in the middle of ix_d2 and delete
-- them again, which leaves ix_d2 split (~98 % fragmentation, ~50 % page density, twice the pages). Without this
-- rebuild the B reads would run on that half-empty index while the A reads ran on fresh indexes.
ALTER INDEX ix_d2 ON sales.big_orders REBUILD;
BACKUP LOG IndexHealthBench TO DISK = N'NUL';
EXEC bench.capture_index_state @case_id = '2.4', @variant = 'B', @table = N'sales.big_orders';
EXEC bench.verify_result @case_id = '2.4', @variant = 'B', @workload = 'read', @sql = @v;
EXEC bench.run_case @case_id = '2.4', @variant = 'B', @workload = 'read',  @sql = @q, @cache_state = 'cold';
EXEC bench.run_case @case_id = '2.4', @variant = 'B', @workload = 'read',  @sql = @q, @cache_state = 'warm';
EXEC bench.run_case @case_id = '2.4', @variant = 'B', @workload = 'write', @sql = @ins, @cleanup = @del, @cache_state = 'warm', @runs = 11;
EXEC bench.capture_plan @case_id = '2.4', @variant = 'B', @workload = 'read', @sql = @q;
GO
