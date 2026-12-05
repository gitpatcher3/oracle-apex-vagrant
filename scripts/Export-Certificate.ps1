[CmdletBinding()]
param([switch]$Trust)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Push-Location $root
try {
    $lines = & vagrant ssh -c 'sudo cat /opt/oracle/ords/certs/localhost.crt'
    if ($LASTEXITCODE -ne 0) { throw 'Certificate retrieval failed' }
    $pem = [regex]::Match(($lines -join "`n"), '(?s)-----BEGIN CERTIFICATE-----\s*([A-Za-z0-9+/=\s]+)-----END CERTIFICATE-----')
    if (-not $pem.Success) { throw 'No public certificate returned' }
    $bytes = [Convert]::FromBase64String($pem.Groups[1].Value)
    $cert = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2 -ArgumentList (,$bytes)
    $sha = [System.Security.Cryptography.SHA256]::Create()
    try { $fingerprint = [BitConverter]::ToString($sha.ComputeHash($cert.RawData)).Replace('-', ':') } finally { $sha.Dispose() }
    $dir = Join-Path $root 'certificates'
    New-Item -ItemType Directory -Path $dir -Force | Out-Null
    $path = Join-Path $dir ($cert.Thumbprint + '.crt')
    [IO.File]::WriteAllBytes($path, $cert.RawData)
    Write-Host "Public certificate: $path"
    Write-Host "SHA256: $fingerprint"
    Write-Host "Expires: $($cert.NotAfter)"
    if ($Trust) {
        Write-Host 'Compare SHA256 with the fingerprint printed by the services provisioner.'
        Write-Host 'Trust applies to your Windows user account, not just this VM.'
        if ((Read-Host 'Type TRUST to import into CurrentUser Root') -ceq 'TRUST') {
            Import-Certificate -FilePath $path -CertStoreLocation 'Cert:\CurrentUser\Root' | Out-Null
            Write-Host "Trusted certificate thumbprint: $($cert.Thumbprint)"
            Write-Host "To remove: Remove-Item 'Cert:\CurrentUser\Root\$($cert.Thumbprint)'"
        } else { Write-Host 'Trust not changed' }
    }
} finally { Pop-Location }
