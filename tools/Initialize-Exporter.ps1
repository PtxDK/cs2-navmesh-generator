[CmdletBinding()]
param([string]$ExporterRoot=(Join-Path $PSScriptRoot '../../cs2-hammer-nav-exporter'),[switch]$Build)
$ErrorActionPreference='Stop'
$lock=Get-Content -Raw -LiteralPath (Join-Path $PSScriptRoot '../exporter.lock.json')|ConvertFrom-Json
if($lock.repository -notmatch '^https://github\.com/[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$' -or $lock.commit -notmatch '^[a-f0-9]{40}$'){throw 'Invalid exporter dependency lock'}
if(-not (Test-Path -LiteralPath $ExporterRoot)){
 & git clone --no-checkout ($lock.repository+'.git') $ExporterRoot
 if($LASTEXITCODE -ne 0){throw 'Exporter clone failed'}
}
$actual=& git -C $ExporterRoot rev-parse HEAD 2>$null
if($actual -ne $lock.commit){
 $changes=& git -C $ExporterRoot status --porcelain
 if($changes){throw 'Exporter has local changes; preserve them before changing the pinned revision'}
 & git -C $ExporterRoot fetch origin $lock.commit
 if($LASTEXITCODE -ne 0){throw 'Pinned exporter revision could not be fetched'}
 & git -C $ExporterRoot checkout --detach $lock.commit
 if($LASTEXITCODE -ne 0){throw 'Pinned exporter checkout failed'}
}
if((& git -C $ExporterRoot rev-parse HEAD) -ne $lock.commit){throw 'Exporter revision verification failed'}
Write-Output "Exporter ready: $($lock.repository) @ $($lock.commit)"
if($Build){& (Join-Path $PSScriptRoot 'Build-Exporter.ps1') -ExporterRoot $ExporterRoot}
