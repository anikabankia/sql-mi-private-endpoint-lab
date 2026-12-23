SET NOCOUNT ON;
DECLARE @n NVARCHAR(MAX) = N'Cert_' + @@SERVERNAME + N'_endpoint';
SELECT @n AS SQLServerCertName, CONVERT(varchar(max), CERTENCODED(CERT_ID(@n)), 1) AS SQLServerPublicKey;
