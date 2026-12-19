$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
$tempRoot = Join-Path $repoRoot '.tmp'
$emulatorData = Join-Path $tempRoot 'firebase-data'
New-Item -ItemType Directory -Path $tempRoot,$emulatorData -Force | Out-Null
$env:TEMP = $tempRoot
$env:TMP = $tempRoot
$env:FIREBASE_CLI_DISABLE_UPDATE_CHECK = '1'
$env:CI = '1'

# Firebase Emulator needs JDK 21+, and Windows may resolve an older Java first.
$javaHome = $env:JAVA_HOME
if (-not $javaHome) {
    $javaHome = [Environment]::GetEnvironmentVariable('JAVA_HOME', 'User')
}
if ($javaHome) {
    $javaBin = Join-Path $javaHome 'bin'
    if (Test-Path -LiteralPath (Join-Path $javaBin 'java.exe')) {
        $env:JAVA_HOME = $javaHome
        $env:PATH = $javaBin + ';' + $env:PATH
    }
}

$firebase = Get-Command firebase.cmd -ErrorAction Stop

Push-Location $repoRoot
try {
    & $firebase.Source emulators:start --only auth,storage --project demo-interngo --import $emulatorData --export-on-exit $emulatorData --non-interactive
    exit $LASTEXITCODE
}
finally {
    Pop-Location
}
