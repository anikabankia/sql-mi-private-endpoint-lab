-- Run on SQL Server (sqlcmd -v MKPWD="..." SQLIP="10.60.1.10")
-- Prep per managed-instance-link-preparation + -configure-how-to-scripts + -extend-availability-group
SET NOCOUNT ON;
USE master;
IF NOT EXISTS (SELECT * FROM sys.symmetric_keys WHERE symmetric_key_id = 101)
    CREATE MASTER KEY ENCRYPTION BY PASSWORD = '$(MKPWD)';
GO
-- Certificate (doc sample uses EXPIRY_DATE '03/30/2025', which is in the past; use a future date)
DECLARE @cert_expiry_date varchar(max) = '12/31/2030';
DECLARE @n nvarchar(max) = N'Cert_' + @@SERVERNAME + N'_endpoint';
DECLARE @cmd nvarchar(max) = N'CREATE CERTIFICATE [' + @n + N'] WITH SUBJECT = ''Certificate for ' + @n + N''', EXPIRY_DATE = ''' + @cert_expiry_date + N'''';
IF NOT EXISTS (SELECT 1 FROM sys.certificates WHERE name = @n) EXEC sp_executesql @cmd;
GO
DECLARE @n nvarchar(max) = N'Cert_' + @@SERVERNAME + N'_endpoint';
DECLARE @cmd nvarchar(max) = N'CREATE ENDPOINT database_mirroring_endpoint STATE=STARTED AS TCP (LISTENER_PORT=5022, LISTENER_IP = ALL)
 FOR DATABASE_MIRRORING (ROLE=ALL, AUTHENTICATION = CERTIFICATE [' + @n + N'], ENCRYPTION = REQUIRED ALGORITHM AES)';
IF NOT EXISTS (SELECT 1 FROM sys.database_mirroring_endpoints) EXEC sp_executesql @cmd;
GO
SELECT name, type_desc, state_desc, role_desc, connection_auth_desc, is_encryption_enabled, encryption_algorithm_desc FROM sys.database_mirroring_endpoints;
GO
-- Test databases
DECLARE @i int = 1, @db sysname, @s nvarchar(max);
WHILE @i <= 3
BEGIN
  SET @db = N'LabDB0' + CAST(@i AS nvarchar(1));
  IF DB_ID(@db) IS NULL
  BEGIN
    SET @s = N'CREATE DATABASE ' + QUOTENAME(@db) + N'; ALTER DATABASE ' + QUOTENAME(@db) + N' SET RECOVERY FULL;';
    EXEC (@s);
    SET @s = N'USE ' + QUOTENAME(@db) + N'; CREATE TABLE dbo.t (id int IDENTITY PRIMARY KEY, payload nvarchar(100), created datetime2 DEFAULT sysutcdatetime()); INSERT dbo.t(payload) SELECT TOP (1000) CONVERT(nvarchar(100), NEWID()) FROM sys.all_objects;';
    EXEC (@s);
    SET @s = N'BACKUP DATABASE ' + QUOTENAME(@db) + N' TO DISK = N''C:\lab\' + @db + N'.bak'' WITH CHECKSUM, INIT, FORMAT;';
    EXEC (@s);
  END
  SET @i += 1;
END
GO
SELECT name, recovery_model_desc, state_desc FROM sys.databases WHERE name LIKE 'LabDB%';
GO
-- Enable multiple-database link mode (extend-availability-group: "Run the following command on every SQL Server replica")
EXEC sys.sp_multidb_milink 1;
GO
EXEC sys.sp_multidb_milink;
GO
-- Single-node AG, CLUSTER_TYPE = NONE, all DBs (step 4 of "Prepare for scripted link creation")
IF NOT EXISTS (SELECT 1 FROM sys.availability_groups WHERE name = N'LAB-SQL-AG')
BEGIN
  DECLARE @s nvarchar(max) = N'CREATE AVAILABILITY GROUP [LAB-SQL-AG]
WITH (CLUSTER_TYPE = NONE)
    FOR DATABASE [LabDB01], [LabDB02], [LabDB03]
    REPLICA ON N''' + @@SERVERNAME + N''' WITH (
        ENDPOINT_URL = ''TCP://$(SQLIP):5022'',
        AVAILABILITY_MODE = SYNCHRONOUS_COMMIT,
        FAILOVER_MODE = MANUAL,
        SEEDING_MODE = AUTOMATIC);';
  EXEC (@s);
END
GO
SELECT name, group_id, is_distributed, cluster_type_desc FROM sys.availability_groups;
GO
