<# :
@echo off
chcp 65001 >nul
setlocal
cd /d "%~dp0"
title InternGo - 1-Click Stopper
powershell /noprofile /executionpolicy bypass /command "iex ((gc -LiteralPath '%~f0') -join [char]10)"
echo.
echo [InternGo] Nhan phim bat ky de dong cua so...
pause >nul
exit /b %ERRORLEVEL%
#>

[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$Host.UI.RawUI.WindowTitle = "InternGo - Tat dung toan bo he thong"
$repoRoot = $PSScriptRoot
if (-not $repoRoot) { $repoRoot = (Get-Location).Path }

& "$repoRoot\scripts\stop-project.ps1"
