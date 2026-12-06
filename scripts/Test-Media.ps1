# Windows PowerShell 5.1+
$ErrorActionPreference = 'Stop'
try {
    $root = Split-Path -Parent $PSScriptRoot
    $manifest = Get-Content -Raw (Join-Path $root 'manifest.json') | ConvertFrom-Json
    $config = Get-Content -Raw (Join-Path $root 'vm-config.json') | ConvertFrom-Json
    $downloads = $config.downloadsPath
    if (-not [IO.Path]::IsPathRooted($downloads)) { $downloads = Join-Path $root $downloads }
    foreach ($asset in $manifest.media) {
        $path = Join-Path $downloads $asset.path
        $hash = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash
        if ($hash -ne $asset.sha256) { throw "SHA256 mismatch: $path" }
        Write-Host "Verified $($asset.name)"
    }
    exit 0
} catch { Write-Error $_ -ErrorAction Continue; exit 1 }
