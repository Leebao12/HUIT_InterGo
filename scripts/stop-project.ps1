[CmdletBinding()]
param([string]$DeviceId)
$ErrorActionPreference = 'Stop'
$adb = Get-Command adb -ErrorAction SilentlyContinue
if (-not $adb) { Write-Host 'ADB is unavailable; close InternGo on the phone.'; return }
$devices = @(& $adb.Source devices | ForEach-Object { if ($_ -match '^(.+?)\s+device\s*$') { $Matches[1] } })
if (-not $DeviceId) {
    if ($devices.Count -eq 0) { Write-Host 'No authorized Android device.'; return }
    if ($devices.Count -ne 1) { throw 'Multiple devices; use -DeviceId to select the phone.' }
    $DeviceId = $devices[0]
}
if ($DeviceId -notin $devices) { throw 'The requested device is not connected or authorized.' }
& $adb.Source -s $DeviceId shell am force-stop vn.interngo.interngo_mobile
if ($LASTEXITCODE -ne 0) { throw 'Could not stop the Android app.' }
Write-Host 'InternGo closed on the device. The cloud server remains available.'
