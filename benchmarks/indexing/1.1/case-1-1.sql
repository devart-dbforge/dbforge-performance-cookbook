-- Case 1.1 – Equality search on a non-key column (Group 1, missing indexes)
-- A: clustered PK on person_id only.  B: + ix_big_person_last_name (last_name).
-- Workload: last_name = 'Surname1234' (100 of 2M rows), cold and warm, 5 runs each.
-- Expected plan: A – Clustered Index Scan (possibly parallel); B – Index Seek + Key Lookup.
-- Run after restore-baseline.sql.
USE IndexHealthBench;
GO
EXEC bench.clear_results @case_id = '1.1';
DECLARE @q nvarchar(max) = N'DECLARE @id int, @fn varchar(50), @ln varchar(50);
SELECT @id = person_id, @fn = first_name, @ln = last_name
FROM person.big_person
WHERE last_name = ''Surname1234'';';
DECLARE @v nvarchar(max) = N'SELECT person_id, first_name, last_name FROM person.big_person WHERE last_name = ''Surname1234''';
EXEC bench.capture_index_state @case_id = '1.1', @variant = 'A', @table = N'person.big_person';
EXEC bench.verify_result @case_id = '1.1', @variant = 'A', @sql = @v;
EXEC bench.run_case @case_id = '1.1', @variant = 'A', @sql = @q, @cache_state = 'cold';
EXEC bench.run_case @case_id = '1.1', @variant = 'A', @sql = @q, @cache_state = 'warm';
EXEC bench.capture_plan @case_id = '1.1', @variant = 'A', @sql = @q;
CREATE INDEX ix_big_person_last_name ON person.big_person (last_name);
EXEC bench.capture_index_state @case_id = '1.1', @variant = 'B', @table = N'person.big_person';
EXEC bench.verify_result @case_id = '1.1', @variant = 'B', @sql = @v;
EXEC bench.run_case @case_id = '1.1', @variant = 'B', @sql = @q, @cache_state = 'cold';
EXEC bench.run_case @case_id = '1.1', @variant = 'B', @sql = @q, @cache_state = 'warm';
EXEC bench.capture_plan @case_id = '1.1', @variant = 'B', @sql = @q;
GO
