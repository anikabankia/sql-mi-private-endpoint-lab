SET NOCOUNT ON;
PRINT '== Customer query (as in screenshot): drs.group_id = DAG group_id ==';
SELECT ag.name AS [Replication group], db.name AS [Database name], drs.database_id AS [Database ID],
       drs.group_id, drs.replica_id, drs.synchronization_state_desc AS [Sync state],
       drs.end_of_log_lsn AS [End of log LSN], drs.last_hardened_lsn AS [Last hardened LSN]
FROM sys.dm_hadr_database_replica_states drs
INNER JOIN sys.databases db ON db.database_id = drs.database_id
INNER JOIN sys.availability_groups ag ON drs.group_id = ag.group_id
WHERE ag.is_distributed = 1;
SELECT @@ROWCOUNT AS customer_query_rows;
PRINT '== Same columns, joined through the internal per-DB groups ==';
SELECT ag.name AS [Replication group], db.name AS [Database name], drs.database_id AS [Database ID],
       drs.group_id, drs.replica_id, drs.is_local, drs.synchronization_state_desc AS [Sync state],
       drs.end_of_log_lsn AS [End of log LSN], drs.last_hardened_lsn AS [Last hardened LSN]
FROM sys.dm_hadr_database_replica_states drs
INNER JOIN sys.databases db ON db.database_id = drs.database_id
INNER JOIN sys.dm_hadr_internal_availability_groups iag ON iag.group_id = drs.group_id
INNER JOIN sys.availability_groups ag ON ag.group_id = iag.distributed_availability_group_id
WHERE ag.is_distributed = 1
ORDER BY db.name, drs.is_local DESC;
SELECT @@ROWCOUNT AS fixed_query_rows;
