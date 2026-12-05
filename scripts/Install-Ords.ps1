# Windows PowerShell 5.1+; initial ORDS installation only.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$names = @('GP3_DB_PASSWORD', 'GP3_ORDS_PASSWORD')
foreach ($name in $names) {
    if (Test-Path "Env:$name") { throw "$name already set; clear it or invoke Vagrant directly." }
}
$rc = 1
Push-Location $root
try {
    foreach ($name in $names) {
        $prompt = if ($name -eq 'GP3_DB_PASSWORD') { 'Existing Oracle SYS password' } else { 'Initial ORDS_PUBLIC_USER password' }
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
    & vagrant provision --provision-with ords
    $rc = $LASTEXITCODE
} finally {
    foreach ($name in $names) { Remove-Item "Env:$name" -ErrorAction SilentlyContinue }
    Pop-Location
}
exit $rc
