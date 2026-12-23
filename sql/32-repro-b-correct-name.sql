SET NOCOUNT ON;
PRINT '== BEFORE ==';
SELECT ag.name, ar.replica_server_name, ar.availability_mode_desc FROM sys.availability_groups ag JOIN sys.availability_replicas ar ON ag.group_id=ar.group_id WHERE ag.is_distributed=1;
PRINT '== MODIFY with correct MI AG name ==';
ALTER AVAILABILITY GROUP [lab-sql-ag-dag] MODIFY AVAILABILITY GROUP ON 'LAB-SQL-AG' WITH (AVAILABILITY_MODE = SYNCHRONOUS_COMMIT), 'sqlmi-milink-multidb-lab_AG' WITH (AVAILABILITY_MODE = SYNCHRONOUS_COMMIT);
SELECT @@ERROR AS error_after_modify;
WAITFOR DELAY '00:00:10';
PRINT '== AFTER (customer confirmation query) ==';
SELECT ag.name, ar.replica_server_name, ar.availability_mode_desc FROM sys.availability_groups ag JOIN sys.availability_replicas ar ON ag.group_id=ar.group_id WHERE ag.is_distributed=1;
PRINT '== AFTER: internal per-database replicas (do they inherit the mode?) ==';
SELECT iag.name AS internal_group_name, iar.replica_server_name, iar.availability_mode_desc, iar.endpoint_url FROM sys.dm_hadr_internal_availability_groups iag JOIN sys.dm_hadr_internal_availability_replicas iar ON iar.group_id = iag.group_id ORDER BY iag.group_id;
PRINT '== AFTER: per-db link state ==';
SELECT DB_NAME(drs.database_id) db, drs.group_id, drs.synchronization_state_desc, drs.synchronization_health_desc, drs.is_commit_participant
FROM sys.dm_hadr_database_replica_states drs JOIN sys.dm_hadr_internal_availability_groups iag ON iag.group_id = drs.group_id;
