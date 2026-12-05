#Requires -Version 5.1
[CmdletBinding()]
param([string]$ProjectPath = (Get-Location).Path,
      [switch]$NonInteractive)
$ErrorActionPreference = 'Stop'
function Measure-Clock {
    & $ps -NoProfile -File (Join-Path $PSScriptRoot 'CheckTime.ps1') -ProjectPath $project | Out-Host
    return $LASTEXITCODE
}
function Get-HostOffset {
    $lines = @(& w32tm.exe /stripchart /computer:time.cloudflare.com /dataonly /samples:5 /period:1)
    $code = $LASTEXITCODE
    $lines | Out-Host
    if ($code -ne 0) { return $null }
    $values = @($lines | ForEach-Object {
        if ($_ -match '([+-]\d+[.,]\d+)s\s*$') {
            [double]::Parse($Matches[1].Replace(',','.'), [Globalization.CultureInfo]::InvariantCulture)
        }
    } | Sort-Object)
    if ($values.Count -ne 5 -or ($values[4]-$values[0]) -gt 0.5) { return $null }
    return $values[2]
}
function Confirm-Change([string]$Prompt) {
    if ($NonInteractive) { return $false }
    return ((Read-Host "$Prompt [y/N]") -match '^(y|yes)$')
}
$code = 1
$pushed = $false
try {
    $project = (Resolve-Path -LiteralPath $ProjectPath).Path
    $ps = (Get-Command powershell.exe -CommandType Application).Source
    $vagrant = (Get-Command vagrant -CommandType Application).Source
    Push-Location -LiteralPath $project
    $pushed = $true
    $code = Measure-Clock
    if ($code -eq 3) { $code = Measure-Clock }
    if ($code -eq 2) {
        & $vagrant ssh -c 'chronyc tracking; chronyc sources -v' | Out-Host
        & w32tm.exe /query /status | Out-Host
        $offset = Get-HostOffset
        if ($null -eq $offset) {
            Write-Warning 'External host time evidence unavailable or inconsistent; no correction offered.'
        } elseif ([math]::Abs($offset) -gt 2) {
            Write-Warning "Host differs from external NTP by $offset seconds. Resync affects the entire Windows host."
            if (Confirm-Change 'Attempt Windows resync (administrator approval may be required)?') {
                try {
                    $proc = Start-Process -FilePath (Join-Path $env:SystemRoot 'System32\w32tm.exe') -ArgumentList '/resync','/rediscover' -Verb RunAs -Wait -PassThru
                    Write-Host "Windows resync exit code: $($proc.ExitCode)"
                    Start-Sleep -Seconds 5
                } catch { Write-Warning $_.Exception.Message }
                $code = Measure-Clock
                if ($code -eq 2) { $offset = Get-HostOffset }
            }
        }
        if ($code -eq 2 -and $null -ne $offset -and [math]::Abs($offset) -le 2) {
            Write-Warning 'Host is within two seconds of external NTP. Guest recovery will request fresh NTP samples and may step the running guest clock. Stop active database/application work first; scheduled jobs and sessions may be affected.'
            if (Confirm-Change 'Attempt guest chrony recovery?') {
                # Arm a step only for the next fresh update, then request fresh samples.
                # Avoid nested double quotes in Windows PowerShell native arguments.
                $remote = "sudo -n timeout 75s bash -c 'chronyc makestep 0.1 1 && chronyc burst 4/8 && chronyc waitsync 12 0.1 0 5'"
                & $vagrant ssh default -c $remote | Out-Host
                Write-Host "Guest recovery command exit code: $LASTEXITCODE"
                for ($i=0; $i -lt 3; $i++) {
                    $code = Measure-Clock
                    if ($code -eq 0 -or $code -eq 1) { break }
                    if ($i -lt 2) { Start-Sleep -Seconds 5 }
                }
            }
        }
        if ($NonInteractive) { Write-Host 'NonInteractive: no clock changes permitted.' }
        # Recheck even if correction was declined: chrony may have recovered naturally.
        if ($code -eq 2 -or $code -eq 3) { $code = Measure-Clock }
    }
} catch { Write-Host "ERROR: $($_.Exception.Message)"; $code = 1 }
finally { if ($pushed) { Pop-Location } }
exit $code
