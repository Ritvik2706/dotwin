# Started (hidden) by CapsEscSwap.ahk just before it quits for a game. Stops
# MotionWM, caelestia-win, the keyboard lights (kbrgb) and the apps in game-apps.ps1
# (browser, launchers the game doesn't need, live wallpaper...), waits until the
# game and everything in anticheat-games.txt has exited, then starts MotionWM,
# caelestia-win, the script and the apps it closed.
# While a game runs it's blocked in Wait-Process, which waits on the process
# handles and uses no CPU.
# Call of Duty and Fortnite also get their own display mode for as long as
# they run: see $CodDisplay and $FortniteDisplay.
#   powershell -File relaunch-after-game.ps1 -Script <path to CapsEscSwap.ahk> -Game <process name>
param([Parameter(Mandatory)][string]$Script, [Parameter(Mandatory)][string]$Game)

$MotionExe = Join-Path $env:LOCALAPPDATA 'Programs\MotionWM\MotionWMTray.exe'
$CaelestiaExe = Join-Path $env:LOCALAPPDATA 'Programs\caelestia-win\caelestia-shell.exe'
. (Join-Path $PSScriptRoot 'game-apps.ps1')

# What was closed and opened again, since this runs hidden: relaunch.log here.
$RelaunchLog = Join-Path $PSScriptRoot 'relaunch.log'
if ((Test-Path $RelaunchLog) -and (Get-Item $RelaunchLog).Length -gt 256KB) {
    Move-Item $RelaunchLog (Join-Path $PSScriptRoot 'relaunch.old.log') -Force -ErrorAction SilentlyContinue
}
function Write-RelaunchLog([string]$Text) {
    Add-Content $RelaunchLog "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') $Text" -Encoding UTF8 -ErrorAction SilentlyContinue
}
Write-RelaunchLog "$Game started"

& (Join-Path $PSScriptRoot 'stop-desktop.ps1') -KeepTaskbar

# The keyboard lights (kbrgb): the keyboard falls back to its own saved effect.
# The script starts them again when it comes back, if it's set to.
$KbrgbExe = Join-Path $env:LOCALAPPDATA 'Programs\kbrgb\kbrgb.exe'
if (Test-Path $KbrgbExe) { & $KbrgbExe quit }

$names = @(Get-Content (Join-Path $PSScriptRoot 'anticheat-games.txt') |
    ForEach-Object { ($_ -replace '(^|\s+)#.*$', '').Trim() } |
    Where-Object { $_ } |
    ForEach-Object { [IO.Path]::GetFileNameWithoutExtension($_) }) +
    [IO.Path]::GetFileNameWithoutExtension($Game)

# Call of Duty gets these for as long as it runs. It plays exclusive fullscreen
# at its own 1728x1080 (stretched, by NVIDIA's scaling), so the desktop's mode
# is left alone: changing it gained no frame rate, since the game sets its own.
# Vibrance is NVIDIA Control Panel's percentage (50 is normal); too much clips
# saturated colours, which hides detail in dark areas. Gamma is the same panel's
# gamma (1 is normal): more makes dark areas easier to see into, and too much
# washes the picture out. Shadows brightens only the dark half of the picture,
# most near black (1 is none), so it shows more in dark corners than gamma does
# without washing out the rest. Contrast steepens the midtones (1 is none),
# which makes shapes stand out from what's behind them; it darkens shadows a
# little. Gamma 1.2 with the brightness raised to 100 looked bright and washed
# out, hence these. Brightness is the monitor's own, raised to this while the
# game runs if it was lower (0 leaves it alone). None of these cost frame rate:
# they apply after the game has drawn its frame. The crosshair is a dot at the
# centre of the screen with a black outline, on screen only while a game has the
# focus, and shown and hidden from the tray icon's menu: Dot is its diameter in
# the monitor's pixels (0 for none), DotOutline the outline's width, and
# DotShown whether it starts switched on (the tray icon switches it). While it's
# off it has no window and no event hook. It stays round in the stretched mode.
$CodDisplay = @{ Vibrance = 65; Gamma = 1; Shadows = 1; Contrast = 1.2; Brightness = 0; Dot = 4.5; DotOutline = 1.5; DotColor = '#00FF00'; DotShown = $false }

