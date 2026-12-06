[CmdletBinding()]
param([switch]$AllowInjection,[switch]$PruneCompletedScratch,[string[]]$MapNames,[int]$ReadyTimeoutSeconds=300,[int]$ReadyGraceSeconds=20,[string]$InputFile=(Join-Path $PSScriptRoot '../maps.txt'),[string]$OutputDirectory=(Join-Path $PSScriptRoot '../output'))
$ErrorActionPreference='Stop'
if(-not $AllowInjection){throw 'Supply -AllowInjection to authorize the owned Hammer automation process.'}
$root=Split-Path $PSScriptRoot -Parent
$runRoot=Join-Path $root 'generation-run'
$cs2Root='C:\Program Files (x86)\Steam\steamapps\common\Counter-Strike Global Offensive'
$stageRoot=Join-Path $PSScriptRoot '../../cs2fixes-zr-tools/navmeshes'
New-Item -ItemType Directory -Force $runRoot,$OutputDirectory|Out-Null
function Copy-ValidatedOutput([string]$Nav,[object]$Map){
 & (Join-Path $PSScriptRoot 'Publish-NavMeshToZRTools.ps1') -NavPath $Nav -MapName $Map.name -WorkshopId $Map.workshop_id
 $sourceMeta=Join-Path $stageRoot ($Map.name+'.nav.metadata.json')
 $metadata=Get-Content -Raw -LiteralPath $sourceMeta|ConvertFrom-Json
 foreach($directory in @($OutputDirectory)){
  foreach($suffix in @('.nav','.nav.metadata.json')){
   $source=Join-Path $stageRoot ($Map.name+$suffix);$dest=Join-Path $directory ($Map.name+$suffix)
   if([IO.Path]::GetFullPath($source) -ne [IO.Path]::GetFullPath($dest)){Copy-Item -LiteralPath $source -Destination ($dest+'.tmp') -Force;Move-Item -LiteralPath ($dest+'.tmp') -Destination $dest -Force}
  }
  if((Get-FileHash -LiteralPath (Join-Path $directory ($Map.name+'.nav')) -Algorithm SHA256).Hash.ToLowerInvariant() -ne $metadata.sha256){throw 'Output copy checksum mismatch'}
 }
 return $metadata
}
$results=[Collections.Generic.List[object]]::new()
$state=[ordered]@{started_at=[DateTime]::UtcNow.ToString('o');status='running';current_map=$null;phase='preflight';results=@()}
function Save-State { $state.output_count=@(Get-ChildItem -LiteralPath $OutputDirectory -Filter "*.nav").Count;$state.results=$results.ToArray();$state|ConvertTo-Json -Depth 10|Set-Content -LiteralPath (Join-Path $runRoot 'status.json') -Encoding utf8NoBOM }
function Remove-OwnedMapTree([string]$Parent,[string]$Name){
 if($Name -notmatch '^[A-Za-z0-9_-]+$'){throw 'Invalid scratch map name'}
 $allowed=[IO.Path]::GetFullPath($Parent);$target=[IO.Path]::GetFullPath((Join-Path $allowed $Name))
 if((Split-Path $target -Parent) -ne $allowed){throw 'Scratch path escaped the intended directory'}
 if(Test-Path -LiteralPath $target){
  $item=Get-Item -LiteralPath $target -Force
  if($item.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Refusing linked scratch directory'}
  if(Get-ChildItem -LiteralPath $target -Recurse -Force -Attributes ReparsePoint){throw 'Refusing scratch tree containing links'}
  Remove-Item -LiteralPath $target -Recurse -Force
 }
}
$available=@{}
Get-ChildItem (Join-Path $root 'maps') -Filter '*.json'|ForEach-Object {
 $m=Get-Content -Raw -LiteralPath $_.FullName|ConvertFrom-Json
 if($m.name -and $m.archive -and $m.workshop_id){$available[$m.name]=$_.FullName}
}
$queue=@(Get-Content -LiteralPath $InputFile|ForEach-Object{($_ -split '#',2)[0].Trim()}|Where-Object{$_})
if(@($queue|Select-Object -Unique).Count -ne $queue.Count){throw 'Duplicate names in map input queue'}
$configs=@(foreach($name in $queue){if($name -notmatch '^[A-Za-z0-9_-]+$' -or -not $available.ContainsKey($name)){throw "Unknown map in input queue: $name"};if(-not $MapNames -or $name -in $MapNames){Get-Item -LiteralPath $available[$name]}})
$state.total=$configs.Count
Save-State
foreach($config in $configs){
 $m=Get-Content -Raw -LiteralPath $config.FullName|ConvertFrom-Json
 $state.current_map=$m.name;$state.phase='preflight';Save-State
 $entry=[ordered]@{map=$m.name;started_at=[DateTime]::UtcNow.ToString('o');status='running'}
 $transcript=$false
 try{
  Start-Transcript -LiteralPath (Join-Path $runRoot ($m.name+'.log')) -Append|Out-Null;$transcript=$true
  Write-Host "BATCH START $($m.name)"
  $existing=Join-Path $OutputDirectory ($m.name+'.nav')
  $previous=Join-Path $root ('nav-output/'+$m.name+'/'+$m.name+'.nav')
  if(Test-Path -LiteralPath $existing){
   $state.phase='reuse-existing-output';Save-State
   $metadata=Copy-ValidatedOutput $existing $m
   $entry.status='reused';$entry.areas=$metadata.areas;$entry.sha256=$metadata.sha256
   Write-Host "BATCH REUSED $($m.name): $($metadata.areas) areas"
   continue
  }
  if(Test-Path -LiteralPath $previous){
   $state.phase='reuse-prior-generation';Save-State
   try {
    $metadata=Copy-ValidatedOutput $previous $m
    $entry.status='reused';$entry.areas=$metadata.areas;$entry.sha256=$metadata.sha256
    Write-Host "BATCH REUSED prior generation $($m.name): $($metadata.areas) areas"
    continue
   } catch {
    Write-Warning "Prior intermediate NAV is invalid; retaining it separately and regenerating: $_"
    Move-Item -LiteralPath $previous -Destination ($previous+'.invalid.'+[DateTime]::UtcNow.ToString('yyyyMMddTHHmmss'))
   }
  }
  if(Get-Process cs2 -ErrorAction SilentlyContinue){throw 'A CS2/Hammer process already exists; refusing to touch it.'}
  if((Get-PSDrive C).Free -lt 8GB){throw 'Less than 8 GiB free before extraction; stopped to preserve disk capacity.'}
  $work=Join-Path $root ('work/'+$m.name);$vmap=Join-Path $work ($m.name+'.vmap')
  $hadWork=Test-Path -LiteralPath $work
  if(-not (Test-Path -LiteralPath $vmap)){
   $state.phase='extract';Save-State
   & (Join-Path $PSScriptRoot 'Invoke-NavMesh.ps1') -Mode Extract -MapConfig $config.FullName -AddonName navgen_batch
  }
  $state.phase='generate';Save-State
  & (Join-Path $PSScriptRoot 'Invoke-NavMesh.ps1') -Mode Generate -MapConfig $config.FullName -KeepAllIslands -AllowInjection -CloseGeneratedHammer -AddonName navgen_batch -ReadyTimeoutSeconds $ReadyTimeoutSeconds -ReadyGraceSeconds $ReadyGraceSeconds
  $metadata=Copy-ValidatedOutput (Join-Path $root ('nav-output/'+$m.name+'/'+$m.name+'.nav')) $m
  $entry.status='complete';$entry.areas=$metadata.areas;$entry.ladders=$metadata.ladders;$entry.bytes=$metadata.bytes;$entry.sha256=$metadata.sha256;$entry.seed_policy='keep_all_islands'
  if($PruneCompletedScratch){
   $state.phase='prune-verified-scratch';Save-State
   if(-not $hadWork){Remove-OwnedMapTree (Join-Path $root 'work') $m.name}
   $addonMaps=Join-Path $cs2Root 'content/csgo_addons/navgen_batch/maps'
   Remove-OwnedMapTree $addonMaps $m.name
   $stagedVmap=Join-Path $addonMaps ($m.name+'.vmap')
   if(Test-Path -LiteralPath $stagedVmap){Remove-Item -LiteralPath $stagedVmap -Force}
  }
  Write-Host "BATCH COMPLETE $($m.name): $($metadata.areas) areas"
 }catch{
  $entry.status='failed';$entry.error=$_.Exception.Message
  Write-Warning "BATCH FAILED $($m.name): $($entry.error)"
 }finally{
  $entry.finished_at=[DateTime]::UtcNow.ToString('o');$results.Add([pscustomobject]$entry);Save-State
  if($transcript){Stop-Transcript|Out-Null}
 }
 if(Get-Process cs2 -ErrorAction SilentlyContinue){$state.status='blocked';$state.phase='existing-process';Save-State;break}
 if((Get-PSDrive C).Free -lt 8GB){$state.status='blocked';$state.phase='disk-capacity';Save-State;break}
}
if($state.status -ne 'blocked'){$state.status=if(@($results|Where-Object status -eq 'failed').Count){'completed-with-failures'}else{'complete'};$state.phase='finished'}
$state.finished_at=[DateTime]::UtcNow.ToString('o');Save-State
Write-Output ($state|ConvertTo-Json -Depth 10)
