# Bootstrap: make NT AUTHORITY\SYSTEM (run-command identity) and a SQL login sysadmin via single-user mode,
# enable mixed auth, enable Always On (HADR_Enabled) and startup trace flags -T1800 -T9567 per managed-instance-link-preparation,
# open Windows Firewall 5022 in/out, restart SQL.
param([string]$SqlUser, [string]$SqlPassword)
$ErrorActionPreference = 'Stop'
$inst = 'HKLM:\SOFTWARE\Microsoft\Microsoft SQL Server\MSSQL16.MSSQLSERVER'
Stop-Service SQLSERVERAGENT -Force -ErrorAction SilentlyContinue
Stop-Service MSSQLSERVER -Force
Start-Process 'C:\Program Files\Microsoft SQL Server\MSSQL16.MSSQLSERVER\MSSQL\Binn\sqlservr.exe' -ArgumentList '-sMSSQLSERVER','-mSQLCMD' -WindowStyle Hidden
Start-Sleep 25
$pwEsc = $SqlPassword.Replace("'","''")
& sqlcmd -S . -E -b -Q "IF NOT EXISTS (SELECT 1 FROM sys.server_principals WHERE name='NT AUTHORITY\SYSTEM') CREATE LOGIN [NT AUTHORITY\SYSTEM] FROM WINDOWS; ALTER SERVER ROLE sysadmin ADD MEMBER [NT AUTHORITY\SYSTEM]; IF NOT EXISTS (SELECT 1 FROM sys.server_principals WHERE name='$SqlUser') CREATE LOGIN [$SqlUser] WITH PASSWORD='$pwEsc', CHECK_POLICY=OFF; ALTER SERVER ROLE sysadmin ADD MEMBER [$SqlUser];"
"sqlcmd exit: $LASTEXITCODE"
& sqlcmd -S . -E -Q "SHUTDOWN WITH NOWAIT" | Out-Null
Start-Sleep 10
Get-Process sqlservr -ErrorAction SilentlyContinue | Stop-Process -Force
# Mixed mode auth
Set-ItemProperty "$inst\MSSQLServer" -Name LoginMode -Value 2
# Always On (no WSFC; CLUSTER_TYPE = NONE AGs)
New-Item "$inst\MSSQLServer\HADR" -Force | Out-Null
Set-ItemProperty "$inst\MSSQLServer\HADR" -Name HADR_Enabled -Value 1 -Type DWord
# Startup trace flags
$p = Get-ItemProperty "$inst\MSSQLServer\Parameters"
$existing = $p.PSObject.Properties | Where-Object Name -like 'SQLArg*' | ForEach-Object Value
$n = ($p.PSObject.Properties | Where-Object Name -like 'SQLArg*').Count
foreach ($tf in '-T1800','-T9567') { if ($existing -notcontains $tf) { Set-ItemProperty "$inst\MSSQLServer\Parameters" -Name "SQLArg$n" -Value $tf; $n++ } }
# Windows firewall (doc uses -LocalPort for the outbound rule; outbound should really be RemotePort - add both)
New-NetFirewallRule -DisplayName "Allow TCP port 5022 inbound" -Direction Inbound -Profile Any -Action Allow -LocalPort 5022 -Protocol TCP -ErrorAction SilentlyContinue | Out-Null
New-NetFirewallRule -DisplayName "Allow TCP port 5022 outbound" -Direction Outbound -Profile Any -Action Allow -LocalPort 5022 -Protocol TCP -ErrorAction SilentlyContinue | Out-Null
New-NetFirewallRule -DisplayName "Allow TCP 5022,11000-11999 outbound remote" -Direction Outbound -Profile Any -Action Allow -RemotePort 5022,11000-11999,1433 -Protocol TCP -ErrorAction SilentlyContinue | Out-Null
New-NetFirewallRule -DisplayName "Allow TCP 1433 inbound" -Direction Inbound -Profile Any -Action Allow -LocalPort 1433 -Protocol TCP -ErrorAction SilentlyContinue | Out-Null
Start-Service MSSQLSERVER
Start-Service SQLSERVERAGENT
Set-Service SQLSERVERAGENT -StartupType Automatic
Start-Sleep 5
& sqlcmd -S . -E -W -Q "SET NOCOUNT ON; SELECT @@SERVERNAME srv, @@VERSION ver; SELECT SERVERPROPERTY('ProductUpdateLevel') cu, SERVERPROPERTY('ProductVersion') v, SERVERPROPERTY('IsHadrEnabled') hadr, IS_SRVROLEMEMBER('sysadmin') sa; DBCC TRACESTATUS WITH NO_INFOMSGS;"
