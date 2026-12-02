-- Case 3.1 – Range scan on a fragmented index (Group 3)
-- States as in Case 3.3. Workload: email >= 'A0' AND email < 'A8' (~62,500 rows, 3%), covered by the index. Cold and warm.
-- Expected plan: Index Seek (range) on ix_big_person_frag_email in both states.
-- Split the effect: expected logical-read growth from density alone = density B / density A.
USE IndexHealthBench;
GO
EXEC bench.clear_results @case_id = '3.1';
EXEC bench.build_person_frag;
BACKUP LOG IndexHealthBench TO DISK = N'NUL';
GO
DECLARE @q nvarchar(max) = N'DECLARE @id int, @em varchar(64);
SELECT @id = person_id, @em = email
FROM person.big_person_frag
WHERE email >= ''A0'' AND email < ''A8'';';
DECLARE @v nvarchar(max) = N'SELECT person_id, email FROM person.big_person_frag WHERE email >= ''A0'' AND email < ''A8''';
EXEC bench.capture_index_state @case_id = '3.1', @variant = 'A', @table = N'person.big_person_frag';
EXEC bench.verify_result @case_id = '3.1', @variant = 'A', @sql = @v;
EXEC bench.run_case @case_id = '3.1', @variant = 'A', @sql = @q, @cache_state = 'cold';
EXEC bench.run_case @case_id = '3.1', @variant = 'A', @sql = @q, @cache_state = 'warm';
EXEC bench.capture_plan @case_id = '3.1', @variant = 'A', @sql = @q;
ALTER INDEX ix_big_person_frag_email ON person.big_person_frag REBUILD;
BACKUP LOG IndexHealthBench TO DISK = N'NUL';
EXEC bench.capture_index_state @case_id = '3.1', @variant = 'B', @table = N'person.big_person_frag';
EXEC bench.verify_result @case_id = '3.1', @variant = 'B', @sql = @v;
EXEC bench.run_case @case_id = '3.1', @variant = 'B', @sql = @q, @cache_state = 'cold';
EXEC bench.run_case @case_id = '3.1', @variant = 'B', @sql = @q, @cache_state = 'warm';
EXEC bench.capture_plan @case_id = '3.1', @variant = 'B', @sql = @q;
GO
