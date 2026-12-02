-- SQL Server Index Health Benchmark 2027 – measurement harness and helper procedures.
-- Cold cache: CHECKPOINT + DBCC DROPCLEANBUFFERS before each run.
-- Warm cache: one untimed run first, then N timed runs.
-- asis: no cache action and no warm-up (maintenance operations).
USE IndexHealthBench;
GO
CREATE OR ALTER PROCEDURE bench.run_case
    @case_id     varchar(10),
    @variant     char(1),
    @sql         nvarchar(max),
    @workload    varchar(30)   = 'main',
    @setup       nvarchar(max) = NULL,
    @cleanup     nvarchar(max) = NULL,
    @runs        int           = 5,
    @cache_state varchar(4)    = 'cold',
    @log_backup  bit           = 1
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @i    int = 0,
            @t0   datetime2(7),
            @t1   datetime2(7),
            @k0   bigint, @k1 bigint,
            @cpu0 bigint, @cpu1 bigint,
            @lr0  bigint, @lr1  bigint,
            @pr0  bigint, @pr1  bigint,
            @log0 bigint, @log1 bigint,
            @ec1  bigint, @qs_us bigint, @qs_cpu_us bigint;
    DECLARE @qs0 TABLE (plan_handle varbinary(64), statement_start_offset int, creation_time datetime, execution_count bigint);
    -- SYSDATETIME() and dm_exec_requests.cpu_time tick in
    -- ~4 ms steps on SQL Server on Linux, which zeroes sub-10 ms queries, and SYSDATETIME() is wall-clock time
    -- that jumps by up to hundreds of ms while the host clock is adjusted. When the statement is
    -- cached, duration and CPU are taken from sys.dm_exec_query_stats (last_elapsed_time / last_worker_time, µs);
    -- the entries executed in this run are found by comparing a snapshot taken before the run (new plan or higher
    -- execution_count), so no clock is involved. Otherwise (OPTION (RECOMPILE), procedure calls) duration comes from
    -- the monotonic sys.dm_os_sys_info.ms_ticks (1 ms) and CPU from dm_exec_requests.cpu_time ('ticks').
    -- timer_source records which one; duration_clock_ms keeps the SYSDATETIME() delta for reference only.
    IF @cache_state = 'warm'
    BEGIN
        IF @setup IS NOT NULL EXEC sys.sp_executesql @setup;
        EXEC sys.sp_executesql @sql;
        IF @cleanup IS NOT NULL EXEC sys.sp_executesql @cleanup;
    END;
    WHILE @i < @runs
    BEGIN
        SET @i += 1;
        IF @setup IS NOT NULL EXEC sys.sp_executesql @setup;
        IF @cache_state = 'cold'
        BEGIN
            CHECKPOINT;
            DBCC DROPCLEANBUFFERS WITH NO_INFOMSGS;
        END;
        DELETE FROM @qs0;
        INSERT INTO @qs0 (plan_handle, statement_start_offset, creation_time, execution_count)
        SELECT qs.plan_handle, qs.statement_start_offset, qs.creation_time, qs.execution_count
        FROM sys.dm_exec_query_stats AS qs
        CROSS APPLY sys.dm_exec_sql_text(qs.sql_handle) AS st
        WHERE st.text = @sql;
        SELECT @cpu0 = r.cpu_time, @lr0 = r.logical_reads, @pr0 = r.reads
        FROM sys.dm_exec_requests AS r
        WHERE r.session_id = @@SPID;
        SELECT @log0 = f.num_of_bytes_written
        FROM sys.dm_io_virtual_file_stats(DB_ID(), 2) AS f;
        SELECT @k0 = ms_ticks FROM sys.dm_os_sys_info;
        SET @t0 = SYSDATETIME();
        EXEC sys.sp_executesql @sql;
        SET @t1 = SYSDATETIME();
        SELECT @k1 = ms_ticks FROM sys.dm_os_sys_info;
        SELECT @cpu1 = r.cpu_time, @lr1 = r.logical_reads, @pr1 = r.reads
        FROM sys.dm_exec_requests AS r
        WHERE r.session_id = @@SPID;
        SELECT @log1 = f.num_of_bytes_written
        FROM sys.dm_io_virtual_file_stats(DB_ID(), 2) AS f;
        -- query_stats entries of this statement executed in this run: not in the snapshot (new or recompiled plan)
        -- or with a higher execution_count than in the snapshot
        SELECT @ec1 = COUNT(*), @qs_us = SUM(qs.last_elapsed_time), @qs_cpu_us = SUM(qs.last_worker_time)
        FROM sys.dm_exec_query_stats AS qs
        CROSS APPLY sys.dm_exec_sql_text(qs.sql_handle) AS st
        WHERE st.text = @sql
          AND NOT EXISTS (SELECT 1 FROM @qs0 AS s
                          WHERE s.plan_handle = qs.plan_handle
                            AND s.statement_start_offset = qs.statement_start_offset
                            AND s.creation_time = qs.creation_time
                            AND s.execution_count = qs.execution_count);
        INSERT INTO IndexBenchResults.dbo.results
            (case_id, variant, workload, cache_state, run_no, duration_ms, cpu_ms, logical_reads, physical_reads, log_bytes,
             timer_source, duration_clock_ms, cpu_clock_ms)
        VALUES
            (@case_id, @variant, @workload, @cache_state, @i,
             CASE WHEN @ec1 > 0 THEN @qs_us / 1000.0 ELSE @k1 - @k0 END,
             CASE WHEN @ec1 > 0 THEN @qs_cpu_us / 1000.0 ELSE @cpu1 - @cpu0 END,
             @lr1 - @lr0, @pr1 - @pr0, @log1 - @log0,
             CASE WHEN @ec1 > 0 THEN 'query_stats' ELSE 'ticks' END,
             DATEDIFF_BIG(MICROSECOND, @t0, @t1) / 1000.0,
             @cpu1 - @cpu0);
        IF @cleanup IS NOT NULL EXEC sys.sp_executesql @cleanup;
        IF @log_backup = 1
            BACKUP LOG IndexHealthBench TO DISK = N'NUL';
    END;
