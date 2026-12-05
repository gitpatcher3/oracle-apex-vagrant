# Windows PowerShell 5.1+; initial APEX installation only.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$names = @('GP3_APEX_PUBLIC_PASSWORD', 'GP3_APEX_REST_PASSWORD', 'GP3_APEX_ADMIN_PASSWORD')
foreach ($name in $names) {
    if (Test-Path "Env:$name") { throw "$name already set; clear it or invoke Vagrant directly." }
}
$rc = 1
Push-Location $root
try {
    foreach ($name in $names) {
        $prompt = switch ($name) { 'GP3_APEX_PUBLIC_PASSWORD' { 'Initial APEX_PUBLIC_USER password' } 'GP3_APEX_REST_PASSWORD' { 'Initial APEX_REST_PUBLIC_USER password' } 'GP3_APEX_ADMIN_PASSWORD' { 'Initial APEX ADMIN password' } }
        $secret = Read-Host $prompt -AsSecureString
        $ptr = [IntPtr]::Zero
        try {
            $ptr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secret)
            $value = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($ptr)
            if ($value -cnotmatch '^[A-Za-z][A-Za-z0-9_!]{11,29}$' -or $value -cnotmatch '[A-Z]' -or $value -cnotmatch '[a-z]' -or $value -notmatch '[0-9]') { throw 'Use 12-30 characters, starting with a letter, with upper/lowercase and digit; only letters, digits, underscore and !.' }
            Set-Item "Env:$name" $value
        } finally {
            Remove-Variable value -ErrorAction SilentlyContinue
            if ($ptr -ne [IntPtr]::Zero) { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($ptr) }
            $secret.Dispose()
        }
    }
    & vagrant provision --provision-with apex
    $rc = $LASTEXITCODE
} finally {
    foreach ($name in $names) { Remove-Item "Env:$name" -ErrorAction SilentlyContinue }
    Pop-Location
}
exit $rc
