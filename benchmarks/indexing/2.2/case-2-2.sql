-- Case 2.2 – Exact duplicate index (Group 2)
-- A: ix_ln1 (last_name) + ix_ln2 (last_name) – identical.  B: only ix_ln1.
-- Workload: DELETE of person_id 1,000,001–1,100,000 (100,000 rows); cleanup re-inserts them from the generator. Warm.
USE IndexHealthBench;
GO
EXEC bench.clear_results @case_id = '2.2';
DECLARE @del nvarchar(max) = N'DELETE FROM person.big_person WHERE person_id BETWEEN 1000001 AND 1100000;';
DECLARE @restore nvarchar(max) = N'INSERT INTO person.big_person (person_id, first_name, last_name, email, city, note)
SELECT person_id, first_name, last_name, email, city, note
FROM bench.gen_person(1000001, 1100000);
EXEC bench.wait_ghosts_table @table = N''person.big_person'';';
DECLARE @v nvarchar(max) = N'SELECT person_id, last_name, email FROM person.big_person';
CREATE INDEX ix_ln1 ON person.big_person (last_name);
CREATE INDEX ix_ln2 ON person.big_person (last_name);
BACKUP LOG IndexHealthBench TO DISK = N'NUL';
EXEC bench.capture_index_state @case_id = '2.2', @variant = 'A', @table = N'person.big_person';
EXEC bench.run_case @case_id = '2.2', @variant = 'A', @sql = @del, @cleanup = @restore, @cache_state = 'warm';
EXEC bench.verify_result @case_id = '2.2', @variant = 'A', @workload = 'end-state', @sql = @v;
EXEC bench.capture_plan @case_id = '2.2', @variant = 'A', @sql = @del, @cleanup = @restore;
-- Duplicate finder on state A (works on any database); output kept as evidence in extra_metrics.
WITH idx AS
(
    SELECT
        i.object_id,
        i.index_id,
        i.name,
        key_cols = STUFF((SELECT N',' + c.name + CASE WHEN ic.is_descending_key = 1 THEN N' DESC' ELSE N'' END
                          FROM sys.index_columns AS ic
                          JOIN sys.columns AS c ON c.object_id = ic.object_id AND c.column_id = ic.column_id
                          WHERE ic.object_id = i.object_id AND ic.index_id = i.index_id AND ic.is_included_column = 0
                          ORDER BY ic.key_ordinal
                          FOR XML PATH('')), 1, 1, N''),
        incl_cols = STUFF((SELECT N',' + c.name
                           FROM sys.index_columns AS ic
                           JOIN sys.columns AS c ON c.object_id = ic.object_id AND c.column_id = ic.column_id
                           WHERE ic.object_id = i.object_id AND ic.index_id = i.index_id AND ic.is_included_column = 1
                           ORDER BY c.name
                           FOR XML PATH('')), 1, 1, N''),
        i.filter_definition
    FROM sys.indexes AS i
    WHERE i.type IN (1, 2)
      AND OBJECTPROPERTY(i.object_id, 'IsUserTable') = 1
)
INSERT INTO IndexBenchResults.dbo.extra_metrics (case_id, variant, metric, text_value)
SELECT '2.2', 'A', 'duplicate_found',
       OBJECT_SCHEMA_NAME(a.object_id) + N'.' + OBJECT_NAME(a.object_id) + N': ' + a.name + N' = ' + b.name + N' (' + a.key_cols + ISNULL(N' INCLUDE ' + a.incl_cols, N'') + N')'
FROM idx AS a
JOIN idx AS b
    ON  b.object_id = a.object_id
    AND b.index_id  > a.index_id
    AND b.key_cols  = a.key_cols
    AND ISNULL(b.incl_cols, N'') = ISNULL(a.incl_cols, N'')
    AND ISNULL(b.filter_definition, N'') = ISNULL(a.filter_definition, N'');
DROP INDEX ix_ln2 ON person.big_person;
EXEC bench.capture_index_state @case_id = '2.2', @variant = 'B', @table = N'person.big_person';
EXEC bench.run_case @case_id = '2.2', @variant = 'B', @sql = @del, @cleanup = @restore, @cache_state = 'warm';
EXEC bench.verify_result @case_id = '2.2', @variant = 'B', @workload = 'end-state', @sql = @v;
EXEC bench.capture_plan @case_id = '2.2', @variant = 'B', @sql = @del, @cleanup = @restore;
GO
