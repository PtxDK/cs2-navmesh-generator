[CmdletBinding()]
param([ValidateSet('Plan','Extract','Validate','Stage')][string]$Mode='Plan',[string[]]$MapNames)
$ErrorActionPreference='Stop'
$configs=Get-ChildItem (Join-Path $PSScriptRoot '../maps') -Filter '*.json' | Where-Object {
 $m=Get-Content -Raw -LiteralPath $_.FullName|ConvertFrom-Json
 $m.name -and $m.archive -and $m.workshop_id -and (-not $MapNames -or $m.name -in $MapNames)
}
foreach($config in $configs){Write-Host "=== $($config.BaseName): $Mode ===";& (Join-Path $PSScriptRoot 'Invoke-NavMesh.ps1') -Mode $Mode -MapConfig $config.FullName}
