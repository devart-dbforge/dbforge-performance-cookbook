-- SQL Server Index Health Benchmark 2027 – restore the baseline before every case (1–3 minutes).
USE master;
GO
ALTER DATABASE IndexHealthBench SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
GO
RESTORE DATABASE IndexHealthBench
FROM DISK = N'/var/opt/mssql/backup/IndexHealthBench_base.bak'
WITH REPLACE, RECOVERY;
GO
ALTER DATABASE IndexHealthBench SET MULTI_USER;
GO
