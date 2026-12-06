[CmdletBinding()]
param(
 [Parameter(Mandatory)][string]$NavPath,
 [Parameter(Mandatory)][ValidatePattern('^[A-Za-z0-9_-]+$')][string]$MapName,
 [string]$ZrToolsRoot = (Join-Path $PSScriptRoot '../../cs2fixes-zr-tools'),
 [string]$Source2ViewerCliPath = (Join-Path $PSScriptRoot '../../cs2-hammer-nav-exporter/s2v-cli/Source2Viewer-CLI.exe'),
 [string]$WorkshopId
)
$ErrorActionPreference='Stop'
$NavPath=(Resolve-Path -LiteralPath $NavPath).Path
$ZrToolsRoot=(Resolve-Path -LiteralPath $ZrToolsRoot).Path
if(-not (Test-Path -LiteralPath (Join-Path $ZrToolsRoot 'ZRTools.csproj'))){throw 'ZrToolsRoot is not the expected ZR Tools checkout.'}
$bytes=[IO.File]::ReadAllBytes($NavPath)
if($bytes.Length -lt 12 -or [BitConverter]::ToUInt32($bytes,0) -ne [Convert]::ToUInt32('FEEDFACE',16)){throw 'Invalid NAV header.'}
$version=[BitConverter]::ToUInt32($bytes,4)
if($version -lt 35 -or $version -gt 36){throw "Unsupported NAV version $version; review the loader before staging."}
if(-not (Test-Path -LiteralPath $Source2ViewerCliPath)){throw 'Source2Viewer CLI is required for independent NAV validation.'}
$inspection=(& $Source2ViewerCliPath -i $NavPath 2>&1 | Out-String)
if($LASTEXITCODE -ne 0){throw "Source2Viewer could not parse NAV: $inspection"}
$areaMatch=[regex]::Match($inspection,'Number of areas:\s*(\d+)')
$ladderMatch=[regex]::Match($inspection,'Number of ladders:\s*(\d+)')
if(-not $areaMatch.Success -or [int]$areaMatch.Groups[1].Value -le 0){throw 'Refusing to stage an empty or unreadable navigation mesh.'}
$hash=(Get-FileHash -LiteralPath $NavPath -Algorithm SHA256).Hash.ToLowerInvariant()
$summaryPath=[IO.Path]::ChangeExtension($NavPath,'.nav.summary.json')
$generated=$null;$sourceHash=$null
if(Test-Path -LiteralPath $summaryPath){
 $summary=Get-Content -Raw -LiteralPath $summaryPath|ConvertFrom-Json
 if($summary.official_nav_sha256.ToLowerInvariant() -ne $hash){throw 'NAV hash differs from its generation summary.'}
 $generated=$summary.generated_at;$sourceHash=$summary.input_sha256
}
if(-not $generated -and (Test-Path -LiteralPath ($NavPath+'.metadata.json'))){
 $prior=Get-Content -Raw -LiteralPath ($NavPath+'.metadata.json')|ConvertFrom-Json
 if($prior.sha256 -ne $hash){throw 'Existing NAV metadata hash mismatch.'}
 $generated=$prior.generated_at;$sourceHash=$prior.source_vmap_sha256
}
$directory=Join-Path $ZrToolsRoot 'navmeshes'
New-Item -ItemType Directory -Force -Path $directory|Out-Null
$destination=Join-Path $directory "$MapName.nav"
if([IO.Path]::GetFullPath($NavPath) -ne [IO.Path]::GetFullPath($destination)){Copy-Item -LiteralPath $NavPath -Destination ($destination+'.tmp') -Force;Move-Item -LiteralPath ($destination+'.tmp') -Destination $destination -Force}
$metadata=[ordered]@{map=$MapName;workshop_id=$WorkshopId;sha256=$hash;version=$version;areas=[int]$areaMatch.Groups[1].Value;ladders=if($ladderMatch.Success){[int]$ladderMatch.Groups[1].Value}else{$null};bytes=$bytes.Length;generated_at=$generated;source_vmap_sha256=$sourceHash}
$metadata|ConvertTo-Json|Set-Content -LiteralPath ($destination+'.metadata.json') -Encoding utf8NoBOM
Write-Output "Staged $MapName NAV: $($metadata.areas) areas, SHA256 $hash"
Write-Output $destination
