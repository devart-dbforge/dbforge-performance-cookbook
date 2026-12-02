-- SQL Server Index Health Benchmark 2027 – baseline backup (take once, after 02 and 03).
-- Contains data, generator functions and harness procedures; starts the log backup chain
-- required by BACKUP LOG in the harness.
USE master;
GO
BACKUP DATABASE IndexHealthBench
TO DISK = N'/var/opt/mssql/backup/IndexHealthBench_base.bak'
WITH INIT, COMPRESSION, CHECKSUM;
GO
RESTORE VERIFYONLY
FROM DISK = N'/var/opt/mssql/backup/IndexHealthBench_base.bak'
WITH CHECKSUM;
GO
