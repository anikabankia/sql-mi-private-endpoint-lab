IF EXISTS (SELECT 1 FROM sys.availability_groups WHERE name = N'$(DAG)') DROP AVAILABILITY GROUP [$(DAG)];
GO
SELECT name, is_distributed FROM sys.availability_groups;
