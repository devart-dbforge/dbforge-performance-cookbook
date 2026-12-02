-- Case 6.2 – IDENTITY vs random GUID clustered key (Group 6, choosing an index structure)
-- A: sales.k_identity, clustered on id int IDENTITY.
-- B: sales.k_guid, clustered on id uniqueidentifier = MD5 hash of the row number (random order like NEWID(),
--    but identical for every reader).
-- Workload: bench.load_keys – 1,000,000 rows in 1,000 INSERT statements of 1,000 rows; setup truncates the table
-- before every run. asis cache, 5 runs. Duration comes from the clock (procedure call, not in dm_exec_query_stats).
-- Extra: leaf page allocations of one more load per variant (before/after in one batch); compare A and B,
-- not the absolute number. No plan capture: 1,000 statements per run.
USE IndexHealthBench;
GO
EXEC bench.clear_results @case_id = '6.2';
DECLARE @va nvarchar(max) = N'SELECT customer_id, order_date, total_amount, note FROM sales.k_identity';
DECLARE @vb nvarchar(max) = N'SELECT customer_id, order_date, total_amount, note FROM sales.k_guid';
DECLARE @alloc0 bigint, @alloc1 bigint, @alloc bigint;   -- EXEC parameters cannot be expressions so the difference is stored first
EXEC bench.run_case @case_id = '6.2', @variant = 'A',
     @sql = N'EXEC bench.load_keys @kind = ''identity'';',
     @setup = N'TRUNCATE TABLE sales.k_identity;',
     @cache_state = 'asis';
EXEC bench.capture_index_state @case_id = '6.2', @variant = 'A', @table = N'sales.k_identity';
EXEC bench.verify_result @case_id = '6.2', @variant = 'A', @workload = 'end-state', @sql = @va;
EXEC bench.run_case @case_id = '6.2', @variant = 'B',
     @sql = N'EXEC bench.load_keys @kind = ''guid'';',
     @setup = N'TRUNCATE TABLE sales.k_guid;',
     @cache_state = 'asis';
EXEC bench.capture_index_state @case_id = '6.2', @variant = 'B', @table = N'sales.k_guid';
EXEC bench.verify_result @case_id = '6.2', @variant = 'B', @workload = 'end-state', @sql = @vb;
TRUNCATE TABLE sales.k_identity;
SELECT @alloc0 = ISNULL(SUM(leaf_allocation_count), 0) FROM sys.dm_db_index_operational_stats(DB_ID(), OBJECT_ID(N'sales.k_identity'), 1, NULL);
EXEC bench.load_keys @kind = 'identity';
SELECT @alloc1 = ISNULL(SUM(leaf_allocation_count), 0) FROM sys.dm_db_index_operational_stats(DB_ID(), OBJECT_ID(N'sales.k_identity'), 1, NULL);
SET @alloc = @alloc1 - @alloc0;
EXEC bench.record_metric @case_id = '6.2', @variant = 'A', @metric = 'leaf_allocations', @value = @alloc;
TRUNCATE TABLE sales.k_guid;
SELECT @alloc0 = ISNULL(SUM(leaf_allocation_count), 0) FROM sys.dm_db_index_operational_stats(DB_ID(), OBJECT_ID(N'sales.k_guid'), 1, NULL);
EXEC bench.load_keys @kind = 'guid';
SELECT @alloc1 = ISNULL(SUM(leaf_allocation_count), 0) FROM sys.dm_db_index_operational_stats(DB_ID(), OBJECT_ID(N'sales.k_guid'), 1, NULL);
SET @alloc = @alloc1 - @alloc0;
EXEC bench.record_metric @case_id = '6.2', @variant = 'B', @metric = 'leaf_allocations', @value = @alloc;
BACKUP LOG IndexHealthBench TO DISK = N'NUL';
GO
