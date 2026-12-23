SET NOCOUNT ON;
-- Seeding finished for all DBs: disable TF 12381 (per docs) and take first log backups
DBCC TRACEOFF (12381, -1);
BACKUP LOG [LabDB01] TO DISK = N'C:\lab\LabDB01.trn' WITH INIT;
BACKUP LOG [LabDB02] TO DISK = N'C:\lab\LabDB02.trn' WITH INIT;
BACKUP LOG [LabDB03] TO DISK = N'C:\lab\LabDB03.trn' WITH INIT;
DBCC TRACESTATUS WITH NO_INFOMSGS;
