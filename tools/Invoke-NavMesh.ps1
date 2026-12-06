[CmdletBinding()]
param(
    [ValidateSet('Plan','Validate','Extract','Generate','Stage')][string]$Mode = 'Plan',
    [string]$MapConfig = (Join-Path $PSScriptRoot '../maps/naruto.json'),
    [string]$Cs2Root = 'C:\Program Files (x86)\Steam\steamapps\common\Counter-Strike Global Offensive',
    [string]$WorkshopRoot = 'C:\Program Files (x86)\Steam\steamapps\workshop\content\730',
    [string]$ExporterRoot = (Join-Path $PSScriptRoot '../../cs2-hammer-nav-exporter'),
    [string]$ZrToolsRoot = (Join-Path $PSScriptRoot '../../cs2fixes-zr-tools'),
    [Alias('SkipIacStage')][switch]$SkipRepositoryStage,
    [ValidateRange(30,3600)][int]$ReadyTimeoutSeconds=300,
    [ValidateRange(0,120)][int]$ReadyGraceSeconds=20,
    [switch]$KeepAllIslands,
    [switch]$CloseGeneratedHammer,
    [ValidatePattern('^[A-Za-z0-9_-]+$')][string]$AddonName='navgen_probe',
    [switch]$AllowInjection
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$map = Get-Content -Raw -LiteralPath $MapConfig | ConvertFrom-Json
if ($map.name -notmatch '^[A-Za-z0-9_-]+$' -or $map.workshop_id -notmatch '^\d+$' -or $map.archive -notmatch '^[A-Za-z0-9_-]+\.vpk$') { throw 'Invalid map configuration paths.' }
$lock = Get-Content -Raw (Join-Path $root 'exporter.lock.json') | ConvertFrom-Json
$actualCommit = & git -C $ExporterRoot rev-parse HEAD
if ($LASTEXITCODE -ne 0 -or $actualCommit -ne $lock.commit) { throw 'Exporter checkout differs from exporter.lock.json. Review the upstream changes before updating the lock.' }
if($Mode -eq 'Stage') {
 & (Join-Path $PSScriptRoot 'Publish-NavMeshToZRTools.ps1') -NavPath (Join-Path $root ('nav-output/'+$map.name+'/'+$map.name+'.nav')) -MapName $map.name -ZrToolsRoot $ZrToolsRoot -WorkshopId $map.workshop_id
 return
}
$pipeline = Join-Path $ExporterRoot 'tools/Invoke-VpkHammerNavPipeline.ps1'
$argsForPipeline = @{
    VpkPath = Join-Path (Join-Path $WorkshopRoot $map.workshop_id) $map.archive
    Cs2Root = $Cs2Root
    MapPattern = $map.map_pattern
    ExtractionDirectory = Join-Path $root ('work/' + $map.name)
    AddonName = $AddonName
    OutputDirectory = Join-Path $root ('nav-output/' + $map.name)
}
if ($KeepAllIslands) { $argsForPipeline.KeepAllIslands=$true }
if (-not $KeepAllIslands -and @($map.walkable_seeds).Count -gt 0) { $argsForPipeline.WalkableSeed = [string[]]$map.walkable_seeds }
switch ($Mode) {
    'Plan' { $argsForPipeline.PlanOnly = $true }
    'Extract' { $argsForPipeline.ExtractOnly = $true }
    'Generate' {
        if (-not $AllowInjection) { throw 'Generation launches Hammer and injects the exporter helper. Supply -AllowInjection explicitly.' }
        $argsForPipeline.ReadyTimeoutSeconds=$ReadyTimeoutSeconds
        $argsForPipeline.ReadyGraceSeconds=$ReadyGraceSeconds
        $argsForPipeline.AllowInjection = $true
        $argsForPipeline.ForceClose = [bool]$CloseGeneratedHammer
    }
}
if ($Mode -in @('Validate','Generate')) {
    $vmap = Join-Path $argsForPipeline.ExtractionDirectory ($map.name + '.vmap')
    if (-not (Test-Path -LiteralPath $vmap)) { throw 'Extract the map first using -Mode Extract.' }
    $pipeline = Join-Path $ExporterRoot 'tools/Invoke-HammerNavPipeline.ps1'
    $argsForPipeline.Remove('VpkPath')
    $argsForPipeline.Remove('MapPattern')
    $argsForPipeline.Remove('ExtractionDirectory')
    $argsForPipeline.VMapPath = $vmap
    if ($Mode -eq 'Validate') { $argsForPipeline.PlanOnly = $true }
}
$hadWindowStyle=$PSDefaultParameterValues.ContainsKey('Start-Process:WindowStyle')
$previousWindowStyle=$PSDefaultParameterValues['Start-Process:WindowStyle']
try {
 if($Mode -eq 'Generate'){$PSDefaultParameterValues['Start-Process:WindowStyle']='Hidden'}
 & $pipeline @argsForPipeline
} finally {
 if($hadWindowStyle){$PSDefaultParameterValues['Start-Process:WindowStyle']=$previousWindowStyle}else{$PSDefaultParameterValues.Remove('Start-Process:WindowStyle')}
}

if($Mode -eq 'Generate' -and -not $SkipRepositoryStage) {
 & (Join-Path $PSScriptRoot 'Publish-NavMeshToZRTools.ps1') -NavPath (Join-Path $root ('nav-output/'+$map.name+'/'+$map.name+'.nav')) -MapName $map.name -ZrToolsRoot $ZrToolsRoot -WorkshopId $map.workshop_id
}