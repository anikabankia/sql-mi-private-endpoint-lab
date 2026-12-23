# (a) Reproduce the MODIFY AVAILABILITY GROUP error with a mistyped MI AG name, via Invoke-Sqlcmd and sqlcmd.exe
param([string]$Dag='lab-sql-ag-dag', [string]$SqlAg='LAB-SQL-AG', [string]$WrongMiAg='labmi-dv-ag', [string]$Variant='wrong-mi-ag')
$ErrorActionPreference = 'Continue'
$out = "C:\lab\results\a-$Variant.txt"
New-Item -ItemType Directory -Force C:\lab\results | Out-Null
$q = "ALTER AVAILABILITY GROUP [$Dag] MODIFY AVAILABILITY GROUP ON '$SqlAg' WITH (AVAILABILITY_MODE = SYNCHRONOUS_COMMIT), '$WrongMiAg' WITH (AVAILABILITY_MODE = SYNCHRONOUS_COMMIT);"
function W($s) { Add-Content -Path $out -Value $s -Encoding UTF8 }
Set-Content -Path $out -Value "Statement: $q" -Encoding UTF8
function Dump($label, $msg) {
  W "[$label] Message: $msg"
  W "[$label] UTF-16 code units (hex): $((($msg.ToCharArray()) | ForEach-Object { '{0:X4}' -f [int]$_ }) -join ' ')"
}
# 1) Invoke-Sqlcmd from SqlServer module with -TrustServerCertificate (customer's tool)
Import-Module SqlServer -ErrorAction SilentlyContinue
$m = Get-Module SqlServer
W "SqlServer module: $($m.Version)  PS: $($PSVersionTable.PSVersion)"
try {
  Invoke-Sqlcmd -ServerInstance 'localhost' -TrustServerCertificate -Query $q -ErrorAction Stop | Out-Null
  W "[Invoke-Sqlcmd] succeeded (no error)"
} catch {
  $e = $_.Exception
  W "[Invoke-Sqlcmd] ExceptionType: $($e.GetType().FullName)"
  Dump 'Invoke-Sqlcmd' $e.Message
  $se = $e; while ($se -and -not ($se -is [Microsoft.Data.SqlClient.SqlException] -or $se.GetType().Name -eq 'SqlException')) { $se = $se.InnerException }
  if ($se) { foreach ($er in $se.Errors) { W "[Invoke-Sqlcmd SqlError] Number=$($er.Number) Class=$($er.Class) State=$($er.State) Line=$($er.LineNumber)"; Dump 'Invoke-Sqlcmd SqlError' $er.Message } }
}
# 1b) Invoke-Sqlcmd with -ErrorAction default (how the error prints to console)
$console = (Invoke-Sqlcmd -ServerInstance 'localhost' -TrustServerCertificate -Query $q 2>&1 | Out-String)
W "[Invoke-Sqlcmd console text] $console"
# 2) sqlcmd.exe (ODBC) - output as Unicode file to avoid console code-page translation
$tmp = "C:\lab\results\a-$Variant-sqlcmd.txt"
& sqlcmd -S localhost -E -C -u -Q $q -o $tmp
W "[sqlcmd.exe] exit=$LASTEXITCODE"
$t = [IO.File]::ReadAllText($tmp)
Dump 'sqlcmd.exe' $t.Trim()
# 3) Engine-level text captured in T-SQL (ERROR_MESSAGE as nvarchar + varbinary)
$qq = $q.Replace("'","''")
$tsql = "SET NOCOUNT ON; BEGIN TRY EXEC(N'$qq'); END TRY BEGIN CATCH SELECT ERROR_NUMBER() AS num, ERROR_SEVERITY() AS sev, ERROR_STATE() AS st, ERROR_MESSAGE() AS msg, CONVERT(varbinary(max), ERROR_MESSAGE()) AS msg_utf16_bytes; END CATCH"
$tmp2 = "C:\lab\results\a-$Variant-trycatch.txt"
& sqlcmd -S localhost -E -C -u -y 0 -Q $tsql -o $tmp2
W "[T-SQL TRY/CATCH] $([IO.File]::ReadAllText($tmp2))"
Get-Content $out
