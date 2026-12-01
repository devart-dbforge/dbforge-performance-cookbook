-- SQL Server Index Health Benchmark 2027 – results database.
-- Lives outside the benchmark database, so restoring the baseline never deletes measurements.
IF DB_ID(N'IndexBenchResults') IS NULL
    CREATE DATABASE IndexBenchResults;
GO
ALTER DATABASE IndexBenchResults SET RECOVERY SIMPLE;
GO
USE IndexBenchResults;
GO
DROP VIEW IF EXISTS dbo.compare_ab;
DROP VIEW IF EXISTS dbo.summary;
DROP TABLE IF EXISTS dbo.results;
DROP TABLE IF EXISTS dbo.index_state;
DROP TABLE IF EXISTS dbo.verify;
DROP TABLE IF EXISTS dbo.extra_metrics;
DROP TABLE IF EXISTS dbo.environment;
DROP TABLE IF EXISTS dbo.plans;
GO
CREATE TABLE dbo.results
(
    result_id      int IDENTITY(1, 1) NOT NULL CONSTRAINT pk_results PRIMARY KEY,
    case_id        varchar(10)    NOT NULL,
    variant        char(1)        NOT NULL,
    workload       varchar(30)    NOT NULL,
    cache_state    varchar(4)     NOT NULL,
    run_no         int            NOT NULL,
    duration_ms    decimal(18, 3) NOT NULL,   -- query_stats (µs) when available, otherwise ms_ticks (1 ms)
    cpu_ms         decimal(18, 3) NOT NULL,
    logical_reads  bigint         NOT NULL,
    physical_reads bigint         NOT NULL,
    log_bytes      bigint         NOT NULL,
    timer_source   varchar(12)    NOT NULL CONSTRAINT df_results_timer_source DEFAULT 'ticks',   -- 'query_stats' | 'ticks'
    duration_clock_ms decimal(18, 3) NULL,    -- SYSDATETIME() delta, reference only: ~4 ms steps, jumps when the host clock is adjusted
    cpu_clock_ms      bigint         NULL,    -- dm_exec_requests.cpu_time delta
    recorded_at   datetime2(3)   NOT NULL CONSTRAINT df_results_recorded_at DEFAULT SYSDATETIME()
);
CREATE TABLE dbo.index_state
(
    state_id                    int IDENTITY(1, 1) NOT NULL CONSTRAINT pk_index_state PRIMARY KEY,
    case_id                     varchar(10)    NOT NULL,
    variant                     char(1)        NOT NULL,
    table_name                  sysname        NOT NULL,
    index_name                  sysname        NULL,
    index_type                  nvarchar(60)   NOT NULL,
    index_depth                 tinyint        NULL,
    avg_fragmentation_percent   float          NULL,
    avg_page_space_used_percent float          NULL,
    page_count                  bigint         NULL,
    size_mb                     decimal(18, 2) NULL,
    record_count                bigint         NULL,
    ghost_record_count          bigint         NULL,
    recorded_at                 datetime2(3)   NOT NULL CONSTRAINT df_index_state_recorded_at DEFAULT SYSDATETIME()
);
CREATE TABLE dbo.verify
(
    verify_id      int IDENTITY(1, 1) NOT NULL CONSTRAINT pk_verify PRIMARY KEY,
    case_id        varchar(10)  NOT NULL,
    variant        char(1)      NOT NULL,
    workload       varchar(30)  NOT NULL,
    row_count      bigint       NOT NULL,
    checksum_value int          NULL,
    recorded_at    datetime2(3) NOT NULL CONSTRAINT df_verify_recorded_at DEFAULT SYSDATETIME()
);
CREATE TABLE dbo.extra_metrics
(
    metric_id   int IDENTITY(1, 1) NOT NULL CONSTRAINT pk_extra_metrics PRIMARY KEY,
    case_id     varchar(10)    NOT NULL,
    variant     char(1)        NOT NULL,
    metric      varchar(60)    NOT NULL,
    value       decimal(38, 4) NULL,
    text_value  nvarchar(400)  NULL,
    recorded_at datetime2(3)   NOT NULL CONSTRAINT df_extra_metrics_recorded_at DEFAULT SYSDATETIME()
);
CREATE TABLE dbo.environment
(
    environment_id       int IDENTITY(1, 1) NOT NULL CONSTRAINT pk_environment PRIMARY KEY,
    product_version      nvarchar(50)  NULL,
    product_update_level nvarchar(50)  NULL,
    edition              nvarchar(100) NULL,
    cpu_count            int           NULL,
    physical_memory_mb   bigint        NULL,
    max_server_memory_mb int           NULL,
    maxdop               int           NULL,
    cost_threshold       int           NULL,
    compatibility_level  int           NULL,
    recovery_model       nvarchar(60)  NULL,
    recorded_at          datetime2(3)  NOT NULL CONSTRAINT df_environment_recorded_at DEFAULT SYSDATETIME()
);
-- Actual execution plans captured by bench.capture_plan (one untimed execution per variant/workload).
CREATE TABLE dbo.plans
(
    plan_id     int IDENTITY(1, 1) NOT NULL CONSTRAINT pk_plans PRIMARY KEY,
    case_id     varchar(10)  NOT NULL,
    variant     char(1)      NOT NULL,
    workload    varchar(30)  NOT NULL,
    seq         int          NOT NULL,
    plan_xml    xml          NULL,
    recorded_at datetime2(3) NOT NULL CONSTRAINT df_plans_recorded_at DEFAULT SYSDATETIME()
);
GO
CREATE VIEW dbo.summary
AS
SELECT DISTINCT
    case_id,
    variant,
    workload,
    cache_state,
    runs                  = COUNT(*) OVER (PARTITION BY case_id, variant, workload, cache_state),
    median_ms             = PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY duration_ms)    OVER (PARTITION BY case_id, variant, workload, cache_state),
    min_ms                = MIN(duration_ms)                                             OVER (PARTITION BY case_id, variant, workload, cache_state),
    max_ms                = MAX(duration_ms)                                             OVER (PARTITION BY case_id, variant, workload, cache_state),
    median_cpu_ms         = PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY cpu_ms)         OVER (PARTITION BY case_id, variant, workload, cache_state),
    median_logical_reads  = PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY logical_reads)  OVER (PARTITION BY case_id, variant, workload, cache_state),
    median_physical_reads = PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY physical_reads) OVER (PARTITION BY case_id, variant, workload, cache_state),
    median_log_mb         = PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY log_bytes)      OVER (PARTITION BY case_id, variant, workload, cache_state) / 1048576.0
