#Requires -Version 5.1
[CmdletBinding(DefaultParameterSetName='Interactive')]
param(
    [Parameter(ParameterSetName='Defaults')][switch]$UseDefaultPasswords,
    [Parameter(ParameterSetName='Unattended')][switch]$NonInteractive,
    [switch]$DatabaseOnly
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$accounts = @(
    @{Name='GP3_UNIX_PASSWORD'; Label='vagrant Unix console'; Default='UnixPassword01!'},
    @{Name='GP3_DB_PASSWORD'; Label='SYS / SYSTEM / PDBADMIN'; Default='SysPassword01!'},
    @{Name='GP3_ORDS_PASSWORD'; Label='ORDS_PUBLIC_USER'; Default='OrdsPassword01!'},
    @{Name='GP3_APEX_PUBLIC_PASSWORD'; Label='APEX_PUBLIC_USER'; Default='ApexPassword01!'},
    @{Name='GP3_APEX_REST_PASSWORD'; Label='APEX_REST_PUBLIC_USER'; Default='ApexPassword01!'},
    @{Name='GP3_APEX_ADMIN_PASSWORD'; Label='APEX ADMIN'; Default='ApexPassword01!'}
)
function Test-Password([string]$Value) {
    return ($Value -cmatch '\A[A-Za-z][A-Za-z0-9_!]{11,29}\z' -and $Value -cmatch '[A-Z]' -and $Value -cmatch '[a-z]' -and $Value -match '[0-9]')
}
$values = @{}
$owned = @()
$rc = 1
Push-Location -LiteralPath $root
try {
    $vagrant = (Get-Command vagrant -CommandType Application).Source
    $ps = (Get-Command powershell.exe -CommandType Application).Source
    $config = Get-Content -Raw -LiteralPath 'vm-config.json' | ConvertFrom-Json
    & $vagrant validate
    if ($LASTEXITCODE -ne 0) { throw 'Vagrant configuration validation failed.' }
    & $ps -NoProfile -File (Join-Path $PSScriptRoot 'Test-Media.ps1')
    if ($LASTEXITCODE -ne 0) { throw 'Installation media validation failed.' }
    Write-Host "VM: $($config.vmName) | Memory: $($config.resources.memoryMB) MB | CPUs: $($config.resources.cpus)"
    if (-not $NonInteractive) {
        foreach ($account in $accounts) {
            if (Test-Path "Env:$($account.Name)") { throw "$($account.Name) already set; clear it or use -NonInteractive." }
        }
        Write-Warning 'Suggested passwords are public and intended only for isolated disposable tutorial/development VMs.'
    }
    foreach ($account in $accounts) {
        if ($NonInteractive) {
            $value = [Environment]::GetEnvironmentVariable($account.Name, 'Process')
        } elseif ($UseDefaultPasswords) {
            $value = $account.Default
        } else {
            do {
                $secret = Read-Host "$($account.Label) [Enter for $($account.Default)]" -AsSecureString
                $ptr = [IntPtr]::Zero
                try {
                    $ptr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secret)
                    $value = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($ptr)
                    if ($value.Length -eq 0) { $value = $account.Default }
                } finally {
                    if ($ptr -ne [IntPtr]::Zero) { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($ptr) }
                    $secret.Dispose()
                }
                if (-not (Test-Password $value)) { Write-Warning 'Use 12-30 characters, starting with a letter, upper/lowercase and digit; letters, digits, underscore and ! only.' }
            } until (Test-Password $value)
        }
        if (-not (Test-Password $value)) { throw "Missing or invalid credential: $($account.Name)" }
        $values[$account.Name] = $value
        $value = $null
    }
    if (-not $NonInteractive -and -not $UseDefaultPasswords) {
        if ((Read-Host 'Begin VM installation? [Y/N]') -notmatch '^y(es)?$') { throw 'Installation cancelled.' }
    }
    foreach ($account in $accounts) {
        if (-not $NonInteractive) {
            $owned += $account.Name
            [Environment]::SetEnvironmentVariable($account.Name, $values[$account.Name], 'Process')
        }
    }
    Write-Host 'Starting VM and running all installation provisioners...'
    if ($DatabaseOnly) {
        & $vagrant up --provider=virtualbox --provision --provision-with 'os,authentication,database'
    } else {
        & $vagrant up --provider=virtualbox --provision
    }
    if ($LASTEXITCODE -ne 0) { throw "VM provisioning failed (exit $LASTEXITCODE). Review output; existing VM retained." }
    if ($DatabaseOnly) {
        Write-Host 'DATABASE CHECKPOINT REACHED. Run os-smoke and database-smoke before continuing.'
    } else {
        Write-Host 'VM INSTALLATION COMPLETE. Run Test-VM.ps1 for consolidated verification.'
    }
    $rc = 0
} catch {
    Write-Host "ERROR: $($_.Exception.Message)" -ForegroundColor Red
} finally {
    foreach ($name in $owned) { [Environment]::SetEnvironmentVariable($name, $null, 'Process') }
    $values.Clear()
    $value = $null
    Pop-Location
}
exit $rc