END;
GO
CREATE OR ALTER PROCEDURE bench.verify_result
    @case_id  varchar(10),
    @variant  char(1),
    @sql      nvarchar(max),
    @workload varchar(30) = 'main'
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @c bigint, @h int,
            @w nvarchar(max) = N'SELECT @c = COUNT_BIG(*), @h = CHECKSUM_AGG(BINARY_CHECKSUM(*)) FROM (' + @sql + N') AS q;';
    EXEC sys.sp_executesql @w, N'@c bigint OUTPUT, @h int OUTPUT', @c = @c OUTPUT, @h = @h OUTPUT;
    INSERT INTO IndexBenchResults.dbo.verify (case_id, variant, workload, row_count, checksum_value)
    VALUES (@case_id, @variant, @workload, @c, @h);
END;
GO
CREATE OR ALTER PROCEDURE bench.capture_index_state
    @case_id varchar(10),
    @variant char(1),
    @table   sysname
AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO IndexBenchResults.dbo.index_state
        (case_id, variant, table_name, index_name, index_type, index_depth,
         avg_fragmentation_percent, avg_page_space_used_percent, page_count, size_mb, record_count, ghost_record_count)
    SELECT
        @case_id, @variant, @table, i.name, ps.index_type_desc, ps.index_depth,
        ps.avg_fragmentation_in_percent, ps.avg_page_space_used_in_percent, ps.page_count,
        CAST(ps.page_count * 8 / 1024.0 AS decimal(18, 2)), ps.record_count, ps.ghost_record_count
    FROM sys.dm_db_index_physical_stats(DB_ID(), OBJECT_ID(@table), NULL, NULL, 'SAMPLED') AS ps
    JOIN sys.indexes AS i
        ON i.object_id = ps.object_id
       AND i.index_id  = ps.index_id
    WHERE ps.index_level = 0;
