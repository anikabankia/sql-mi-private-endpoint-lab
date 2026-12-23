-- Coordinator/SME input: MI link names the MI-side AG <ManagedInstanceName>_AG. The first DAG (MI AG 'labmi-dv_ag') never
-- connected (ARM PUT returned 500 every time), so drop that SQL-side DAG metadata and recreate it with the same DAG name
-- and the convention MI AG name.
SET NOCOUNT ON;
USE master;
IF EXISTS (SELECT 1 FROM sys.availability_groups WHERE name = N'lab-sql-ag-dag') DROP AVAILABILITY GROUP [lab-sql-ag-dag];
GO
CREATE AVAILABILITY GROUP [lab-sql-ag-dag]
WITH (DISTRIBUTED)
    AVAILABILITY GROUP ON
    N'LAB-SQL-AG' WITH
    ( LISTENER_URL = 'TCP://10.60.1.10:5022', AVAILABILITY_MODE = ASYNCHRONOUS_COMMIT, FAILOVER_MODE = MANUAL, SEEDING_MODE = AUTOMATIC, SESSION_TIMEOUT = 20 ),
    N'sqlmi-milink-multidb-lab_AG' WITH
    ( LISTENER_URL = 'tcp://sqlmi-milink-multidb-lab.bc3880553191.database.windows.net:5022;Server=[sqlmi-milink-multidb-lab]',
      AVAILABILITY_MODE = ASYNCHRONOUS_COMMIT, FAILOVER_MODE = MANUAL, SEEDING_MODE = AUTOMATIC );
GO
SELECT ag.name, ag.group_id, ag.is_distributed, ar.replica_server_name, ar.endpoint_url FROM sys.availability_groups ag JOIN sys.availability_replicas ar ON ar.group_id = ag.group_id;
GO
