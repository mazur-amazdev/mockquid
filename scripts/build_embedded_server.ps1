# Builds the server binaries that the desktop app embeds as assets (Windows).
#
# Dart can only cross-compile to Linux, so this script builds:
#   - a native Windows binary, and
#   - a Linux x64 binary (cross-compiled).
# macOS gets a small placeholder so Flutter can bundle the assets; build on a
# Mac with scripts/build_embedded_server.sh to get a real macOS binary.
param(
  [string]$RootDir = (Resolve-Path "$PSScriptRoot\..").Path
)
$ErrorActionPreference = "Stop"

$OutDir = Join-Path $RootDir "mockquid_frontend\assets\server"
$Entry = Join-Path $RootDir "bin\server.dart"

foreach ($os in "macos", "linux", "windows") {
  New-Item -ItemType Directory -Force -Path (Join-Path $OutDir $os) | Out-Null
}

Push-Location $RootDir
dart pub get | Out-Null
Pop-Location

Write-Host "Building Windows binary (native)..."
dart compile exe $Entry -o "$OutDir\windows\mockquid_server.exe"
if ($LASTEXITCODE -ne 0) { throw "Windows build failed" }

Write-Host "Building Linux x64 binary (cross-compiled)..."
dart compile exe $Entry --target-os linux --target-arch x64 -o "$OutDir\linux\mockquid_server"
if ($LASTEXITCODE -ne 0) { throw "Linux build failed" }

$MacBinary = "$OutDir\macos\mockquid_server"
$IsPlaceholder = (Test-Path $MacBinary) -and ((Get-Content $MacBinary -TotalCount 1 -ErrorAction SilentlyContinue) -like "MOCKQUID_PLACEHOLDER*")
if (-not (Test-Path $MacBinary) -or $IsPlaceholder) {
  "MOCKQUID_PLACEHOLDER: the macos server binary was not built on this machine.`nRun scripts/build_embedded_server on macos to build it." |
    Set-Content -Path $MacBinary -NoNewline
  Write-Host "Placeholder for macos: $MacBinary"
} else {
  Write-Host "Keeping existing macos binary: $MacBinary"
}

Write-Host "Done. Binaries written to $OutDir."
