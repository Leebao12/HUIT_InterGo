[CmdletBinding()]
param(
    [string]$ConfigPath = 'config/mobile.production.json',
    [ValidateSet('apk','appbundle')][string]$Format = 'apk',
    [switch]$CheckOnly
)
$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
if (-not [IO.Path]::IsPathRooted($ConfigPath)) { $ConfigPath = Join-Path $repoRoot $ConfigPath }
$nativeConfig = Join-Path $repoRoot 'mobile/android/app/src/production/google-services.json'
if (-not (Test-Path -LiteralPath $ConfigPath)) { throw 'Create config/mobile.production.json from its example using the deployed server URL.' }
& node (Join-Path $PSScriptRoot 'release-config.mjs') $ConfigPath $nativeConfig
if ($LASTEXITCODE -ne 0) { throw 'Release configuration validation failed.' }
if (-not (Test-Path -LiteralPath (Join-Path $repoRoot 'mobile/android/key.properties'))) {
    throw 'Release signing is not configured. Prepare mobile/android/key.properties and the private keystore.'
}
if ($CheckOnly) { return }
Push-Location (Join-Path $repoRoot 'mobile')
try {
    & flutter pub get --enforce-lockfile
    if ($LASTEXITCODE -ne 0) { throw 'Flutter dependency resolution failed.' }
    $buildArguments = @('build', $Format, '--release', '--flavor', 'production', "--dart-define-from-file=$ConfigPath")
    if ($Format -eq 'apk') { $buildArguments += '--split-per-abi' }
    & flutter @buildArguments
    if ($LASTEXITCODE -ne 0) { throw 'Signed Android release build failed.' }
} finally { Pop-Location }
