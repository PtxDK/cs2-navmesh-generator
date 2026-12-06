[CmdletBinding()]
param([string]$WorkshopRoot='C:\Program Files (x86)\Steam\steamapps\workshop\content\730',[string]$ZrToolsRoot=(Join-Path $PSScriptRoot '../../cs2fixes-zr-tools'))
$root=Split-Path $PSScriptRoot -Parent
Get-ChildItem (Join-Path $root 'maps') -Filter '*.json' | ForEach-Object {
 $m=Get-Content -Raw -LiteralPath $_.FullName|ConvertFrom-Json
 if($m.name -and $m.archive -and $m.workshop_id){
  [pscustomobject]@{Map=$m.name;Workshop=$m.workshop_id;Downloaded=(Test-Path -LiteralPath (Join-Path $WorkshopRoot ($m.workshop_id+'/'+$m.archive)));Extracted=(Test-Path -LiteralPath (Join-Path $root ('work/'+$m.name+'/'+$m.name+'.vmap')));Generated=(Test-Path -LiteralPath (Join-Path $root ('nav-output/'+$m.name+'/'+$m.name+'.nav')));Staged=(Test-Path -LiteralPath (Join-Path $ZrToolsRoot ('navmeshes/'+$m.name+'.nav')))}
 }
}|Sort-Object Map|Format-Table -AutoSize
