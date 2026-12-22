# Local Windows build script.
# Usage:
#   .\scripts\build_local_windows.ps1           # release build (default)
#   .\scripts\build_local_windows.ps1 -Debug    # debug build
param(
  [switch]$Debug,
  [string]$RootDir = (Resolve-Path "$PSScriptRoot\..").Path
)

$BuildMode = if ($Debug) { "debug" } else { "release" }
$FrontendDir = Join-Path $RootDir "mockquid_frontend"

Write-Host "== Mockquid Windows local build ($BuildMode) ==" -ForegroundColor Cyan

# ── 1. Extract version ───────────────────────────────────────────────────────
$PubspecPath = Join-Path $FrontendDir "pubspec.yaml"
$VersionLine = Select-String -Path $PubspecPath -Pattern "^version:" | Select-Object -First 1
$Version = $VersionLine.Line -replace "version:\s*", "" -replace "\+.*", "" -replace "\s", ""
Write-Host "Version: $Version"

# ── 2. Build server binaries ─────────────────────────────────────────────────
Write-Host ""
Write-Host "[1/3] Compiling embedded server binaries..." -ForegroundColor Yellow
& (Join-Path $RootDir "scripts\build_embedded_server.ps1") -RootDir $RootDir

# ── 3. Build Flutter Windows app ─────────────────────────────────────────────
Write-Host ""
Write-Host "[2/3] Building Flutter Windows ($BuildMode)..." -ForegroundColor Yellow
Push-Location $FrontendDir
flutter pub get
flutter build windows "--$BuildMode"
Pop-Location

# ── 4. Archive ───────────────────────────────────────────────────────────────
Write-Host ""
Write-Host "[3/3] Creating archive..." -ForegroundColor Yellow

$BuildSubDir = if ($BuildMode -eq "release") { "Release" } else { "Debug" }
$AppDir = Join-Path $FrontendDir "build\windows\x64\runner\$BuildSubDir"
$ArchiveSuffix = if ($BuildMode -eq "debug") { "-debug" } else { "" }
$ArchiveName = "mockquid-$Version$ArchiveSuffix-windows.zip"
$ArchivePath = Join-Path $RootDir $ArchiveName

Compress-Archive -Path "$AppDir\*" -DestinationPath $ArchivePath -Force

Write-Host ""
Write-Host "Done." -ForegroundColor Green
Write-Host "  App:     $AppDir"
Write-Host "  Archive: $ArchivePath"
