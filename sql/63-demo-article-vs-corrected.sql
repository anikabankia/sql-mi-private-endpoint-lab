SET NOCOUNT ON;
PRINT '===== 1. ARTICLE: last hardened LSN (expect 0 rows) =====';
SELECT ag.name AS [Replication group], db.name AS [Database name], drs.synchronization_state_desc AS [Sync state], drs.last_hardened_lsn AS [Last hardened LSN]
FROM sys.dm_hadr_database_replica_states drs
JOIN sys.databases db ON db.database_id = drs.database_id
JOIN sys.availability_groups ag ON drs.group_id = ag.group_id
WHERE ag.is_distributed = 1;
SELECT @@ROWCOUNT AS article_lsn_rows;
PRINT '===== 1. CORRECTED: last hardened LSN =====';
SELECT ag.name AS [Replication group], db.name AS [Database name], drs.synchronization_state_desc AS [Sync state], drs.last_hardened_lsn AS [Last hardened LSN]
FROM sys.dm_hadr_database_replica_states drs
JOIN sys.databases db ON db.database_id = drs.database_id
JOIN sys.dm_hadr_internal_availability_groups iag ON iag.group_id = drs.group_id
JOIN sys.availability_groups ag ON ag.group_id = iag.distributed_availability_group_id
WHERE ag.is_distributed = 1;
SELECT @@ROWCOUNT AS corrected_lsn_rows;
PRINT '===== 2. ARTICLE: link health and latency (expect 0 rows) =====';
SELECT ag.name [Link name], ars1.role_desc [Link role], ars2.connected_state_desc [Link connected state],
       ars2.synchronization_health_desc [Link sync health], drs.secondary_lag_seconds [Latency (s)]
FROM sys.availability_groups ag
JOIN sys.dm_hadr_availability_replica_states ars1 ON ag.group_id = ars1.group_id
JOIN sys.dm_hadr_availability_replica_states ars2 ON ag.group_id = ars2.group_id
JOIN sys.dm_hadr_database_replica_states drs ON ars2.replica_id = drs.replica_id
WHERE ag.is_distributed = 1 AND ars1.is_local = 1 AND ars2.is_local = 0;
SELECT @@ROWCOUNT AS article_health_rows;
PRINT '===== 2. CORRECTED: link health and latency (rows on the primary) =====';
SELECT ag.name [Link name], DB_NAME(drs.database_id) [Database name], ars_l.role_desc [Link role],
       ars_r.connected_state_desc [Link connected state], ars_r.synchronization_health_desc [Link sync health], drs.secondary_lag_seconds [Latency (s)]
FROM sys.availability_groups ag
JOIN sys.availability_replicas ar_l ON ar_l.group_id = ag.group_id
JOIN sys.dm_hadr_internal_availability_replicas iar_l ON iar_l.distributed_availability_group_replica_id = ar_l.replica_id
JOIN sys.dm_hadr_availability_replica_states ars_l ON ars_l.replica_id = iar_l.replica_id AND ars_l.is_local = 1
JOIN sys.dm_hadr_internal_availability_replicas iar_r ON iar_r.group_id = iar_l.group_id AND iar_r.replica_id <> iar_l.replica_id
JOIN sys.dm_hadr_availability_replica_states ars_r ON ars_r.replica_id = iar_r.replica_id AND ars_r.is_local = 0
JOIN sys.dm_hadr_database_replica_states drs ON drs.replica_id = ars_r.replica_id
WHERE ag.is_distributed = 1
ORDER BY [Database name];
SELECT @@ROWCOUNT AS corrected_health_rows;
