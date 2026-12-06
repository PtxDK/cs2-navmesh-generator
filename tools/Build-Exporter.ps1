[CmdletBinding()]
param([string]$ExporterRoot = (Join-Path $PSScriptRoot '../../cs2-hammer-nav-exporter'))
$ErrorActionPreference = 'Stop'
$cmake = Get-Command cmake -ErrorAction SilentlyContinue
$ctest = Get-Command ctest -ErrorAction SilentlyContinue
if (-not $cmake -or -not $ctest) {
    $vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio/Installer/vswhere.exe'
    if (-not (Test-Path -LiteralPath $vswhere)) { throw 'Install Visual Studio 2022 C++ Build Tools, including CMake support.' }
    $vsRoot = & $vswhere -latest -products '*' -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
    if (-not $vsRoot) { throw 'No complete Visual Studio C++ tools installation found.' }
    $bin = Join-Path $vsRoot 'Common7/IDE/CommonExtensions/Microsoft/CMake/CMake/bin'
    $cmake = Join-Path $bin 'cmake.exe'
    $ctest = Join-Path $bin 'ctest.exe'
    if (-not (Test-Path -LiteralPath $cmake) -or -not (Test-Path -LiteralPath $ctest)) { throw 'Install the Visual Studio CMake component.' }
} else { $cmake = $cmake.Source; $ctest = $ctest.Source }
& $cmake -S $ExporterRoot -B (Join-Path $ExporterRoot 'build') -G 'Visual Studio 17 2022' -A x64
if ($LASTEXITCODE -ne 0) { throw 'Exporter configuration failed.' }
& $cmake --build (Join-Path $ExporterRoot 'build') --config Release
if ($LASTEXITCODE -ne 0) { throw 'Exporter build failed.' }
& $ctest --test-dir (Join-Path $ExporterRoot 'build') -C Release --output-on-failure
if ($LASTEXITCODE -ne 0) { throw 'Exporter tests failed.' }
