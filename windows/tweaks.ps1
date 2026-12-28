# Per-user Windows settings worth having back after a reinstall. Run by hand:
#   powershell -ExecutionPolicy Bypass -File tweaks.ps1 [-Restore]
# No admin needed. -Restore puts back what this PC had before. The context menu
# changes at the next sign-in (or Explorer restart); the rest applies at once.
param([switch]$Restore)
$ErrorActionPreference = 'Stop'

Add-Type @'
using System;
using System.Runtime.InteropServices;
public static class Spi {
    [DllImport("user32.dll", SetLastError = true)]
    public static extern bool SystemParametersInfo(uint action, uint param, IntPtr value, uint flags);
}
'@
$SPI_SETKEYBOARDDELAY = 0x17; $SPI_SETMENUSHOWDELAY = 0x6B; $SPI_SETDROPSHADOW = 0x1025
$SAVE_AND_NOTIFY = 3
function Set-Spi($action, $value, $pointer = 0) {
    if (-not [Spi]::SystemParametersInfo($action, $value, [IntPtr]$pointer, $SAVE_AND_NOTIFY)) { throw "SystemParametersInfo $action failed" }
}

# Windows 10's full right-click menu, without "Show more options" first.
$menu = 'HKCU:\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}'
if ($Restore) {
    if (Test-Path $menu) { Remove-Item $menu -Recurse }
} else {
    $null = New-Item "$menu\InprocServer32" -Force
    Set-Item "$menu\InprocServer32" -Value ''
}

# Held keys start repeating sooner (0 = 250 ms, 1 = 500 ms).
Set-Spi $SPI_SETKEYBOARDDELAY $(if ($Restore) { 1 } else { 0 })
# Submenus open sooner (ms).
Set-Spi $SPI_SETMENUSHOWDELAY $(if ($Restore) { 400 } else { 100 })
# No shadows under windows: they jump between windows when the focus moves, which
# flashes on a colourful wallpaper. MotionWM follows this setting (slide.patch).
Set-Spi $SPI_SETDROPSHADOW 0 $(if ($Restore) { 1 } else { 0 })
