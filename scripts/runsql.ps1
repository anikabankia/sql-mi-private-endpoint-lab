<#
.SYNOPSIS
  Run a .sql file against the lab's SQL Server or SQL MI from a Windows laptop (no RDP needed).
  It sends the file to the SQL VM with "az vm run-command" and runs sqlcmd there.
  SQL Server: sqlcmd -S . -E on the VM. SQL MI: sqlcmd over the private VNet from the VM.

.EXAMPLE
  $env:SUBSCRIPTION_ID = '<subscription id>'
  .\scripts\runsql.ps1 -SqlFile .\sql\62-corrected-article-queries.sql -Target sqlserver -Var LINK=lab-sql-ag-dag,DB=LabDB01
  .\scripts\runsql.ps1 -SqlFile .\sql\62-corrected-article-queries.sql -Target mi        -Var LINK=lab-sql-ag-dag,DB=LabDB01

.NOTES
  For -Target mi it uses $env:MI_ADMIN_USER / $env:MI_ADMIN_PASSWORD, or prompts for them.
  The password is passed to sqlcmd on the VM as SQLCMDPASSWORD, not on the command line.
  Run-command returns at most about 4 KB of output; the lab queries fit.
#>
param(
  [Parameter(Mandatory)][string]$SqlFile,
  [ValidateSet('sqlserver','mi')][string]$Target = 'sqlserver',
  [string[]]$Var = @(),
  [string]$ResourceGroup = 'rg-milink-multidb-lab',
  [string]$VmName = 'vm-sql2022-lab',
  [string]$MiHost = 'sqlmi-milink-multidb-lab.bc3880553191.database.windows.net',
  [string]$OutFile
)
$ErrorActionPreference = 'Stop'
if (-not $env:SUBSCRIPTION_ID) { throw 'Set $env:SUBSCRIPTION_ID first.' }
az account set --subscription $env:SUBSCRIPTION_ID | Out-Null

function B64([byte[]]$b) { [Convert]::ToBase64String($b) }
$sqlB64 = B64 ([IO.File]::ReadAllBytes((Resolve-Path $SqlFile)))

if ($Target -eq 'mi') {
  if (-not $env:MI_ADMIN_USER) { $env:MI_ADMIN_USER = Read-Host 'SQL MI admin login' }
  if (-not $env:MI_ADMIN_PASSWORD) {
    $s = Read-Host 'SQL MI admin password' -AsSecureString
    $env:MI_ADMIN_PASSWORD = [Runtime.InteropServices.Marshal]::PtrToStringBSTR([Runtime.InteropServices.Marshal]::SecureStringToBSTR($s))
  }
  $conn = "-S '$MiHost' -U '$($env:MI_ADMIN_USER.Replace("'","''"))' -C"
  $pwB64 = B64 ([Text.Encoding]::UTF8.GetBytes($env:MI_ADMIN_PASSWORD))
} else {
  $conn = "-S . -E"
  $pwB64 = ''
}
$vars = ($Var | ForEach-Object { "-v '$($_.Replace("'","''"))'" }) -join ' '

# ---- VM-side script (template) ----
$template = @'
$ErrorActionPreference = 'Continue'
$f = Join-Path $env:TEMP ('q_' + [guid]::NewGuid().ToString() + '.sql')
[IO.File]::WriteAllBytes($f, [Convert]::FromBase64String('__SQLB64__'))
if ('__PWB64__') { $env:SQLCMDPASSWORD = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String('__PWB64__')) }
& sqlcmd __CONN__ -W -s '|' -I -i $f __VARS__ 2>&1 | Out-String -Width 4000
$env:SQLCMDPASSWORD = $null
Remove-Item $f -Force
'@
# ---- end template ----
$inner = $template.Replace('__SQLB64__', $sqlB64).Replace('__PWB64__', $pwB64).Replace('__CONN__', $conn).Replace('__VARS__', $vars)

$tmp = Join-Path ([IO.Path]::GetTempPath()) ('runsql_' + [guid]::NewGuid().ToString() + '.ps1')
Set-Content -Path $tmp -Value $inner -Encoding UTF8
try {
  Write-Host "Running $SqlFile on $Target via $VmName (30-60 s)..."
  $out = az vm run-command invoke -g $ResourceGroup -n $VmName --command-id RunPowerShellScript --scripts "@$tmp" --query "value[0].message" -o tsv
} finally { Remove-Item $tmp -Force }
$out
if ($OutFile) { $out | Set-Content -Path $OutFile -Encoding UTF8; Write-Host "Saved to $OutFile" }
