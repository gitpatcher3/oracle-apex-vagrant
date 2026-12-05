#Requires -Version 5.1
[CmdletBinding()]
param([switch]$NonInteractive)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$results = New-Object 'System.Collections.Generic.List[object]'
function Add-Result($Name, $Status, $Detail) {
    $results.Add([pscustomobject]@{ Test=$Name; Status=$Status; Detail=$Detail })
}
function Invoke-Check($Name, [scriptblock]$Action) {
    try { & $Action; Add-Result $Name 'PASS' '' }
    catch { Add-Result $Name 'FAIL' $_.Exception.Message; Write-Host "ERROR: $($_.Exception.Message)" -ForegroundColor Red }
}
function Test-Clock {
    & $ps -NoProfile -File (Join-Path $root 'tools\CheckTime.ps1') -ProjectPath $root | Out-Host
    return $LASTEXITCODE
}
function Get-HostOffset {
    $samples = @(& w32tm.exe /stripchart /computer:time.cloudflare.com /dataonly /samples:5)
    $code = $LASTEXITCODE
    $samples | ForEach-Object { Write-Host $_ }
    if ($code -ne 0) { return $null }
    $values = @($samples | ForEach-Object {
        if ($_ -match '([+-]\d+[.,]\d+)s\s*$') {
            [double]::Parse($Matches[1].Replace(',','.'), [Globalization.CultureInfo]::InvariantCulture)
        }
    })
    if ($values.Count -ne 5) { return $null }
    $sorted = @($values | Sort-Object)
    if (($sorted[4] - $sorted[0]) -gt 0.5) { return $null }
    return $sorted[2]
}
Push-Location -LiteralPath $root
try {
    $vagrant = (Get-Command vagrant -CommandType Application).Source
    $ps = (Get-Command powershell.exe -CommandType Application).Source
    $curl = (Get-Command curl.exe -CommandType Application).Source
    $config = Get-Content -Raw -LiteralPath 'vm-config.json' | ConvertFrom-Json
    $manifest = Get-Content -Raw -LiteralPath 'manifest.json' | ConvertFrom-Json
    $checks = @('os-smoke','database-smoke','sqlcl-smoke','services-smoke','apex-smoke','ords-smoke')
    & $vagrant validate
    if ($LASTEXITCODE -ne 0) {
        Add-Result 'Configuration' 'FAIL' 'Vagrant validation failed'
        foreach ($name in (@('Clock') + $checks + @('Host TCP','Host HTTPS','Host HTTP'))) { Add-Result $name 'SKIP' 'Invalid configuration' }
    } else {
        Add-Result 'Configuration' 'PASS' ''
        Invoke-Check 'Clock' {
            $clock = Test-Clock
            if ($clock -eq 2) {
                Write-Host 'Clock mismatch: checking guest and Windows time sources.'
                & $vagrant ssh -c 'chronyc tracking; chronyc sources -v'
                & w32tm.exe /query /status
                $offset = Get-HostOffset
                if ($null -ne $offset -and [math]::Abs($offset) -gt 2) {
                    Write-Host "Windows differs from external NTP by $offset seconds. Resync affects the entire host."
                    if (-not $NonInteractive) {
                        $answer = Read-Host 'Attempt Windows clock resynchronisation (administrator approval may be required)? [y/N]'
                        if ($answer -match '^(y|yes)$') {
                            try {
                                $proc = Start-Process -FilePath (Join-Path $env:SystemRoot 'System32\w32tm.exe') -ArgumentList '/resync','/rediscover' -Verb RunAs -Wait -PassThru
                                Write-Host "Windows resync exit code: $($proc.ExitCode)"
                                if ($proc.ExitCode -eq 0) { Start-Sleep -Seconds 5 }
                            } catch { Write-Host "Resync not completed: $($_.Exception.Message)" }
                            $clock = Test-Clock
                        }
                    } else { Write-Host 'NonInteractive: no clock changes permitted.' }
                } else { Write-Host 'Host drift not established by external NTP samples; no correction offered.' }
            }
            if ($clock -ne 0) { throw "Clock verification did not pass (exit $clock)." }
        }
        foreach ($name in $checks) {
            Invoke-Check $name {
                & $vagrant provision --provision-with $name
                if ($LASTEXITCODE -ne 0) { throw "Guest smoke test failed (exit $LASTEXITCODE)." }
            }
        }
    $ports = @([int]$config.network.databasePort, [int]$config.network.httpsPort)
    $httpEnabled = $manifest.defaults.httpEnabled
    if ($null -ne $config.network.httpEnabled) { $httpEnabled = $config.network.httpEnabled }
    $httpPort = $manifest.defaults.httpPort
    if ($null -ne $config.network.httpPort) { $httpPort = $config.network.httpPort }
    if ($httpEnabled) { $ports += [int]$httpPort }
    foreach ($port in $ports) {
        Invoke-Check "Host TCP $port" {
        if (-not (Test-NetConnection -ComputerName 127.0.0.1 -Port $port -InformationLevel Quiet -WarningAction SilentlyContinue)) { throw "Host port $port unreachable." }
        $listeners = @(Get-NetTCPConnection -State Listen -LocalPort $port)
        if ($listeners.Count -eq 0 -or @($listeners | Where-Object { $_.LocalAddress -notin @('127.0.0.1','::1') }).Count -gt 0) { throw "Host port $port is not loopback-only." }
        Write-Host "PASS: Host TCP $port reachable and loopback-only"
        }
    }
    Invoke-Check 'Host HTTPS' {
    # Use the exported VM certificate explicitly, without modifying Windows trust.
    & $ps -NoProfile -File (Join-Path $PSScriptRoot 'Export-Certificate.ps1')
    if ($LASTEXITCODE -ne 0) { throw 'Certificate export failed.' }
    $lines = & $vagrant ssh -c 'sudo openssl x509 -in /opt/oracle/ords/certs/localhost.crt -noout -fingerprint -sha1'
    if ($LASTEXITCODE -ne 0) { throw 'Certificate fingerprint retrieval failed.' }
    $match = [regex]::Match(($lines -join "`n"), '(?im)^sha1 Fingerprint=([0-9A-F:]{59})\s*$')
    if (-not $match.Success) { throw 'Unexpected certificate fingerprint.' }
    $cert = Join-Path $root ('certificates\' + $match.Groups[1].Value.Replace(':','').ToUpperInvariant() + '.crt')
    # Export helper writes DER; curl CA files require PEM. Convert in a temporary file.
    $pem = [IO.Path]::GetTempFileName()
    try {
        $base64 = [Convert]::ToBase64String([IO.File]::ReadAllBytes($cert), [Base64FormattingOptions]::InsertLineBreaks)
        [IO.File]::WriteAllText($pem, "-----BEGIN CERTIFICATE-----`r`n$base64`r`n-----END CERTIFICATE-----`r`n", [Text.Encoding]::ASCII)
        $body = & $curl -fsS --noproxy '*' --max-time 20 --cacert $pem "https://localhost:$($config.network.httpsPort)/i/apex_version.txt"
        if ($LASTEXITCODE -ne 0 -or ($body -join "`n") -notmatch '^Oracle APEX Version:\s*26\.2\s*$') { throw 'Host HTTPS verification failed.' }
        Write-Host 'PASS: Host HTTPS and APEX static version (explicit VM certificate)'
    } finally { Remove-Item -LiteralPath $pem -Force }
    }
    if ($httpEnabled) {
        Invoke-Check 'Host HTTP' {
        $body = & $curl -fsS --noproxy '*' --max-time 20 "http://127.0.0.1:$httpPort/i/apex_version.txt"
        if ($LASTEXITCODE -ne 0 -or ($body -join "`n") -notmatch '^Oracle APEX Version:\s*26\.2\s*$') { throw 'Host HTTP verification failed.' }
        Write-Host 'PASS: Host HTTP enabled'
        }
    } else { Add-Result 'Host HTTP' 'SKIP' 'Disabled by configuration' }
    }
} catch { Add-Result 'Verification setup' 'FAIL' $_.Exception.Message }
finally { Pop-Location }
Write-Host "`nVM verification summary"
$results | Format-Table -AutoSize -Wrap | Out-Host
if (@($results | Where-Object Status -eq 'FAIL').Count -gt 0) {
    Write-Host 'VM SMOKE TESTS FAILED' -ForegroundColor Red
    exit 1
}
Write-Host 'VM SMOKE TESTS PASSED'
exit 0
