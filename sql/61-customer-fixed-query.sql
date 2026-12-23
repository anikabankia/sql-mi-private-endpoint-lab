SET NOCOUNT ON;
-- Customer's working query (transcribed from screenshot, 2026-12-09)
SELECT DAGName, DBName, LocalReplica, LocalRole, RemoteReplica, RemoteConnectionState, RemoteSyncHealth, DBLagSeconds
FROM (
    SELECT iar.group_id AS internal_group_id,
        ag.name AS DAGName,
        ar.replica_server_name AS LocalReplica,
        ars.role_desc AS LocalRole
    FROM sys.availability_groups ag
        JOIN sys.availability_replicas ar ON ag.group_id = ar.group_id
        JOIN sys.dm_hadr_internal_availability_replicas iar ON ar.replica_id = iar.distributed_availability_group_replica_id
        JOIN sys.dm_hadr_availability_replica_states ars ON iar.replica_id = ars.replica_id AND ars.is_local = 1
    WHERE ag.is_distributed = 1
) l
JOIN (
    SELECT iar.group_id AS internal_group_id,
        ar.replica_server_name AS RemoteReplica,
        DB_NAME(drs.database_id) AS DBName,
        ars.connected_state_desc AS RemoteConnectionState,
        ars.synchronization_health_desc AS RemoteSyncHealth,
        drs.secondary_lag_seconds AS DBLagSeconds
    FROM sys.availability_groups ag
        JOIN sys.availability_replicas ar ON ag.group_id = ar.group_id
        JOIN sys.dm_hadr_internal_availability_replicas iar ON ar.replica_id = iar.distributed_availability_group_replica_id
        JOIN sys.dm_hadr_availability_replica_states ars ON iar.replica_id = ars.replica_id AND ars.is_local = 0
        JOIN sys.dm_hadr_database_replica_states drs ON ars.replica_id = drs.replica_id
    WHERE ag.is_distributed = 1
) r ON l.internal_group_id = r.internal_group_id
ORDER BY DBName;
SELECT @@ROWCOUNT AS rows_returned;
