# Stops MotionWM and caelestia-win, for games (relaunch-after-game.ps1) and
# Alt+Shift+E. MotionWM brings the windows of every workspace back as it exits.
#   powershell -File stop-desktop.ps1 [-KeepTaskbar]
# Afterwards the Windows taskbar comes back (taskbar.ahk show), except with
# -KeepTaskbar: quitting for a game keeps it hidden.
param([switch]$KeepTaskbar)

$motion = Join-Path $env:LOCALAPPDATA 'Programs\MotionWM'

if (Get-Process MotionWMTray -ErrorAction SilentlyContinue) {
    $p = Start-Process "$motion\MotionWMTray.exe" '--exit' -WindowStyle Hidden -PassThru
    $null = $p.WaitForExit(11000)
}
if (Get-Process motionwm -ErrorAction SilentlyContinue) {
    Stop-Process -Name MotionWMTray, motionwm -Force -ErrorAction SilentlyContinue
    Wait-Process -Name motionwm -Timeout 3 -ErrorAction SilentlyContinue
    # Shows what the killed session left hidden.
    $p = Start-Process "$motion\motionwm.exe" 'recover' -WindowStyle Hidden -PassThru
    $null = $p.WaitForExit(5000)
}

# WM_ENDSESSION, as at sign-out: caelestia-win then gives the screen's edges back.
if (Get-Process caelestia-shell -ErrorAction SilentlyContinue) {
    Add-Type -Namespace Desktop -Name User32 -MemberDefinition @'
[DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern System.IntPtr FindWindowEx(System.IntPtr parent, System.IntPtr after, string cls, string title);
[DllImport("user32.dll")] public static extern bool PostMessage(System.IntPtr hwnd, uint msg, System.IntPtr w, System.IntPtr l);
'@
    $hwnd = [Desktop.User32]::FindWindowEx(0, 0, 'CaelestiaShellWnd', [NullString]::Value)
    if ($hwnd -ne 0) { $null = [Desktop.User32]::PostMessage($hwnd, 0x16, 1, 0) }
    Wait-Process -Name caelestia-shell -Timeout 4 -ErrorAction SilentlyContinue
    Stop-Process -Name caelestia-shell -Force -ErrorAction SilentlyContinue
}

if (-not $KeepTaskbar) {
    $ahk = 'C:\Program Files\AutoHotkey\v2\AutoHotkey64.exe'
    $bridge = Join-Path $PSScriptRoot 'taskbar.ahk'
    if ((Test-Path $ahk) -and (Test-Path $bridge)) {
        $p = Start-Process $ahk "`"$bridge`" show" -WindowStyle Hidden -PassThru
        $null = $p.WaitForExit(3000)
    }
}
