-- Case 3.2 – Low page density without fragmentation (Group 3)
-- A: index rebuilt, then DELETE … WHERE person_id % 2 = 0 and ghost cleanup: ~0% fragmentation, ~50% density.
-- B: the same index rebuilt after the delete: ~0% fragmentation, ~100% density.
-- Workloads: range – the range scan from Case 3.1 (~31,000 rows now), cold and warm; full – the full index scan from Case 3.4, cold.
-- Check before measuring: A fragmentation < 5%, density 45–55%, ghost_record_count ≈ 0.
USE IndexHealthBench;
GO
EXEC bench.clear_results @case_id = '3.2';
EXEC bench.build_person_frag;
ALTER INDEX ix_big_person_frag_email ON person.big_person_frag REBUILD;
BACKUP LOG IndexHealthBench TO DISK = N'NUL';
DELETE FROM person.big_person_frag WHERE person_id % 2 = 0;
BACKUP LOG IndexHealthBench TO DISK = N'NUL';
EXEC bench.wait_ghost_cleanup @table = N'person.big_person_frag', @index = N'ix_big_person_frag_email';
GO
DECLARE @qr nvarchar(max) = N'DECLARE @id int, @em varchar(64);
SELECT @id = person_id, @em = email
FROM person.big_person_frag
WHERE email >= ''A0'' AND email < ''A8'';';
DECLARE @qf nvarchar(max) = N'DECLARE @c bigint;
SELECT @c = COUNT_BIG(*) FROM person.big_person_frag WITH (INDEX(ix_big_person_frag_email));';
DECLARE @vr nvarchar(max) = N'SELECT person_id, email FROM person.big_person_frag WHERE email >= ''A0'' AND email < ''A8''';
DECLARE @bp nvarchar(max) = N'SELECT @n = COUNT_BIG(*)
FROM sys.dm_os_buffer_descriptors AS bd
JOIN sys.allocation_units AS au ON au.allocation_unit_id = bd.allocation_unit_id
JOIN sys.partitions AS p ON p.hobt_id = au.container_id
WHERE bd.database_id = DB_ID()
  AND p.object_id = OBJECT_ID(N''person.big_person_frag'')
  AND p.index_id = INDEXPROPERTY(OBJECT_ID(N''person.big_person_frag''), N''ix_big_person_frag_email'', ''IndexID'');';
DECLARE @n bigint;
EXEC bench.capture_index_state @case_id = '3.2', @variant = 'A', @table = N'person.big_person_frag';
EXEC bench.verify_result @case_id = '3.2', @variant = 'A', @workload = 'range', @sql = @vr;
EXEC bench.run_case @case_id = '3.2', @variant = 'A', @workload = 'range', @sql = @qr, @cache_state = 'cold';
EXEC bench.run_case @case_id = '3.2', @variant = 'A', @workload = 'range', @sql = @qr, @cache_state = 'warm';
EXEC sys.sp_executesql @bp, N'@n bigint OUTPUT', @n = @n OUTPUT;
EXEC bench.record_metric @case_id = '3.2', @variant = 'A', @metric = 'buffer_pages', @value = @n;
EXEC bench.run_case @case_id = '3.2', @variant = 'A', @workload = 'full',  @sql = @qf, @cache_state = 'cold';
EXEC bench.capture_plan @case_id = '3.2', @variant = 'A', @workload = 'range', @sql = @qr;
EXEC bench.capture_plan @case_id = '3.2', @variant = 'A', @workload = 'full',  @sql = @qf;
ALTER INDEX ix_big_person_frag_email ON person.big_person_frag REBUILD;
BACKUP LOG IndexHealthBench TO DISK = N'NUL';
EXEC bench.capture_index_state @case_id = '3.2', @variant = 'B', @table = N'person.big_person_frag';
EXEC bench.verify_result @case_id = '3.2', @variant = 'B', @workload = 'range', @sql = @vr;
EXEC bench.run_case @case_id = '3.2', @variant = 'B', @workload = 'range', @sql = @qr, @cache_state = 'cold';
EXEC bench.run_case @case_id = '3.2', @variant = 'B', @workload = 'range', @sql = @qr, @cache_state = 'warm';
EXEC sys.sp_executesql @bp, N'@n bigint OUTPUT', @n = @n OUTPUT;
EXEC bench.record_metric @case_id = '3.2', @variant = 'B', @metric = 'buffer_pages', @value = @n;
EXEC bench.run_case @case_id = '3.2', @variant = 'B', @workload = 'full',  @sql = @qf, @cache_state = 'cold';
EXEC bench.capture_plan @case_id = '3.2', @variant = 'B', @workload = 'range', @sql = @qr;
EXEC bench.capture_plan @case_id = '3.2', @variant = 'B', @workload = 'full',  @sql = @qf;
GO
