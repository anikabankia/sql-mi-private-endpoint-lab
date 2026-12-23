# Azure root CAs (azure-ca-details): DigiCert Global Root G2 + Microsoft RSA Root CA 2017 (doc minimum) + DigiCert Global Root CA + Microsoft ECC Root 2017
[Net.ServicePointManager]::SecurityProtocol = 'Tls12'
New-Item -ItemType Directory -Force C:\lab\certs | Out-Null
$c = @{
 'DigiCert Global Root G2' = 'https://cacerts.digicert.com/DigiCertGlobalRootG2.crt'
 'Microsoft RSA Root Certificate Authority 2017' = 'https://www.microsoft.com/pkiops/certs/Microsoft%20RSA%20Root%20Certificate%20Authority%202017.crt'
 'DigiCert Global Root CA' = 'https://cacerts.digicert.com/DigiCertGlobalRootCA.crt'
}
foreach ($k in $c.Keys) { (New-Object Net.WebClient).DownloadFile($c[$k], "C:\lab\certs\$k.crt"); "$k : $((Get-Item "C:\lab\certs\$k.crt").Length) bytes" }
