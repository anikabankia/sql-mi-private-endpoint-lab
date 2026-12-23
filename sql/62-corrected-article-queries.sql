SET NOCOUNT ON;
USE master;
DECLARE @link_name sysname = N'$(LINK)';
DECLARE @db_name   sysname = N'$(DB)';
PRINT '== Corrected: last hardened LSN (multi-database mode) ==';
SELECT
    ag.name                         AS [Link name],
    db.name                         AS [Database name],
    drs.database_id                 AS [Database ID],
    drs.is_local                    AS [Is local],
    drs.group_id,
    drs.replica_id,
    drs.synchronization_state_desc  AS [Sync state],
    drs.end_of_log_lsn              AS [End of log LSN],
    drs.last_hardened_lsn           AS [Last hardened LSN]
FROM sys.dm_hadr_database_replica_states drs
    INNER JOIN sys.databases db ON db.database_id = drs.database_id
    INNER JOIN sys.dm_hadr_internal_availability_groups iag ON iag.group_id = drs.group_id
    INNER JOIN sys.availability_groups ag ON ag.group_id = iag.distributed_availability_group_id
WHERE ag.is_distributed = 1 AND ag.name = @link_name AND db.name = @db_name;
PRINT '== Corrected: link health and latency, per database (run on the primary) ==';
SELECT
    ag.name                              AS [Link name],
    DB_NAME(drs.database_id)             AS [Database name],
    ars_l.role_desc                      AS [Link role],
    ars_r.connected_state_desc           AS [Link connected state],
    ars_r.synchronization_health_desc    AS [Link sync health],
    drs.secondary_lag_seconds            AS [Link replication latency (seconds)]
FROM sys.availability_groups ag
    JOIN sys.availability_replicas ar_l ON ar_l.group_id = ag.group_id
    JOIN sys.dm_hadr_internal_availability_replicas iar_l ON iar_l.distributed_availability_group_replica_id = ar_l.replica_id
    JOIN sys.dm_hadr_availability_replica_states ars_l ON ars_l.replica_id = iar_l.replica_id AND ars_l.is_local = 1
    JOIN sys.dm_hadr_internal_availability_replicas iar_r ON iar_r.group_id = iar_l.group_id AND iar_r.replica_id <> iar_l.replica_id
    JOIN sys.dm_hadr_availability_replica_states ars_r ON ars_r.replica_id = iar_r.replica_id AND ars_r.is_local = 0
    JOIN sys.dm_hadr_database_replica_states drs ON drs.replica_id = ars_r.replica_id
WHERE ag.is_distributed = 1 AND ag.name = @link_name
ORDER BY [Database name];