END;
GO
-- Expected plan capture:
-- runs the statement once more, outside the measured window, under an Extended Events session
-- and stores every actual plan it produced in IndexBenchResults.dbo.plans.
-- Works with OPTION (RECOMPILE); @setup/@cleanup let write workloads leave the data unchanged.
CREATE OR ALTER PROCEDURE bench.capture_plan
    @case_id  varchar(10),
    @variant  char(1),
    @sql      nvarchar(max),
    @workload varchar(30)   = 'main',
    @setup    nvarchar(max) = NULL,
    @cleanup  nvarchar(max) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @ddl nvarchar(max), @x xml;
    IF EXISTS (SELECT 1 FROM sys.server_event_sessions WHERE name = N'idxbench_plan')
        DROP EVENT SESSION idxbench_plan ON SERVER;
    SET @ddl = N'CREATE EVENT SESSION idxbench_plan ON SERVER
        ADD EVENT sqlserver.query_post_execution_showplan (WHERE sqlserver.session_id = ' + CAST(@@SPID AS nvarchar(10)) + N')
        ADD TARGET package0.ring_buffer (SET max_memory = 65536)
        WITH (MAX_DISPATCH_LATENCY = 1 SECONDS, EVENT_RETENTION_MODE = NO_EVENT_LOSS, STARTUP_STATE = OFF);';
    EXEC sys.sp_executesql @ddl;
    IF @setup IS NOT NULL EXEC sys.sp_executesql @setup;
    ALTER EVENT SESSION idxbench_plan ON SERVER STATE = START;
    EXEC sys.sp_executesql @sql;
    WAITFOR DELAY '00:00:03';
    SELECT @x = CAST(t.target_data AS xml)
    FROM sys.dm_xe_session_targets AS t
    JOIN sys.dm_xe_sessions AS s ON s.address = t.event_session_address
    WHERE s.name = N'idxbench_plan' AND t.target_name = N'ring_buffer';
    ALTER EVENT SESSION idxbench_plan ON SERVER STATE = STOP;
    DROP EVENT SESSION idxbench_plan ON SERVER;
    IF @cleanup IS NOT NULL EXEC sys.sp_executesql @cleanup;
    INSERT INTO IndexBenchResults.dbo.plans (case_id, variant, workload, seq, plan_xml)
    SELECT @case_id, @variant, @workload,
           ROW_NUMBER() OVER (ORDER BY e.n.value('@timestamp', 'datetime2')),
           e.n.query('(data[@name="showplan_xml"]/value/*)[1]')
    FROM @x.nodes('/RingBufferTarget/event') AS e(n);
END;
GO
CREATE OR ALTER PROCEDURE bench.record_metric
    @case_id    varchar(10),
    @variant    char(1),
    @metric     varchar(60),
    @value      decimal(38, 4) = NULL,
    @text_value nvarchar(400)  = NULL
AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO IndexBenchResults.dbo.extra_metrics (case_id, variant, metric, value, text_value)
    VALUES (@case_id, @variant, @metric, @value, @text_value);
END;
GO
CREATE OR ALTER PROCEDURE bench.clear_results
    @case_id varchar(10)
AS
BEGIN
    SET NOCOUNT ON;
    DELETE FROM IndexBenchResults.dbo.results       WHERE case_id = @case_id;
    DELETE FROM IndexBenchResults.dbo.index_state   WHERE case_id = @case_id;
    DELETE FROM IndexBenchResults.dbo.verify        WHERE case_id = @case_id;
    DELETE FROM IndexBenchResults.dbo.extra_metrics WHERE case_id = @case_id;
    DELETE FROM IndexBenchResults.dbo.plans         WHERE case_id = @case_id;
END;
GO
CREATE OR ALTER PROCEDURE bench.build_person_frag
AS
BEGIN
    SET NOCOUNT ON;
    DROP TABLE IF EXISTS person.big_person_frag;
    CREATE TABLE person.big_person_frag
    (
        person_id  int          NOT NULL CONSTRAINT pk_big_person_frag PRIMARY KEY CLUSTERED,
        first_name varchar(50)  NOT NULL,
        last_name  varchar(50)  NOT NULL,
        email      varchar(64)  NOT NULL,
        city       varchar(50)  NOT NULL,
        note       char(100)    NOT NULL
    );
    CREATE INDEX ix_big_person_frag_email ON person.big_person_frag (email);
    DECLARE @from bigint = 1;
    WHILE @from <= 2000000
    BEGIN
        INSERT INTO person.big_person_frag (person_id, first_name, last_name, email, city, note)
        SELECT person_id, first_name, last_name, email, city, note
        FROM bench.gen_person(@from, @from + 9999);
        SET @from += 10000;
        IF @from % 200000 = 1
            BACKUP LOG IndexHealthBench TO DISK = N'NUL';
    END;
END;
GO
CREATE OR ALTER PROCEDURE bench.wait_ghost_cleanup
    @table      sysname,
    @index      sysname,
    @max_wait_s int = 900
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @ghosts bigint = 1, @waited int = 0, @c bigint,
            @scan nvarchar(max) = N'SELECT @c = COUNT_BIG(*) FROM ' + @table + N' WITH (INDEX(' + QUOTENAME(@index) + N'));';
    WHILE @ghosts > 0 AND @waited < @max_wait_s
    BEGIN
        EXEC sys.sp_executesql @scan, N'@c bigint OUTPUT', @c = @c OUTPUT;
        WAITFOR DELAY '00:00:10';
        SET @waited += 10;
        SELECT @ghosts = SUM(ps.ghost_record_count)
        FROM sys.dm_db_index_physical_stats(DB_ID(), OBJECT_ID(@table), NULL, NULL, 'SAMPLED') AS ps;
    END;
    SELECT remaining_ghost_records = @ghosts, waited_seconds = @waited;
