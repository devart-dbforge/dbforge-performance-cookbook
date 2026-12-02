-- Case 4.4 – What REBUILD gives and costs (Group 4)
-- A: fragmented index.  B: after ALTER INDEX … REBUILD. Workloads as in Case 4.3, with REBUILD as the operation.
-- Log numbers apply to FULL recovery only (REBUILD is fully logged there).
USE IndexHealthBench;
GO
EXEC bench.clear_results @case_id = '4.4';
EXEC bench.build_person_frag;
BACKUP LOG IndexHealthBench TO DISK = N'NUL';
GO
DECLARE @q nvarchar(max) = N'DECLARE @id int, @em varchar(64);
SELECT @id = person_id, @em = email
FROM person.big_person_frag
WHERE email >= ''A0'' AND email < ''A8'';';
DECLARE @v nvarchar(max) = N'SELECT person_id, email FROM person.big_person_frag WHERE email >= ''A0'' AND email < ''A8''';
DECLARE @build nvarchar(max) = N'EXEC bench.build_person_frag; BACKUP LOG IndexHealthBench TO DISK = N''NUL'';';
DECLARE @op nvarchar(max) = N'ALTER INDEX ix_big_person_frag_email ON person.big_person_frag REBUILD;';
EXEC bench.capture_index_state @case_id = '4.4', @variant = 'A', @table = N'person.big_person_frag';
EXEC bench.verify_result @case_id = '4.4', @variant = 'A', @workload = 'range', @sql = @v;
EXEC bench.run_case @case_id = '4.4', @variant = 'A', @workload = 'range', @sql = @q, @cache_state = 'cold';
EXEC bench.run_case @case_id = '4.4', @variant = 'A', @workload = 'range', @sql = @q, @cache_state = 'warm';
EXEC bench.capture_plan @case_id = '4.4', @variant = 'A', @workload = 'range', @sql = @q;
EXEC bench.run_case @case_id = '4.4', @variant = 'B', @workload = 'operation', @sql = @op, @setup = @build, @cache_state = 'asis';
EXEC bench.capture_index_state @case_id = '4.4', @variant = 'B', @table = N'person.big_person_frag';
EXEC bench.verify_result @case_id = '4.4', @variant = 'B', @workload = 'range', @sql = @v;
EXEC bench.run_case @case_id = '4.4', @variant = 'B', @workload = 'range', @sql = @q, @cache_state = 'cold';
EXEC bench.run_case @case_id = '4.4', @variant = 'B', @workload = 'range', @sql = @q, @cache_state = 'warm';
EXEC bench.capture_plan @case_id = '4.4', @variant = 'B', @workload = 'range', @sql = @q;
GO
