# Replaces MotionWM's engine and MotionWMSettings.exe (from beside the given exe)
# and starts it again if it was running (deploy.sh runs this). The tray program
# stops it, which brings every window back first. The originals stay as *-stock.exe.
param([Parameter(Mandatory)][string]$Exe)
$dir = Join-Path $env:LOCALAPPDATA 'Programs\MotionWM'
$dest = Join-Path $dir 'motionwm.exe'
$ui = Join-Path $dir 'MotionWMSettings.exe'
$tray = Join-Path $dir 'MotionWMTray.exe'
if (-not (Test-Path $dest)) { "    SKIPPED - MotionWM isn't installed"; return }
foreach ($f in $dest, $ui) {
    $stock = $f -replace '\.exe$', '-stock.exe'
    if (-not (Test-Path $stock)) { Copy-Item $f $stock }
}
$running = @(Get-Process motionwm -ErrorAction SilentlyContinue).Count -gt 0
if ($running) {
    Start-Process $tray '--exit' -Wait
    Wait-Process -Name motionwm, MotionWMTray -Timeout 8 -ErrorAction SilentlyContinue
}
try {
    Copy-Item $Exe $dest -Force -ErrorAction Stop
    Copy-Item (Join-Path (Split-Path $Exe) 'MotionWMSettings.exe') $ui -Force -ErrorAction Stop
}
catch { "    couldn't replace the exes: $_" }
if ($running) { Start-Process $tray }
