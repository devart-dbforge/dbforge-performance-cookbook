-- Case 3.4 – Cold-cache full index scan (Group 3)
-- States as in Case 3.3. Workload: COUNT_BIG(*) with an index hint on ix_big_person_frag_email. Cold only.
-- Expected plan: Index Scan on ix_big_person_frag_email -> Stream Aggregate.
-- Share of the difference explained by page count: (pages ratio − 1) / (duration ratio − 1) × 100%.
USE IndexHealthBench;
GO
EXEC bench.clear_results @case_id = '3.4';
EXEC bench.build_person_frag;
BACKUP LOG IndexHealthBench TO DISK = N'NUL';
GO
DECLARE @q nvarchar(max) = N'DECLARE @c bigint;
SELECT @c = COUNT_BIG(*) FROM person.big_person_frag WITH (INDEX(ix_big_person_frag_email));';
DECLARE @v nvarchar(max) = N'SELECT n = COUNT_BIG(*) FROM person.big_person_frag WITH (INDEX(ix_big_person_frag_email))';
EXEC bench.capture_index_state @case_id = '3.4', @variant = 'A', @table = N'person.big_person_frag';
EXEC bench.verify_result @case_id = '3.4', @variant = 'A', @sql = @v;
EXEC bench.run_case @case_id = '3.4', @variant = 'A', @sql = @q, @cache_state = 'cold';
EXEC bench.capture_plan @case_id = '3.4', @variant = 'A', @sql = @q;
ALTER INDEX ix_big_person_frag_email ON person.big_person_frag REBUILD;
BACKUP LOG IndexHealthBench TO DISK = N'NUL';
EXEC bench.capture_index_state @case_id = '3.4', @variant = 'B', @table = N'person.big_person_frag';
EXEC bench.verify_result @case_id = '3.4', @variant = 'B', @sql = @v;
EXEC bench.run_case @case_id = '3.4', @variant = 'B', @sql = @q, @cache_state = 'cold';
EXEC bench.capture_plan @case_id = '3.4', @variant = 'B', @sql = @q;
GO
