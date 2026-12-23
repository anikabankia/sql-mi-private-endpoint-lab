SET NOCOUNT ON;
EXEC sys.sp_milink_check @dag_name = N'lab-sql-ag-dag';
GO
EXEC sys.sp_multidb_milink;
GO
DBCC TRACESTATUS WITH NO_INFOMSGS;
