param([string]$BackendPath='F:\agri\AgriSenseLK_Mobile_Starter\AgriSenseLK\agrisense_backend')
$ErrorActionPreference = 'Stop'
if (!(Test-Path (Join-Path $BackendPath 'mvnw.cmd'))) { throw "Backend not found: $BackendPath" }
function Read-Secret([string]$Prompt) {
    $secure=Read-Host $Prompt -AsSecureString
    $ptr=[Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
    try { [Runtime.InteropServices.Marshal]::PtrToStringBSTR($ptr) }
    finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($ptr) }
}
if (![string]::IsNullOrWhiteSpace($env:AGRISENSE_DB_PASSWORD)) {
    Write-Host 'Using PostgreSQL password already in this PowerShell session.'
} else {
    $env:AGRISENSE_DB_PASSWORD = Read-Secret 'PostgreSQL password (input hidden)'
}
if ([string]::IsNullOrWhiteSpace($env:AGRISENSE_DB_PASSWORD)) { throw 'PostgreSQL password is required.' }
Write-Host 'First start: create a separate TEST officer account. Later starts: enter the same username or leave it blank.'
$officer = Read-Host 'Officer username (e.g. officer_demo; blank to skip)'
if (![string]::IsNullOrWhiteSpace($officer)) {
    if ($officer.Trim() -notmatch '^[a-zA-Z0-9._-]{3,40}$') { throw 'Officer username must have 3-40 permitted characters.' }
    $env:AGRISENSE_OFFICER_USERNAME = $officer.Trim()
    $env:AGRISENSE_OFFICER_PASSWORD = Read-Secret 'Unique test officer password (12-128 characters; input hidden)'
    if ($env:AGRISENSE_OFFICER_PASSWORD.Length -lt 12 -or $env:AGRISENSE_OFFICER_PASSWORD.Length -gt 128) {
        throw 'Test officer password must have 12-128 characters.'
    }
} else {
    Remove-Item Env:AGRISENSE_OFFICER_USERNAME -ErrorAction SilentlyContinue
    Remove-Item Env:AGRISENSE_OFFICER_PASSWORD -ErrorAction SilentlyContinue
}
$javac=Get-Command javac.exe -ErrorAction Stop
$env:JAVA_HOME = Split-Path (Split-Path $javac.Source)
Push-Location $BackendPath
try {
    & .\mvnw.cmd spring-boot:run
    if ($LASTEXITCODE -ne 0) { throw "Backend stopped with exit code $LASTEXITCODE." }
} finally {
    Pop-Location
    Remove-Item Env:AGRISENSE_OFFICER_PASSWORD -ErrorAction SilentlyContinue
    Remove-Item Env:AGRISENSE_OFFICER_USERNAME -ErrorAction SilentlyContinue
    Remove-Item Env:AGRISENSE_DB_PASSWORD -ErrorAction SilentlyContinue
}
