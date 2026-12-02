-- Case 2.1 – INSERT with 10 unused indexes (Group 2, unused and duplicate indexes)
-- A: clustered PK only.  B: + 10 nonclustered indexes that no workload query uses.
-- Workload: INSERT of 100,000 rows (order_id 5,000,001–5,100,000) in one statement; cleanup DELETE (not measured). Warm, 11 runs.
-- Runs: 11 instead of 5 – the INSERT is bimodal on SQL Server on Linux
-- (two clusters ~45% apart with identical work by every counter), 5 runs gave medians 16% apart.
-- Expected plan: Clustered Index Insert; in B narrow (per-row) or wide (Sort + Index Insert per index) maintenance.
USE IndexHealthBench;
GO
EXEC bench.clear_results @case_id = '2.1';
DECLARE @ins nvarchar(max) = N'INSERT INTO sales.big_orders (order_id, customer_id, order_date, order_status, total_amount, note)
SELECT order_id, customer_id, order_date, order_status, total_amount, note
FROM bench.gen_orders(5000001, 5100000);';
DECLARE @del nvarchar(max) = N'DELETE FROM sales.big_orders WHERE order_id > 5000000; EXEC bench.wait_ghosts_table @table = N''sales.big_orders'';';
DECLARE @v nvarchar(max) = N'SELECT order_id, order_status, total_amount FROM sales.big_orders';
EXEC bench.capture_index_state @case_id = '2.1', @variant = 'A', @table = N'sales.big_orders';
EXEC bench.run_case @case_id = '2.1', @variant = 'A', @sql = @ins, @cleanup = @del, @cache_state = 'warm', @runs = 11;
EXEC bench.verify_result @case_id = '2.1', @variant = 'A', @workload = 'end-state', @sql = @v;
EXEC bench.capture_plan @case_id = '2.1', @variant = 'A', @sql = @ins, @cleanup = @del;
CREATE INDEX ix_u01 ON sales.big_orders (customer_id);
CREATE INDEX ix_u02 ON sales.big_orders (order_date);
CREATE INDEX ix_u03 ON sales.big_orders (order_status);
CREATE INDEX ix_u04 ON sales.big_orders (total_amount);
CREATE INDEX ix_u05 ON sales.big_orders (customer_id, order_date);
CREATE INDEX ix_u06 ON sales.big_orders (order_date, total_amount);
CREATE INDEX ix_u07 ON sales.big_orders (order_status, order_date);
CREATE INDEX ix_u08 ON sales.big_orders (total_amount, customer_id);
CREATE INDEX ix_u09 ON sales.big_orders (customer_id) INCLUDE (total_amount);
CREATE INDEX ix_u10 ON sales.big_orders (order_date) INCLUDE (order_status);
BACKUP LOG IndexHealthBench TO DISK = N'NUL';
EXEC bench.capture_index_state @case_id = '2.1', @variant = 'B', @table = N'sales.big_orders';
EXEC bench.run_case @case_id = '2.1', @variant = 'B', @sql = @ins, @cleanup = @del, @cache_state = 'warm', @runs = 11;
EXEC bench.verify_result @case_id = '2.1', @variant = 'B', @workload = 'end-state', @sql = @v;
EXEC bench.capture_plan @case_id = '2.1', @variant = 'B', @sql = @ins, @cleanup = @del;
GO
