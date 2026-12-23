SET NOCOUNT ON;
SELECT @@VERSION v, SERVERPROPERTY('ProductUpdateType') put, SERVERPROPERTY('EngineEdition') ee;
SELECT name, group_id, is_distributed FROM sys.availability_groups;
CREATE TABLE #e (LogDate datetime, ProcessInfo nvarchar(100), Text nvarchar(max));
INSERT #e EXEC sp_readerrorlog 0;
SELECT TOP 60 LogDate, ProcessInfo, LEFT(Text, 400) Text FROM #e WHERE LogDate > DATEADD(minute,-60,GETDATE()) AND (Text LIKE '%availab%' OR Text LIKE '%lab-sql%' OR Text LIKE '%labmi%' OR Text LIKE '%mirror%' OR Text LIKE '%link%' OR Text LIKE '%error%' OR Text LIKE '%endpoint%') ORDER BY LogDate DESC;
