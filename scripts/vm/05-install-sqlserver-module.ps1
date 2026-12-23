[Net.ServicePointManager]::SecurityProtocol = 'Tls12'
Install-PackageProvider -Name NuGet -MinimumVersion 2.8.5.201 -Force | Out-Null
Set-PSRepository PSGallery -InstallationPolicy Trusted
Install-Module SqlServer -Scope AllUsers -Force -AllowClobber
Get-Module -ListAvailable SqlServer | ft Name,Version
