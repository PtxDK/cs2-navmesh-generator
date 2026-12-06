[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
& winget install --id Microsoft.VisualStudio.2022.BuildTools --exact --source winget --accept-source-agreements --accept-package-agreements --silent --override '--wait --quiet --norestart --add Microsoft.VisualStudio.Workload.VCTools --includeRecommended'
if ($LASTEXITCODE -notin @(0,3010)) { throw "Build Tools installer returned $LASTEXITCODE. Inspect its log before retrying." }
Write-Host 'Install CS2 Workshop Tools separately using Steam: steam://gameproperties/730 -> DLC.'
