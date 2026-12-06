[CmdletBinding()]
param([switch]$CheckOnly)
$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot -Parent
$mutex=[Threading.Mutex]::new($false,'Local\PtxDK_CS2NavMeshQueueLauncher')
$owned=$false
try {
 try {$owned=$mutex.WaitOne(0)}catch [Threading.AbandonedMutexException]{$owned=$true}
 if(-not $owned){Write-Host 'The NAV queue launcher is already running.';return}
 $existing=@(Get-CimInstance Win32_Process -Filter "Name='pwsh.exe' OR Name='powershell.exe'" | Where-Object {
  $_.ProcessId -ne $PID -and $_.CommandLine -match 'Invoke-ZEGeneration\.ps1'
 })
 if($existing.Count){Write-Host ('The NAV generation queue is already running (PID '+($existing.ProcessId -join ', ')+').');Write-Host (Join-Path $root 'generation-run/status.json');return}
 if(Get-Process cs2 -ErrorAction SilentlyContinue){throw 'Close Counter-Strike 2 and Hammer before starting the NAV queue.'}
 Write-Host ('Map list: '+(Join-Path $root 'maps.txt'))
 Write-Host ('Output: '+(Join-Path $root 'output'))
 Write-Host 'Existing output NAV files will be reused. New meshes are also staged into ZR Tools.'
 if($CheckOnly){Write-Host 'Queue checks passed; generation was not started.';return}
 & (Join-Path $PSScriptRoot 'Invoke-ZEGeneration.ps1') -AllowInjection -PruneCompletedScratch -ReadyTimeoutSeconds 900 -ReadyGraceSeconds 90
} finally {
 if($owned){$mutex.ReleaseMutex()}
 $mutex.Dispose()
}
