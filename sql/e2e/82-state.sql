-- E2E (SQL Server): DAG replica connection state + recent HADR errors in the errorlog
SET NOCOUNT ON;
SELECT SYSDATETIME() AS captured_at;
SELECT ag.name, ar.replica_server_name, ar.endpoint_url, ars.role_desc, ars.connected_state_desc, ars.synchronization_health_desc,
       ars.last_connect_error_number, ars.last_connect_error_description, ars.last_connect_error_timestamp
FROM sys.availability_groups ag JOIN sys.availability_replicas ar ON ar.group_id = ag.group_id
LEFT JOIN sys.dm_hadr_availability_replica_states ars ON ars.replica_id = ar.replica_id
WHERE ag.is_distributed = 1;
SELECT c.connect_time, c.client_net_address, c.local_net_address, c.local_tcp_port FROM sys.dm_exec_connections c JOIN sys.endpoints e ON e.endpoint_id = c.endpoint_id WHERE e.type_desc = 'DATABASE_MIRRORING';
CREATE TABLE #log (LogDate datetime, ProcessInfo nvarchar(100), Text nvarchar(max));
INSERT #log EXEC sys.xp_readerrorlog 0, 1;
SELECT TOP (25) LogDate, LEFT(Text, 300) AS Text FROM #log
WHERE LogDate > DATEADD(minute, -$(MINS), GETDATE())
  AND (Text LIKE '%availability%' OR Text LIKE '%mirroring%' OR Text LIKE '%connection%' OR Text LIKE '%35206%' OR Text LIKE '%1474%' OR Text LIKE '%timeout%' OR Text LIKE '%LabDB04%')
ORDER BY LogDate DESC;