END;
GO
-- Used in the cleanup step of write workloads (outside the measured
-- window). Waits until the ghost cleanup task has removed the ghost records left by a cleanup DELETE in every
-- index of the table, so each measured run starts from the same physical state. Without it, consecutive
-- runs of Cases 2.1, 2.4 (write), 2.2 and 6.3 (write) drifted by 36–80 %.
CREATE OR ALTER PROCEDURE bench.wait_ghosts_table
    @table      sysname,
    @max_wait_s int = 300
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @ghosts bigint = 1, @waited int = 0;
    WHILE @waited <= @max_wait_s
    BEGIN
        SELECT @ghosts = ISNULL(SUM(ps.ghost_record_count), 0)
        FROM sys.dm_db_index_physical_stats(DB_ID(), OBJECT_ID(@table), NULL, NULL, 'SAMPLED') AS ps;
        IF @ghosts = 0 BREAK;
        WAITFOR DELAY '00:00:02';
        SET @waited += 2;
    END;
    IF @ghosts > 0
        RAISERROR('wait_ghosts_table: %I64d ghost records left on %s after %d s', 10, 1, @ghosts, @table, @waited) WITH NOWAIT;
END;
GO
CREATE OR ALTER PROCEDURE bench.load_keys
    @kind  varchar(10),
    @rows  int = 1000000,
    @batch int = 1000
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @from int = 1;
    WHILE @from <= @rows
    BEGIN
        IF @kind = 'identity'
            INSERT INTO sales.k_identity (customer_id, order_date, total_amount, note)
            SELECT customer_id, order_date, total_amount, note
            FROM bench.gen_orders(@from, @from + @batch - 1);
        ELSE
            INSERT INTO sales.k_guid (id, customer_id, order_date, total_amount, note)
            SELECT CAST(HASHBYTES('MD5', CAST(order_id AS varchar(20))) AS uniqueidentifier),
                   customer_id, order_date, total_amount, note
            FROM bench.gen_orders(@from, @from + @batch - 1);
        SET @from += @batch;
    END;
END;
GO
CREATE OR ALTER PROCEDURE bench.churn_cycle
    @cycle int
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE sales.big_orders
       SET order_date   = DATEADD(MINUTE, CAST((order_id * 53 + @cycle * 7919) % 1576800 AS int), CAST('2023-01-01' AS datetime2(0))),
           total_amount = total_amount + 1
     WHERE order_id % 50 = @cycle % 50;
    DELETE FROM sales.big_orders
     WHERE order_id % 100 = (@cycle + 50) % 100;
    INSERT INTO sales.big_orders (order_id, customer_id, order_date, order_status, total_amount, note)
    SELECT order_id, customer_id, order_date, order_status, total_amount, note
    FROM bench.gen_orders(5000001 + (@cycle - 1) * 50000, 5000000 + @cycle * 50000);
END;
GO
CREATE OR ALTER PROCEDURE bench.maint_none
AS
BEGIN
    SET NOCOUNT ON;
    RETURN;
END;
GO
CREATE OR ALTER PROCEDURE bench.maint_rebuild_all
AS
BEGIN
    SET NOCOUNT ON;
    ALTER INDEX ALL ON sales.big_orders REBUILD;
