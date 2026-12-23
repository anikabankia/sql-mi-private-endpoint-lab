SET NOCOUNT ON;
PRINT '== sys.messages 19508 (all languages present) ==';
SELECT message_id, language_id, severity, is_event_logged, text FROM sys.messages WHERE message_id = 19508 AND language_id = 1033;
PRINT '== Neighbouring DAG/participant messages ==';
SELECT message_id, text FROM sys.messages WHERE language_id = 1033 AND message_id BETWEEN 19500 AND 19520 ORDER BY message_id;
PRINT '== FORMATMESSAGE(19508) with the expected arguments (what the text should look like) ==';
SELECT FORMATMESSAGE(19508, N'ALTER AVAILABILITY GROUP MODIFY AVAILABILITY GROUP', N'sqlmi-milink-multidb-lab-AG', N'lab-sql-ag-dag') AS formatted_expected;
PRINT '== DAG group_id and name ==';
SELECT name, group_id, CONVERT(varbinary(16), group_id) AS group_id_bytes, CONVERT(varbinary(256), name) AS name_bytes FROM sys.availability_groups;
PRINT '== Same mistake but against a DAG name that does not exist ==';
BEGIN TRY EXEC(N'ALTER AVAILABILITY GROUP [no-such-dag] MODIFY AVAILABILITY GROUP ON ''LAB-SQL-AG'' WITH (AVAILABILITY_MODE = SYNCHRONOUS_COMMIT), ''x'' WITH (AVAILABILITY_MODE = SYNCHRONOUS_COMMIT);'); END TRY
BEGIN CATCH SELECT ERROR_NUMBER() num, ERROR_MESSAGE() msg; END CATCH
PRINT '== Wrong SQL-side AG name (first participant) ==';
BEGIN TRY EXEC(N'ALTER AVAILABILITY GROUP [lab-sql-ag-dag] MODIFY AVAILABILITY GROUP ON ''LAB-SQL-AGX'' WITH (AVAILABILITY_MODE = SYNCHRONOUS_COMMIT), ''sqlmi-milink-multidb-lab_AG'' WITH (AVAILABILITY_MODE = SYNCHRONOUS_COMMIT);'); END TRY
BEGIN CATCH SELECT ERROR_NUMBER() num, ERROR_MESSAGE() msg, CONVERT(varbinary(max), ERROR_MESSAGE()) b; END CATCH
PRINT '== Repeat wrong MI AG name 3x: is the garbage stable? ==';
DECLARE @i int = 0;
WHILE @i < 3 BEGIN
 BEGIN TRY EXEC(N'ALTER AVAILABILITY GROUP [lab-sql-ag-dag] MODIFY AVAILABILITY GROUP ON ''LAB-SQL-AG'' WITH (AVAILABILITY_MODE = SYNCHRONOUS_COMMIT), ''sqlmi-milink-multidb-lab-AG'' WITH (AVAILABILITY_MODE = SYNCHRONOUS_COMMIT);'); END TRY
 BEGIN CATCH SELECT @i iter, RIGHT(CONVERT(varchar(max), CONVERT(varbinary(max), ERROR_MESSAGE()), 1), 60) tail_bytes; END CATCH
 SET @i += 1;
END
