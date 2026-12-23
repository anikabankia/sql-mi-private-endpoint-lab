SET NOCOUNT ON;
CREATE TABLE #e (LogDate datetime, ProcessInfo nvarchar(100), Text nvarchar(max));
INSERT #e EXEC xp_readerrorlog 0;
SELECT LogDate, ProcessInfo, Text FROM #e WHERE LogDate > DATEADD(minute, -40, GETDATE()) AND (Text LIKE '%mirror%' OR Text LIKE '%availab%' OR Text LIKE '%endpoint%' OR Text LIKE '%connection%' OR Text LIKE '%certif%' OR Text LIKE '%error%' OR Text LIKE '%hadr%' OR Text LIKE '%milink%' OR Text LIKE '%login%') ORDER BY LogDate;
