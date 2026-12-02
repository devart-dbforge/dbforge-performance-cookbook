-- Case 3.3 – Singleton seek on a fragmented index (Group 3, fragmentation and page density)
-- A: ix_big_person_frag_email right after the fragmenting load.  B: the same index after ALTER INDEX … REBUILD.
-- Workload: equality lookup of the email of person_id 777,777. Cold and warm.
-- Expected plan: Index Seek on ix_big_person_frag_email in both states; equal logical reads (index depth).
-- Control case: the expected finding is "no measurable difference".
USE IndexHealthBench;
GO
EXEC bench.clear_results @case_id = '3.3';
EXEC bench.build_person_frag;
BACKUP LOG IndexHealthBench TO DISK = N'NUL';
GO
DECLARE @e varchar(64) = (SELECT email FROM bench.gen_person(777777, 777777));
DECLARE @q nvarchar(max) = N'DECLARE @id int, @em varchar(64);
SELECT @id = person_id, @em = email
FROM person.big_person_frag
WHERE email = ''' + @e + N''';';
DECLARE @v nvarchar(max) = N'SELECT person_id, email FROM person.big_person_frag WHERE email = ''' + @e + N'''';
EXEC bench.capture_index_state @case_id = '3.3', @variant = 'A', @table = N'person.big_person_frag';
EXEC bench.verify_result @case_id = '3.3', @variant = 'A', @sql = @v;
EXEC bench.run_case @case_id = '3.3', @variant = 'A', @sql = @q, @cache_state = 'cold';
EXEC bench.run_case @case_id = '3.3', @variant = 'A', @sql = @q, @cache_state = 'warm';
EXEC bench.capture_plan @case_id = '3.3', @variant = 'A', @sql = @q;
ALTER INDEX ix_big_person_frag_email ON person.big_person_frag REBUILD;
BACKUP LOG IndexHealthBench TO DISK = N'NUL';
EXEC bench.capture_index_state @case_id = '3.3', @variant = 'B', @table = N'person.big_person_frag';
EXEC bench.verify_result @case_id = '3.3', @variant = 'B', @sql = @v;
EXEC bench.run_case @case_id = '3.3', @variant = 'B', @sql = @q, @cache_state = 'cold';
EXEC bench.run_case @case_id = '3.3', @variant = 'B', @sql = @q, @cache_state = 'warm';
EXEC bench.capture_plan @case_id = '3.3', @variant = 'B', @sql = @q;
GO
