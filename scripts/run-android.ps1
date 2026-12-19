[CmdletBinding()]
param(
    [string]$DeviceId,
    [string]$ConfigPath = 'config/mobile.production.json'
)

$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
$mobileRoot = Join-Path $repoRoot 'mobile'
if (-not [IO.Path]::IsPathRooted($ConfigPath)) { $ConfigPath = Join-Path $repoRoot $ConfigPath }
& (Join-Path $PSScriptRoot 'build-release.ps1') -ConfigPath $ConfigPath -CheckOnly
$tempRoot = Join-Path $repoRoot '.tmp'
$localAndroidSdk = Join-Path $tempRoot 'android-sdk'
$localAndroidUserHome = Join-Path $tempRoot 'android-user'

New-Item -ItemType Directory -Path $tempRoot -Force | Out-Null
$env:TEMP = $tempRoot
$env:TMP = $tempRoot

# Use a workspace-local SDK when prepared. This also avoids Windows toolchain
# issues with SDK paths that contain spaces in the current user's profile.
if (Test-Path (Join-Path $localAndroidSdk 'platform-tools\adb.exe')) {
    $env:ANDROID_HOME = $localAndroidSdk
    $env:ANDROID_SDK_ROOT = $localAndroidSdk
    if (Test-Path (Join-Path $localAndroidUserHome 'avd')) {
        $env:ANDROID_USER_HOME = $localAndroidUserHome
        $env:ANDROID_AVD_HOME = Join-Path $localAndroidUserHome 'avd'
    }
    $env:PATH = (Join-Path $localAndroidSdk 'platform-tools') + ';' + $env:PATH
}

$flutterCommand = Get-Command flutter -ErrorAction Stop
$flutterArgs = @(
    'run',
    '--release',
    '--flavor', 'production',
    "--dart-define-from-file=$ConfigPath"
)
if ($DeviceId) {
    $flutterArgs += @('-d', $DeviceId)
}

Push-Location $mobileRoot
try {
    & $flutterCommand.Source @flutterArgs
    $exitCode = $LASTEXITCODE
}
finally {
    Pop-Location
}

exit $exitCode
