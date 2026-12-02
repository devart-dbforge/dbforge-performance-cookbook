-- SQL Server Index Health Benchmark 2027 – benchmark database, deterministic generator, tables.
-- Every column is derived arithmetically from the row number, so every reader gets identical data.
-- Loading takes 3–10 minutes.
USE master;
GO
IF DB_ID(N'IndexHealthBench') IS NOT NULL
BEGIN
    ALTER DATABASE IndexHealthBench SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE IndexHealthBench;
END;
GO
CREATE DATABASE IndexHealthBench
ON PRIMARY
(
    NAME = N'IndexHealthBench',
    FILENAME = N'/var/opt/mssql/data/IndexHealthBench.mdf',
    SIZE = 8GB,
    FILEGROWTH = 1GB
)
LOG ON
(
    NAME = N'IndexHealthBench_log',
    FILENAME = N'/var/opt/mssql/data/IndexHealthBench_log.ldf',
    SIZE = 8GB,
    FILEGROWTH = 1GB
);
GO
ALTER DATABASE IndexHealthBench SET RECOVERY FULL;
ALTER DATABASE IndexHealthBench SET COMPATIBILITY_LEVEL = 170;
ALTER DATABASE IndexHealthBench SET AUTO_CREATE_STATISTICS ON;
ALTER DATABASE IndexHealthBench SET AUTO_UPDATE_STATISTICS ON;
ALTER DATABASE IndexHealthBench SET QUERY_STORE = OFF;
GO
USE IndexHealthBench;
GO
-- Adaptive feedback features change the memory grant,
-- DOP and estimates of the same statement from one execution to the next (observed: grant 25–51 MB, spills
-- 0–805 pages, CPU 6.2–15.2 s for one INSERT). They are switched off so A and B are compared on stable plans.
ALTER DATABASE SCOPED CONFIGURATION SET ROW_MODE_MEMORY_GRANT_FEEDBACK = OFF;
ALTER DATABASE SCOPED CONFIGURATION SET BATCH_MODE_MEMORY_GRANT_FEEDBACK = OFF;
ALTER DATABASE SCOPED CONFIGURATION SET MEMORY_GRANT_FEEDBACK_PERCENTILE_GRANT = OFF;
ALTER DATABASE SCOPED CONFIGURATION SET MEMORY_GRANT_FEEDBACK_PERSISTENCE = OFF;
ALTER DATABASE SCOPED CONFIGURATION SET DOP_FEEDBACK = OFF;
ALTER DATABASE SCOPED CONFIGURATION SET CE_FEEDBACK = OFF;
ALTER DATABASE SCOPED CONFIGURATION SET CE_FEEDBACK_FOR_EXPRESSIONS = OFF;
GO
SELECT name, value FROM sys.database_scoped_configurations
WHERE name LIKE '%FEEDBACK%' OR name LIKE '%PERCENTILE%';
GO
CREATE SCHEMA sales;
GO
CREATE SCHEMA person;
GO
CREATE SCHEMA production;
GO
CREATE SCHEMA bench;
GO
CREATE OR ALTER FUNCTION bench.gen_orders (@from bigint, @to bigint)
RETURNS TABLE
AS
RETURN
SELECT
    order_id     = CAST(g.value AS int),
    customer_id  = CAST(1 + (g.value * 7919) % 100000 AS int),
    order_date   = DATEADD(MINUTE, CAST((g.value * 37) % 1576800 AS int), CAST('2023-01-01' AS datetime2(0))),
    order_status = CAST(CASE
                            WHEN g.value % 100 < 70 THEN 'C'
                            WHEN g.value % 100 < 90 THEN 'S'
                            WHEN g.value % 100 < 99 THEN 'P'
                            ELSE 'X'
                        END AS char(1)),
    total_amount = CAST(1 + ((g.value * 104729) % 100000) / 100.0 AS decimal(10, 2)),
    note         = CAST(CONCAT('Order note ', g.value) AS char(100))
