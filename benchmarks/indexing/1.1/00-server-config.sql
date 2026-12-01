-- SQL Server Index Health Benchmark 2027 – server configuration (run once per container)
EXEC sys.sp_configure N'show advanced options', 1;
RECONFIGURE;
EXEC sys.sp_configure N'max server memory (MB)', 8192;
EXEC sys.sp_configure N'max degree of parallelism', 4;
EXEC sys.sp_configure N'cost threshold for parallelism', 50;
RECONFIGURE;
GO
SELECT name, value_in_use
FROM sys.configurations
WHERE name IN (N'max server memory (MB)', N'max degree of parallelism', N'cost threshold for parallelism');
GO

