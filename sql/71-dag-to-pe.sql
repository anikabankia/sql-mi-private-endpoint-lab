-- PE test, step 4 (SQL Server): point the DAG's MI replica at the PRIVATE ENDPOINT IP instead of the VNet-local FQDN.
-- Run with -v PEIP=10.60.2.x. Expect the MI replica to stay DISCONNECTED (5022 isn't served on the PE).
-- Undo with 72-dag-restore-vnet-local.sql.
ALTER AVAILABILITY GROUP [lab-sql-ag-dag] MODIFY AVAILABILITY GROUP ON N'sqlmi-milink-multidb-lab_AG'
  WITH (LISTENER_URL = 'tcp://$(PEIP):5022;Server=[sqlmi-milink-multidb-lab]');
GO
SELECT ar.replica_server_name, ar.endpoint_url FROM sys.availability_groups ag JOIN sys.availability_replicas ar ON ar.group_id = ag.group_id WHERE ag.name = N'lab-sql-ag-dag';
