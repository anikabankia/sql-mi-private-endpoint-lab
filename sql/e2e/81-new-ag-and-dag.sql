-- E2E (SQL Server): new database + AG + DAG for a NEW link whose MI side is reached by FQDN (hosts file -> private endpoint).
SET NOCOUNT ON; USE master;
IF DB_ID(N'LabDB04') IS NULL
BEGIN
  CREATE DATABASE [LabDB04]; ALTER DATABASE [LabDB04] SET RECOVERY FULL;
  EXEC (N'USE [LabDB04]; CREATE TABLE dbo.t (id int IDENTITY PRIMARY KEY, payload nvarchar(100)); INSERT dbo.t(payload) SELECT TOP (100) CONVERT(nvarchar(100), NEWID()) FROM sys.all_objects;');
  BACKUP DATABASE [LabDB04] TO DISK = N'C:\lab\LabDB04.bak' WITH CHECKSUM, INIT, FORMAT;
END
GO
IF NOT EXISTS (SELECT 1 FROM sys.availability_groups WHERE name = N'LAB-SQL-AG2')
  EXEC (N'CREATE AVAILABILITY GROUP [LAB-SQL-AG2] WITH (CLUSTER_TYPE = NONE) FOR DATABASE [LabDB04]
   REPLICA ON N''' + @@SERVERNAME + N''' WITH (ENDPOINT_URL = ''TCP://10.60.1.10:5022'', AVAILABILITY_MODE = SYNCHRONOUS_COMMIT, FAILOVER_MODE = MANUAL, SEEDING_MODE = AUTOMATIC);');
GO
IF NOT EXISTS (SELECT 1 FROM sys.availability_groups WHERE name = N'$(DAG)')
CREATE AVAILABILITY GROUP [$(DAG)] WITH (DISTRIBUTED)
  AVAILABILITY GROUP ON
  N'LAB-SQL-AG2' WITH (LISTENER_URL = 'TCP://10.60.1.10:5022', AVAILABILITY_MODE = ASYNCHRONOUS_COMMIT, FAILOVER_MODE = MANUAL, SEEDING_MODE = AUTOMATIC, SESSION_TIMEOUT = 20),
  N'sqlmi-milink-multidb-lab_AG' WITH (LISTENER_URL = 'tcp://sqlmi-milink-multidb-lab.bc3880553191.database.windows.net:5022;Server=[sqlmi-milink-multidb-lab]', AVAILABILITY_MODE = ASYNCHRONOUS_COMMIT, FAILOVER_MODE = MANUAL, SEEDING_MODE = AUTOMATIC);
GO
SELECT ag.name, ag.is_distributed, ar.replica_server_name, ar.endpoint_url FROM sys.availability_groups ag JOIN sys.availability_replicas ar ON ar.group_id = ag.group_id ORDER BY ag.name;
