# Replaces the bar's exe and starts it again if it was running (deploy.sh runs
# this). It's asked to quit the way Windows does at sign-out, so it gives its
# strip of the screen back. Its path must stay the same: MotionWM trusts it.
param([Parameter(Mandatory)][string]$Exe)
$dest = Join-Path $env:LOCALAPPDATA 'Programs\caelestia-win\caelestia-shell.exe'
$running = @(Get-Process caelestia-shell -ErrorAction SilentlyContinue).Count -gt 0
if ($running) {
    Add-Type -Namespace Desktop -Name User32 -MemberDefinition @'
[DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern System.IntPtr FindWindowEx(System.IntPtr parent, System.IntPtr after, string cls, string title);
[DllImport("user32.dll")] public static extern bool PostMessage(System.IntPtr hwnd, uint msg, System.IntPtr w, System.IntPtr l);
'@
    $hwnd = [Desktop.User32]::FindWindowEx(0, 0, 'CaelestiaShellWnd', [NullString]::Value)
    if ($hwnd -ne 0) { $null = [Desktop.User32]::PostMessage($hwnd, 0x16, 1, 0) }
    Wait-Process -Name caelestia-shell -Timeout 5 -ErrorAction SilentlyContinue
}
try { Copy-Item $Exe $dest -Force -ErrorAction Stop }
catch { "    couldn't replace the exe: $_" }
if ($running) { Start-Process $dest }
