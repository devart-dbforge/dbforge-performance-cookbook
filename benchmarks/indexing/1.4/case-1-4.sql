-- Case 1.4 – LIKE with a prefix vs a leading wildcard (Group 1, missing indexes)
-- A: clustered PK on product_id only.  B: + ix_big_products_name (name).
-- Workloads: prefix  – LIKE 'Gravel-00012%' (~10 rows); leading – LIKE '%-00012%' (~100 rows). Cold and warm.
-- Expected plan: prefix A – CI Scan, B – Index Seek; leading A – CI Scan, B – Index Scan or CI Scan.
USE IndexHealthBench;
GO
EXEC bench.clear_results @case_id = '1.4';
DECLARE @qp nvarchar(max) = N'DECLARE @id int, @n varchar(100);
SELECT @id = product_id, @n = name FROM production.big_products WHERE name LIKE ''Gravel-00012%'';';
DECLARE @ql nvarchar(max) = N'DECLARE @id int, @n varchar(100);
SELECT @id = product_id, @n = name FROM production.big_products WHERE name LIKE ''%-00012%'';';
DECLARE @vp nvarchar(max) = N'SELECT product_id, name FROM production.big_products WHERE name LIKE ''Gravel-00012%''';
DECLARE @vl nvarchar(max) = N'SELECT product_id, name FROM production.big_products WHERE name LIKE ''%-00012%''';
EXEC bench.capture_index_state @case_id = '1.4', @variant = 'A', @table = N'production.big_products';
EXEC bench.verify_result @case_id = '1.4', @variant = 'A', @workload = 'prefix',  @sql = @vp;
EXEC bench.verify_result @case_id = '1.4', @variant = 'A', @workload = 'leading', @sql = @vl;
EXEC bench.run_case @case_id = '1.4', @variant = 'A', @workload = 'prefix',  @sql = @qp, @cache_state = 'cold';
EXEC bench.run_case @case_id = '1.4', @variant = 'A', @workload = 'prefix',  @sql = @qp, @cache_state = 'warm';
EXEC bench.run_case @case_id = '1.4', @variant = 'A', @workload = 'leading', @sql = @ql, @cache_state = 'cold';
EXEC bench.run_case @case_id = '1.4', @variant = 'A', @workload = 'leading', @sql = @ql, @cache_state = 'warm';
EXEC bench.capture_plan @case_id = '1.4', @variant = 'A', @workload = 'prefix',  @sql = @qp;
EXEC bench.capture_plan @case_id = '1.4', @variant = 'A', @workload = 'leading', @sql = @ql;
CREATE INDEX ix_big_products_name ON production.big_products (name);
EXEC bench.capture_index_state @case_id = '1.4', @variant = 'B', @table = N'production.big_products';
EXEC bench.verify_result @case_id = '1.4', @variant = 'B', @workload = 'prefix',  @sql = @vp;
EXEC bench.verify_result @case_id = '1.4', @variant = 'B', @workload = 'leading', @sql = @vl;
EXEC bench.run_case @case_id = '1.4', @variant = 'B', @workload = 'prefix',  @sql = @qp, @cache_state = 'cold';
EXEC bench.run_case @case_id = '1.4', @variant = 'B', @workload = 'prefix',  @sql = @qp, @cache_state = 'warm';
EXEC bench.run_case @case_id = '1.4', @variant = 'B', @workload = 'leading', @sql = @ql, @cache_state = 'cold';
EXEC bench.run_case @case_id = '1.4', @variant = 'B', @workload = 'leading', @sql = @ql, @cache_state = 'warm';
EXEC bench.capture_plan @case_id = '1.4', @variant = 'B', @workload = 'prefix',  @sql = @qp;
EXEC bench.capture_plan @case_id = '1.4', @variant = 'B', @workload = 'leading', @sql = @ql;
SELECT collation = CAST(SERVERPROPERTY('Collation') AS nvarchar(128));
GO
