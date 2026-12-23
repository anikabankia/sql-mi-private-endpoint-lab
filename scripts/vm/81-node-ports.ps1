param([string]$Fqdn, [string]$PeIp, [string]$NodeIp)
foreach ($t in @(@{n='MI FQDN (resolves via hosts)';h=$Fqdn}, @{n='private endpoint IP';h=$PeIp}, @{n='MI node IP (direct)';h=$NodeIp})) {
  foreach ($p in 1433,5022,11002) {
    $r = Test-NetConnection $t.h -Port $p -WarningAction SilentlyContinue
    "{0,-30} {1,-62} port {2,-5}: TcpTestSucceeded={3}" -f $t.n, "$($t.h) ($($r.RemoteAddress))", $p, $r.TcpTestSucceeded
  }
}