END;
GO
CREATE OR ALTER PROCEDURE bench.maint_stats_only
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE STATISTICS sales.big_orders;
END;
GO
-- The procedure records how many REBUILD/REORGANIZE
-- operations it ran (metrics rebuild_count / reorganize_count, case '5', variant 'T'),
-- instead of counting them manually in a separate session (Case 5.4).
CREATE OR ALTER PROCEDURE bench.maint_threshold
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @cmd nvarchar(max) = N'', @rebuilds int = 0, @reorgs int = 0;
    SELECT @cmd += CASE
                       WHEN ps.avg_fragmentation_in_percent > 30
                           THEN N'ALTER INDEX ' + QUOTENAME(i.name) + N' ON sales.big_orders REBUILD; '
                       WHEN ps.avg_fragmentation_in_percent > 5
                           THEN N'ALTER INDEX ' + QUOTENAME(i.name) + N' ON sales.big_orders REORGANIZE; '
                              + N'UPDATE STATISTICS sales.big_orders ' + QUOTENAME(i.name) + N'; '
                       ELSE N''
                   END,
           @rebuilds += CASE WHEN ps.avg_fragmentation_in_percent > 30 THEN 1 ELSE 0 END,
           @reorgs   += CASE WHEN ps.avg_fragmentation_in_percent > 5 AND ps.avg_fragmentation_in_percent <= 30 THEN 1 ELSE 0 END
    FROM sys.dm_db_index_physical_stats(DB_ID(), OBJECT_ID(N'sales.big_orders'), NULL, NULL, 'LIMITED') AS ps
    JOIN sys.indexes AS i
        ON i.object_id = ps.object_id
       AND i.index_id  = ps.index_id
    WHERE ps.page_count > 1000
      AND ps.alloc_unit_type_desc = N'IN_ROW_DATA'
      AND i.name IS NOT NULL;
    IF @cmd <> N''
        EXEC sys.sp_executesql @cmd;
    INSERT INTO IndexBenchResults.dbo.extra_metrics (case_id, variant, metric, value)
    VALUES ('5', 'T', 'rebuild_count', @rebuilds), ('5', 'T', 'reorganize_count', @reorgs);
END;
GO
CREATE OR ALTER PROCEDURE bench.run_strategy
    @variant  char(1),
    @strategy sysname,
    @cycles   int = 10
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @c          int = 0,
            @w          varchar(30),
            @m          nvarchar(400) = N'EXEC bench.' + QUOTENAME(@strategy) + N';',
            @q_range    nvarchar(max) = N'DECLARE @a int, @b datetime2(0); SELECT @a = order_id, @b = order_date FROM sales.big_orders WHERE order_date >= ''2024-06-01'' AND order_date < ''2024-06-08'';',
            @q_customer nvarchar(max) = N'DECLARE @a int, @t decimal(10, 2); SELECT @a = order_id, @t = total_amount FROM sales.big_orders WHERE customer_id = 4242;',
            @q_agg      nvarchar(max) = N'DECLARE @s decimal(38, 2); SELECT @s = SUM(total_amount) FROM sales.big_orders WHERE order_date >= ''2024-01-01'' AND order_date < ''2024-04-01'';';
    WHILE @c < @cycles
    BEGIN
        SET @c += 1;
        EXEC bench.churn_cycle @cycle = @c;
        SET @w = CONCAT('maint-', RIGHT(CONCAT('0', @c), 2));
        EXEC bench.run_case @case_id = '5', @variant = @variant, @workload = @w, @sql = @m, @runs = 1, @cache_state = 'asis';
        SET @w = CONCAT('cycle-', RIGHT(CONCAT('0', @c), 2));
        EXEC bench.run_case @case_id = '5', @variant = @variant, @workload = @w, @sql = @q_range, @runs = 3, @cache_state = 'cold';
    END;
    EXEC bench.run_case @case_id = '5', @variant = @variant, @workload = 'q-range',    @sql = @q_range,    @cache_state = 'cold';
    EXEC bench.run_case @case_id = '5', @variant = @variant, @workload = 'q-customer', @sql = @q_customer, @cache_state = 'cold';
    EXEC bench.run_case @case_id = '5', @variant = @variant, @workload = 'q-agg',      @sql = @q_agg,      @cache_state = 'cold';
    EXEC bench.capture_index_state @case_id = '5', @variant = @variant, @table = N'sales.big_orders';
END;
GO
INSERT INTO IndexBenchResults.dbo.environment
    (product_version, product_update_level, edition, cpu_count, physical_memory_mb,
     max_server_memory_mb, maxdop, cost_threshold, compatibility_level, recovery_model)
SELECT
    CAST(SERVERPROPERTY('ProductVersion') AS nvarchar(50)),
    CAST(SERVERPROPERTY('ProductUpdateLevel') AS nvarchar(50)),
    CAST(SERVERPROPERTY('Edition') AS nvarchar(100)),
    si.cpu_count,
    si.physical_memory_kb / 1024,
    (SELECT CAST(value_in_use AS int) FROM sys.configurations WHERE name = N'max server memory (MB)'),
    (SELECT CAST(value_in_use AS int) FROM sys.configurations WHERE name = N'max degree of parallelism'),
    (SELECT CAST(value_in_use AS int) FROM sys.configurations WHERE name = N'cost threshold for parallelism'),
    d.compatibility_level,
    d.recovery_model_desc
FROM sys.dm_os_sys_info AS si
CROSS JOIN sys.databases AS d
WHERE d.name = N'IndexHealthBench';
GO
