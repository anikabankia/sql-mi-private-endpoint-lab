whoami
Get-Service MSSQL* | ft -auto Name,Status
& sqlcmd -S . -E -Q "SET NOCOUNT ON; SELECT @@VERSION; SELECT SERVERPROPERTY('ProductUpdateLevel') cu, SERVERPROPERTY('ProductVersion') v, IS_SRVROLEMEMBER('sysadmin') sa, SERVERPROPERTY('IsHadrEnabled') hadr" -W
Get-Command sqlcmd -All | ft -auto Source
Get-Module -ListAvailable SqlServer,SQLPS | ft -auto Name,Version,Path
