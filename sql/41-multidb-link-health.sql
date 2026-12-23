-- Proposed per-database health query for MULTI-DATABASE links (works on SQL Server and SQL MI in the lab).
-- In multi-DB mode the per-database rows in sys.dm_hadr_database_replica_states carry the group_id of an INTERNAL
-- per-database group (sys.dm_hadr_internal_availability_groups), whose distributed_availability_group_id is the DAG's
-- group_id in sys.availability_groups.
SET NOCOUNT ON;
SELECT dag.name AS link_name, DB_NAME(drs.database_id) AS db_name, drs.is_local, drs.is_primary_replica,
       iag.is_distributed AS internal_group_is_distributed,
       drs.synchronization_state_desc, drs.synchronization_health_desc,
       drs.last_hardened_lsn, drs.last_hardened_time, drs.secondary_lag_seconds,
       ars.connected_state_desc, ars.role_desc
FROM sys.dm_hadr_database_replica_states drs
JOIN sys.dm_hadr_internal_availability_groups iag ON iag.group_id = drs.group_id
JOIN sys.availability_groups dag ON dag.group_id = iag.distributed_availability_group_id AND dag.is_distributed = 1
LEFT JOIN sys.dm_hadr_availability_replica_states ars ON ars.replica_id = drs.replica_id AND ars.group_id = drs.group_id
ORDER BY link_name, db_name;
PRINT '== DAG-level replica health ==';
SELECT ag.name, ar.replica_server_name, ar.availability_mode_desc, ars.role_desc, ars.connected_state_desc, ars.synchronization_health_desc
FROM sys.availability_groups ag JOIN sys.availability_replicas ar ON ag.group_id=ar.group_id
LEFT JOIN sys.dm_hadr_availability_replica_states ars ON ars.replica_id=ar.replica_id
WHERE ag.is_distributed=1;
PRINT '== DAG and per-db group state ==';
SELECT gs.group_id, COALESCE(ag.name, iag.name) name, CASE WHEN ag.group_id IS NOT NULL THEN 'catalog' ELSE 'internal' END src, gs.primary_replica, gs.synchronization_health_desc
FROM sys.dm_hadr_availability_group_states gs LEFT JOIN sys.availability_groups ag ON ag.group_id = gs.group_id
LEFT JOIN sys.dm_hadr_internal_availability_groups iag ON iag.group_id = gs.group_id;
