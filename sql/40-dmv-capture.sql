-- (c) Health-monitoring capture. Run on SQL Server and on SQL MI.
SET NOCOUNT ON;
PRINT '===== @@SERVERNAME / @@VERSION =====';
SELECT @@SERVERNAME AS server_name, @@VERSION AS version, SYSUTCDATETIME() AS captured_utc;
PRINT '===== sys.availability_groups =====';
SELECT * FROM sys.availability_groups;
PRINT '===== sys.availability_replicas =====';
SELECT * FROM sys.availability_replicas;
PRINT '===== sys.dm_hadr_availability_replica_states =====';
SELECT * FROM sys.dm_hadr_availability_replica_states;
PRINT '===== sys.dm_hadr_availability_group_states =====';
SELECT * FROM sys.dm_hadr_availability_group_states;
PRINT '===== sys.availability_databases_cluster =====';
SELECT * FROM sys.availability_databases_cluster;
PRINT '===== sys.dm_hadr_database_replica_states (all columns) =====';
SELECT DB_NAME(database_id) AS db_name, * FROM sys.dm_hadr_database_replica_states ORDER BY database_id, group_id;
PRINT '===== sys.dm_hadr_database_replica_cluster_states =====';
SELECT * FROM sys.dm_hadr_database_replica_cluster_states;
PRINT '===== sys.dm_hadr_internal_availability_groups (documented in extend-availability-group) =====';
BEGIN TRY EXEC('SELECT * FROM sys.dm_hadr_internal_availability_groups'); END TRY BEGIN CATCH SELECT ERROR_NUMBER() AS err, ERROR_MESSAGE() AS msg; END CATCH
PRINT '===== sys.dm_hadr_internal_availability_replicas =====';
BEGIN TRY EXEC('SELECT * FROM sys.dm_hadr_internal_availability_replicas'); END TRY BEGIN CATCH SELECT ERROR_NUMBER() AS err, ERROR_MESSAGE() AS msg; END CATCH
PRINT '===== Any system object whose name mentions internal/hadr/milink (discovery) =====';
SELECT SCHEMA_NAME(schema_id) s, name, type_desc FROM sys.all_objects
 WHERE (name LIKE 'dm_hadr%' OR name LIKE '%milink%' OR name LIKE '%internal_availability%' OR name LIKE 'availability%') ORDER BY name;
PRINT '===== Map every group_id seen in dm_hadr_database_replica_states to known catalogs =====';
SELECT DISTINCT DB_NAME(drs.database_id) AS db_name, drs.group_id, drs.replica_id, drs.is_local,
  ag.name AS ag_name_in_sys_availability_groups, ag.is_distributed,
  ar.replica_server_name AS replica_in_sys_availability_replicas,
  ars.role_desc AS ars_role, ars.connected_state_desc AS ars_connected
FROM sys.dm_hadr_database_replica_states drs
LEFT JOIN sys.availability_groups ag ON ag.group_id = drs.group_id
LEFT JOIN sys.availability_replicas ar ON ar.replica_id = drs.replica_id
LEFT JOIN sys.dm_hadr_availability_replica_states ars ON ars.replica_id = drs.replica_id AND ars.group_id = drs.group_id
ORDER BY db_name, drs.group_id;
PRINT '===== Customer test query: one link row per database? =====';
SELECT DB_NAME(database_id) AS db_name, group_id, synchronization_state_desc, synchronization_health_desc
FROM sys.dm_hadr_database_replica_states
WHERE group_id NOT IN (SELECT group_id FROM sys.availability_groups WHERE is_distributed = 0);
PRINT '===== Doc query (failover-how-to, LSN on SQL Server): join drs.group_id = ag.group_id WHERE is_distributed = 1 =====';
SELECT ag.name AS [Replication group], db.name AS [Database name], drs.database_id, drs.group_id, drs.replica_id,
  drs.synchronization_state_desc, drs.end_of_log_lsn, drs.last_hardened_lsn
FROM sys.dm_hadr_database_replica_states drs
JOIN sys.databases db ON db.database_id = drs.database_id
JOIN sys.availability_groups ag ON drs.group_id = ag.group_id
WHERE ag.is_distributed = 1;
PRINT '===== Doc query (failover-how-to, replication lag) =====';
SELECT ag.name [Link name], ars1.role_desc [Link role], ars2.connected_state_desc [Link connected state],
  ars2.synchronization_health_desc [Link sync health], drs.secondary_lag_seconds [Link replication latency (seconds)]
FROM sys.availability_groups ag
JOIN sys.dm_hadr_availability_replica_states ars1 ON ag.group_id = ars1.group_id
JOIN sys.dm_hadr_availability_replica_states ars2 ON ag.group_id = ars2.group_id
JOIN sys.dm_hadr_database_replica_states drs ON ars2.replica_id = drs.replica_id
WHERE ag.is_distributed = 1 AND ars1.is_local = 1 AND ars2.is_local = 0;
PRINT '===== sp_milink_check (CU28) =====';
BEGIN TRY EXEC('EXEC sys.sp_milink_check'); END TRY BEGIN CATCH SELECT ERROR_NUMBER() AS err, ERROR_MESSAGE() AS msg; END CATCH
