[CmdletBinding()]
param(
    [string]$AvdName = 'InternGo_API_34_Device'
)

$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
$tempRoot = Join-Path $repoRoot '.tmp'
$localAndroidSdk = Join-Path $tempRoot 'android-sdk'
$localAndroidUserHome = Join-Path $tempRoot 'android-user'
$localAvdHome = Join-Path $localAndroidUserHome 'avd'

New-Item -ItemType Directory -Path $tempRoot -Force | Out-Null
$env:TEMP = $tempRoot
$env:TMP = $tempRoot

if (Test-Path (Join-Path $localAndroidSdk 'emulator\emulator.exe')) {
    $androidSdk = $localAndroidSdk
    if (Test-Path (Join-Path $localAvdHome ($AvdName + '.avd\config.ini'))) {
        $env:ANDROID_USER_HOME = $localAndroidUserHome
        $env:ANDROID_AVD_HOME = $localAvdHome
    }
} elseif ($env:ANDROID_SDK_ROOT -and (Test-Path (Join-Path $env:ANDROID_SDK_ROOT 'emulator\emulator.exe'))) {
    $androidSdk = $env:ANDROID_SDK_ROOT
} elseif ($env:ANDROID_HOME -and (Test-Path (Join-Path $env:ANDROID_HOME 'emulator\emulator.exe'))) {
    $androidSdk = $env:ANDROID_HOME
} else {
    $androidSdk = Join-Path $env:LOCALAPPDATA 'Android\Sdk'
}

$emulator = Join-Path $androidSdk 'emulator\emulator.exe'
if (-not (Test-Path -LiteralPath $emulator)) {
    throw "Android Emulator was not found under $androidSdk. Install Android Emulator in the SDK Manager."
}

$avdConfig = $null
if ($env:ANDROID_AVD_HOME) {
    $avdConfig = Join-Path $env:ANDROID_AVD_HOME ($AvdName + '.avd\config.ini')
}
if (-not $avdConfig -or -not (Test-Path -LiteralPath $avdConfig)) {
    $defaultAvdHome = Join-Path $env:USERPROFILE '.android\avd'
    $avdConfig = Join-Path $defaultAvdHome ($AvdName + '.avd\config.ini')
    if (-not (Test-Path -LiteralPath $avdConfig)) {
        throw "AVD '$AvdName' was not found. Create it in Android Studio Device Manager or pass an existing AVD name."
    }
    $env:ANDROID_AVD_HOME = $defaultAvdHome
}

$env:ANDROID_HOME = $androidSdk
$env:ANDROID_SDK_ROOT = $androidSdk
$process = Start-Process -FilePath $emulator -ArgumentList @('-avd', $AvdName, '-no-snapshot', '-no-boot-anim', '-no-audio') -WorkingDirectory (Split-Path -Parent $emulator) -WindowStyle Normal -PassThru
Write-Output "Started Android Emulator '$AvdName' (PID $($process.Id)). Wait for Android boot before running scripts/run-android.ps1."