FROM dbo.results;
GO
CREATE VIEW dbo.compare_ab
AS
SELECT
    a.case_id,
    a.workload,
    a.cache_state,
    a_median_ms         = a.median_ms,
    b_median_ms         = b.median_ms,
    speedup_a_over_b    = a.median_ms / NULLIF(b.median_ms, 0),
    duration_change_pct = 100.0 * (b.median_ms - a.median_ms) / NULLIF(a.median_ms, 0),
    a_cpu_ms            = a.median_cpu_ms,
    b_cpu_ms            = b.median_cpu_ms,
    a_logical_reads     = a.median_logical_reads,
    b_logical_reads     = b.median_logical_reads,
    reads_ratio         = a.median_logical_reads / NULLIF(b.median_logical_reads, 0),
    a_physical_reads    = a.median_physical_reads,
    b_physical_reads    = b.median_physical_reads,
    a_log_mb            = a.median_log_mb,
    b_log_mb            = b.median_log_mb,
    log_change_pct      = 100.0 * (b.median_log_mb - a.median_log_mb) / NULLIF(a.median_log_mb, 0),
    a_spread_pct        = 100.0 * (a.max_ms - a.min_ms) / NULLIF(a.median_ms, 0),
    b_spread_pct        = 100.0 * (b.max_ms - b.min_ms) / NULLIF(b.median_ms, 0)
FROM dbo.summary AS a
JOIN dbo.summary AS b
    ON  b.case_id     = a.case_id
    AND b.workload    = a.workload
    AND b.cache_state = a.cache_state
WHERE a.variant = 'A'
  AND b.variant = 'B';
GO
