-- E2E E0 (SQL Server): drop the old multi-DB link's DAG (MI side deleted via ARM first).
IF EXISTS (SELECT 1 FROM sys.availability_groups WHERE name = N'lab-sql-ag-dag') DROP AVAILABILITY GROUP [lab-sql-ag-dag];
GO
SELECT name, is_distributed FROM sys.availability_groups;
