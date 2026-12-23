# Download SQL Server 2022 CU28 (KB5125472, 16.0.4325.4) from Microsoft Download Center, verify SHA256, install silently.
$ErrorActionPreference = 'Stop'
$url  = 'https://download.microsoft.com/download/a89001cb-9c99-48d3-9f14-ded054b35fe4/SQLServer2022-KB5125472-x64.exe'
$sha  = '0C0FDE7858B349B476D2B667F399E707A67235F1C4AEDFD68564C3534192F686'
New-Item -ItemType Directory -Force C:\lab | Out-Null
$exe = 'C:\lab\SQLServer2022-KB5125472-x64.exe'
if (-not (Test-Path $exe)) { [Net.ServicePointManager]::SecurityProtocol = 'Tls12'; (New-Object Net.WebClient).DownloadFile($url, $exe) }
$h = (Get-FileHash $exe -Algorithm SHA256).Hash
"SHA256=$h"
if ($h -ne $sha) { throw "Hash mismatch" }
$p = Start-Process $exe -ArgumentList '/quiet','/IAcceptSQLServerLicenseTerms','/Action=Patch','/AllInstances' -Wait -PassThru
"ExitCode=$($p.ExitCode)"
Get-ChildItem 'C:\Program Files\Microsoft SQL Server\160\Setup Bootstrap\Log\Summary.txt' | Get-Content | Select-Object -First 30