FROM GENERATE_SERIES(@from, @to) AS g;
GO
CREATE OR ALTER FUNCTION bench.gen_person (@from bigint, @to bigint)
RETURNS TABLE
AS
RETURN
SELECT
    person_id  = CAST(g.value AS int),
    first_name = CAST(CONCAT('Name', g.value % 5000) AS varchar(50)),
    last_name  = CAST(CONCAT('Surname', (g.value * 7919) % 20000) AS varchar(50)),
    email      = CAST(CONCAT(CONVERT(char(32), HASHBYTES('MD5', CAST(g.value AS varchar(20))), 2), '@example.com') AS varchar(64)),
    city       = CAST(CONCAT('City', g.value % 300) AS varchar(50)),
    note       = CAST(CONCAT('Person note ', g.value) AS char(100))
FROM GENERATE_SERIES(@from, @to) AS g;
GO
CREATE OR ALTER FUNCTION bench.gen_products (@from bigint, @to bigint)
RETURNS TABLE
AS
RETURN
SELECT
    product_id = CAST(g.value AS int),
    name       = CAST(CONCAT(
                     CHOOSE(CAST(g.value % 10 AS int) + 1, 'Mountain', 'Road', 'Touring', 'City', 'Trail', 'Urban', 'Gravel', 'Kids', 'Cargo', 'Folding'),
                     '-',
                     RIGHT(CONCAT('0000000', (g.value * 7919) % 2000000), 7)) AS varchar(100)),
    list_price = CAST(10 + ((g.value * 104729) % 500000) / 100.0 AS decimal(10, 2)),
    note       = CAST(CONCAT('Product note ', g.value) AS char(100))
FROM GENERATE_SERIES(@from, @to) AS g;
GO
CREATE TABLE sales.big_orders
(
    order_id     int            NOT NULL CONSTRAINT pk_big_orders PRIMARY KEY CLUSTERED,
    customer_id  int            NOT NULL,
    order_date   datetime2(0)   NOT NULL,
    order_status char(1)        NOT NULL,
    total_amount decimal(10, 2) NOT NULL,
    note         char(100)      NOT NULL
);
CREATE TABLE person.big_person
(
    person_id  int          NOT NULL CONSTRAINT pk_big_person PRIMARY KEY CLUSTERED,
    first_name varchar(50)  NOT NULL,
    last_name  varchar(50)  NOT NULL,
    email      varchar(64)  NOT NULL,
    city       varchar(50)  NOT NULL,
    note       char(100)    NOT NULL
);
CREATE TABLE production.big_products
(
    product_id int            NOT NULL CONSTRAINT pk_big_products PRIMARY KEY CLUSTERED,
    name       varchar(100)   NOT NULL,
    list_price decimal(10, 2) NOT NULL,
    note       char(100)      NOT NULL
);
GO
INSERT INTO sales.big_orders WITH (TABLOCK) (order_id, customer_id, order_date, order_status, total_amount, note)
SELECT order_id, customer_id, order_date, order_status, total_amount, note
FROM bench.gen_orders(1, 5000000);
INSERT INTO person.big_person WITH (TABLOCK) (person_id, first_name, last_name, email, city, note)
SELECT person_id, first_name, last_name, email, city, note
FROM bench.gen_person(1, 2000000);
INSERT INTO production.big_products WITH (TABLOCK) (product_id, name, list_price, note)
SELECT product_id, name, list_price, note
FROM bench.gen_products(1, 2000000);
GO
CREATE TABLE sales.k_identity
(
    id           int IDENTITY(1, 1) NOT NULL CONSTRAINT pk_k_identity PRIMARY KEY CLUSTERED,
    customer_id  int            NOT NULL,
    order_date   datetime2(0)   NOT NULL,
    total_amount decimal(10, 2) NOT NULL,
    note         char(100)      NOT NULL
);
CREATE TABLE sales.k_guid
(
    id           uniqueidentifier NOT NULL CONSTRAINT pk_k_guid PRIMARY KEY CLUSTERED,
    customer_id  int              NOT NULL,
    order_date   datetime2(0)     NOT NULL,
    total_amount decimal(10, 2)   NOT NULL,
    note         char(100)        NOT NULL
);
GO
SELECT t = 'sales.big_orders', rows_loaded = COUNT_BIG(*) FROM sales.big_orders
UNION ALL
SELECT 'person.big_person', COUNT_BIG(*) FROM person.big_person
UNION ALL
SELECT 'production.big_products', COUNT_BIG(*) FROM production.big_products;
GO
