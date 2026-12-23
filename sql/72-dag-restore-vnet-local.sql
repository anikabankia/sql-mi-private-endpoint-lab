-- PE test, undo step 4: put the DAG's MI replica back on the VNet-local endpoint (original value from sql/22).
ALTER AVAILABILITY GROUP [lab-sql-ag-dag] MODIFY AVAILABILITY GROUP ON N'sqlmi-milink-multidb-lab_AG'
  WITH (LISTENER_URL = 'tcp://sqlmi-milink-multidb-lab.bc3880553191.database.windows.net:5022;Server=[sqlmi-milink-multidb-lab]');
GO
SELECT ar.replica_server_name, ar.endpoint_url FROM sys.availability_groups ag JOIN sys.availability_replicas ar ON ar.group_id = ag.group_id WHERE ag.name = N'lab-sql-ag-dag';
