-- PE test: which IP addresses actually carry the link traffic (run on SQL Server, and on MI).
-- Shows the source/destination addresses a firewall would see on 5022 for the DAG.
SET NOCOUNT ON;
SELECT @@SERVERNAME AS server_name, SYSDATETIME() AS captured_at;
PRINT '== Connections on the database mirroring endpoint ==';
SELECT c.session_id, c.connect_time, c.net_transport, c.client_net_address, c.client_tcp_port, c.local_net_address, c.local_tcp_port, e.name AS endpoint_name
FROM sys.dm_exec_connections c JOIN sys.endpoints e ON e.endpoint_id = c.endpoint_id
WHERE e.type_desc = 'DATABASE_MIRRORING';
PRINT '== DAG replicas and endpoint URLs ==';
SELECT ag.name, ar.replica_server_name, ar.endpoint_url, ars.connected_state_desc, ars.last_connect_error_number, ars.last_connect_error_description, ars.last_connect_error_timestamp
FROM sys.availability_groups ag JOIN sys.availability_replicas ar ON ar.group_id = ag.group_id
LEFT JOIN sys.dm_hadr_availability_replica_states ars ON ars.replica_id = ar.replica_id
WHERE ag.is_distributed = 1;
