param([string]$PeIp, [string]$Fqdn)
# TCP tests from the SQL Server VM: private endpoint IP vs the MI's VNet-local endpoint, ports 1433 and 5022.
"== VNet-local endpoint $Fqdn =="
Resolve-DnsName $Fqdn | Where-Object Type -eq 'A' | Format-Table -AutoSize Name,IPAddress
foreach ($t in @(@{n='private endpoint';h=$PeIp}, @{n='VNet-local';h=$Fqdn})) {
  foreach ($p in 1433,5022) {
    $r = Test-NetConnection $t.h -Port $p -WarningAction SilentlyContinue
    "{0,-17} {1,-60} port {2}: TcpTestSucceeded={3}" -f $t.n, "$($t.h) ($($r.RemoteAddress))", $p, $r.TcpTestSucceeded
  }
}
