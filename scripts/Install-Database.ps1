# Windows PowerShell 5.1+; run only for initial database creation.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
if (Test-Path Env:GP3_DB_PASSWORD) { throw 'GP3_DB_PASSWORD already set; clear it or invoke Vagrant directly.' }
$secret = Read-Host 'Initial Oracle SYS/SYSTEM/PDBADMIN password' -AsSecureString
$ptr = [IntPtr]::Zero
$rc = 1
Push-Location $root
try {
    $ptr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secret)
    $env:GP3_DB_PASSWORD = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($ptr)
    if ($env:GP3_DB_PASSWORD -cnotmatch '^[A-Za-z][A-Za-z0-9_!]{11,29}$' -or
        $env:GP3_DB_PASSWORD -cnotmatch '[A-Z]' -or $env:GP3_DB_PASSWORD -cnotmatch '[a-z]' -or
        $env:GP3_DB_PASSWORD -notmatch '[0-9]') { throw 'Use 12-30 characters, starting with a letter, with upper/lowercase and digit; only letters, digits, underscore and !.' }
    & vagrant provision --provision-with database
    $rc = $LASTEXITCODE
} finally {
    Remove-Item Env:GP3_DB_PASSWORD -ErrorAction SilentlyContinue
    if ($ptr -ne [IntPtr]::Zero) { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($ptr) }
    $secret.Dispose()
    Pop-Location
}
exit $rc
