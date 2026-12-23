param([string]$Mode, [string]$Ip, [string]$Name)
# add|remove a hosts-file entry so the MI FQDN resolves to the private endpoint (what a private DNS zone would do)
$h = "$env:windir\System32\drivers\etc\hosts"
$lines = Get-Content $h | Where-Object { $_ -notmatch [regex]::Escape($Name) }
if ($Mode -eq 'add') { $lines += "$Ip`t$Name" }
Set-Content -Path $h -Value $lines -Encoding ascii
ipconfig /flushdns | Out-Null
"hosts entries for ${Name}:"; Get-Content $h | Select-String ([regex]::Escape($Name))
Resolve-DnsName $Name | Where-Object Type -eq 'A' | Format-Table -AutoSize Name,IPAddress
