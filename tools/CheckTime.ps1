#Requires -Version 5.1
<#
.SYNOPSIS
Compare the Windows host clock with a running Vagrant Linux guest.
.DESCRIPTION
Uses Vagrant-managed SSH and the lowest round-trip sample. Offset is host
minus guest. Half the round-trip time is a conservative uncertainty bound.
Does not start the VM or modify clocks. Run from a Vagrant project or supply
-ProjectPath. Exit codes: 0 within tolerance, 1 measurement error,
2 outside tolerance, 3 inconclusive (uncertainty overlaps tolerance).
.EXAMPLE
.\CheckTime.ps1 -ProjectPath C:\GitRepos\VAGRANT\oracle10-test
.EXAMPLE
.\CheckTime.ps1 -MachineName default -ToleranceSeconds 2 -Samples 5
#>
[CmdletBinding()]
param(
    [string]$ProjectPath = (Get-Location).Path,
    [ValidatePattern('^[a-zA-Z0-9_][a-zA-Z0-9_.-]*$')]
    [string]$MachineName = 'default',
    [ValidateRange(0.001,3600)] [double]$ToleranceSeconds = 2,
    [ValidateRange(1,20)] [int]$Samples = 5
)
$ErrorActionPreference = 'Stop'
$locationPushed = $false
$exitCode = 1
try {
    $project = (Resolve-Path -LiteralPath $ProjectPath).Path
    if (-not (Test-Path -LiteralPath (Join-Path $project 'Vagrantfile') -PathType Leaf)) {
        throw "Vagrantfile not found in $project"
    }
    $vagrant = (Get-Command vagrant -CommandType Application -ErrorAction Stop).Source
    Push-Location -LiteralPath $project
    $locationPushed = $true
    Write-Host 'Oracle VM Time Check'
    Write-Host "Project: $project"
    Write-Host "Machine: $MachineName"
    Write-Host "Tolerance: $ToleranceSeconds seconds"
    $measurements = @()
    for ($i = 1; $i -le $Samples; $i++) {
        $before = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()
        $timer = [Diagnostics.Stopwatch]::StartNew()
        $output = & $vagrant ssh $MachineName -c 'date -u +%s%3N'
        $sshExit = $LASTEXITCODE
        $timer.Stop()
        $after = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()
        if ($sshExit -ne 0) { throw "Vagrant SSH failed (exit $sshExit). Ensure the VM is running." }
        $lines = @($output | ForEach-Object { ([string]$_).Trim() } | Where-Object { $_ -match '^\d{13}$' })
        if ($lines.Count -ne 1) { throw 'Expected exactly one guest epoch timestamp in milliseconds.' }
        $guest = [long]::Parse($lines[0], [Globalization.CultureInfo]::InvariantCulture)
        $elapsed = $timer.Elapsed.TotalMilliseconds
        if ([Math]::Abs(($after - $before) - $elapsed) -gt 100) {
            throw 'Host wall clock changed during measurement; retry.'
        }
        $midpoint = $before + (($after - $before) / 2.0)
        $sample = [pscustomobject]@{
            OffsetMs = $midpoint - $guest
            RoundTripMs = $elapsed
            UncertaintyMs = ([Math]::Max($elapsed, ($after - $before)) / 2.0) + 2
            GuestEpochMs = $guest
            HostMidpointMs = $midpoint
        }
        $measurements += $sample
        Write-Host ('Sample {0}: offset {1:F1} ms; round trip {2:F1} ms' -f $i,$sample.OffsetMs,$elapsed)
    }
    $best = $measurements | Sort-Object RoundTripMs | Select-Object -First 1
    $limit = $ToleranceSeconds * 1000
    $absolute = [Math]::Abs($best.OffsetMs)
    Write-Host ''
    Write-Host ('Host UTC (midpoint): {0:yyyy-MM-dd HH:mm:ss.fff} UTC' -f [DateTimeOffset]::FromUnixTimeMilliseconds([long]$best.HostMidpointMs).UtcDateTime)
    Write-Host ('Guest UTC:           {0:yyyy-MM-dd HH:mm:ss.fff} UTC' -f [DateTimeOffset]::FromUnixTimeMilliseconds($best.GuestEpochMs).UtcDateTime)
    Write-Host ('Host - guest: {0:F1} ms (+/- {1:F1} ms measurement bound)' -f $best.OffsetMs,$best.UncertaintyMs)
    if (($absolute + $best.UncertaintyMs) -le $limit) {
        Write-Host 'PASS: Clock difference within tolerance.'
        $exitCode = 0
    } elseif (($absolute - $best.UncertaintyMs) -gt $limit) {
        Write-Host 'FAIL: Clock difference exceeds tolerance.'
        $exitCode = 2
    } else {
        Write-Host 'INCONCLUSIVE: SSH timing uncertainty overlaps tolerance. Retry or investigate latency.'
        $exitCode = 3
    }
} catch {
    Write-Host "ERROR: $($_.Exception.Message)" -ForegroundColor Red
    $exitCode = 1
} finally {
    if ($locationPushed) { Pop-Location }
}
exit $exitCode