# Fortnite (Battle Royale and its First-Person playlist) gets the same kind of
# mode. It runs Performance rendering mode, which has no post-processing, so
# the picture is flat and pastel: vibrance does most of the work, separating
# outfits from Barrier Bay's greens and the storm's purple (guides give 60-80;
# 65 matches CoD, where 78 hid detail in dark areas). Contrast is milder than
# CoD's, because Fortnite's interiors are where first-person fights happen and
# a steeper curve darkens them. No dot: Fortnite draws its own crosshair, and
# with Dot 0 there's no tray icon either (the curve is still kept).
# Mode is a desktop mode for as long as it runs: Fortnite stays windowed
# fullscreen, which always takes the desktop's resolution, so 1728x1080 here is
# the same 16:10 stretch CoD gets from its exclusive fullscreen (NVIDIA scales
# the whole desktop to the panel). Alt-tab then needs no mode switch. Unlike The
# Finals, Fortnite can't stretch inside a borderless window by itself.
# Reportedly Ranked shows bars at the sides instead of stretching.
$FortniteDisplay = @{ Mode = '1728x1080'; Vibrance = 65; Gamma = 1; Shadows = 1; Contrast = 1.1; Brightness = 0; Dot = 0; DotOutline = 0; DotColor = '#00FF00'; DotShown = $false }

$display = switch -Regex ($Game) {
    '^(cod|ModernWarfare)' { $CodDisplay }
    '^Fortnite' { $FortniteDisplay }
}
if ($display) {
    . (Join-Path $PSScriptRoot 'game-display.ps1')
    # First: a mode change resets the gamma ramp.
    if ($display.Mode) {
        $w, $h = $display.Mode -split 'x'
        [void][GameDisplay]::SetMode([int]$w, [int]$h)
    }
    [void][GameDisplay]::SetVibrance($display.Vibrance)
    [void][GameDisplay]::SetGamma($display.Gamma, $display.Shadows, $display.Contrast)
    if ($display.Brightness) { [void][GameDisplay]::RaiseBrightness($display.Brightness) }
    [GameDisplay]::StartTray($display.Dot, $display.DotOutline, $display.DotColor, $display.DotShown, [string[]]$names)
}

# After the display, since a browser takes a few seconds to save its tabs.
$closedApps = @(Stop-GameApps -Game $Game)
Write-RelaunchLog "closed: $(@($closedApps | ForEach-Object { $_.App.Name }) -join ', ')"

# Not the windowless shader preloads, which can run for minutes: cod.exe +ogu_mode
# (Battle.net starts it on its own) and vodka-continued.exe prepare-shaders. See IsShaderPreload in AntiCheatGames.ahk.
function Get-Games {
    $preload = @(Get-CimInstance Win32_Process -Filter "Name='cod.exe' OR Name='vodka-continued.exe'" |
        Where-Object { $_.CommandLine -match '\+ogu_mode|\sprepare-shaders\s' } |
        ForEach-Object { $_.ProcessId })
    Get-Process -Name $names -ErrorAction SilentlyContinue |
        Where-Object { $preload -notcontains $_.Id }
}

do {
    # If the anti-cheat denies a handle, Wait-Process errors at once and the
    # loop falls back to checking every 10 s.
    Get-Games | Wait-Process -ErrorAction SilentlyContinue
    # Give a launcher time to hand over to the real game process.
    Start-Sleep -Seconds 10
} while (Get-Games)

if ($display) {
    [GameDisplay]::StopTray()
    if ($display.Mode) { [GameDisplay]::RestoreMode() }
    [GameDisplay]::RestoreVibrance()
    [GameDisplay]::RestoreBrightness()
    [GameDisplay]::RestoreGamma()
}

# Two of these can be waiting if the script was started by hand mid-game.
if (-not (Get-Process MotionWMTray -ErrorAction SilentlyContinue)) {
    Start-Process -FilePath $MotionExe
}
if (-not (Get-Process caelestia-shell -ErrorAction SilentlyContinue)) {
    Start-Process -FilePath $CaelestiaExe
}
Start-Process -FilePath $Script
# Once MotionWM is up, so it puts their windows on their workspaces.
Start-Sleep -Seconds 3
$failed = @(Start-GameApps $closedApps)
Write-RelaunchLog "$Game exited; opened again: $(@($closedApps | ForEach-Object { $_.App.Name } | Where-Object { $failed.Name -notcontains $_ }) -join ', ')"
foreach ($f in $failed) { Write-RelaunchLog "couldn't open $($f.Name): $($f.Error)" }
