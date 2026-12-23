param([string]$Fqdn)
Resolve-DnsName $Fqdn | ft -auto Name,Type,IPAddress
foreach ($p in 1433,5022) { Test-NetConnection $Fqdn -Port $p | Select-Object ComputerName,RemoteAddress,RemotePort,TcpTestSucceeded | Format-List }
