# The apps that quit while a game runs and open again after it, dot-sourced by
# relaunch-after-game.ps1. MotionWM and the bar are stop-desktop.ps1's.
#   $closed = Stop-GameApps -Game cod.exe    # returns what it closed
#   Start-GameApps $closed                   # opens exactly that again
#   powershell -File game-apps.ps1 -ListFor cod.exe   # only shows what would quit
# Only what's in $GameApps is touched. Left open on purpose: OBS, Discord (voice
# chat), Twinkle Tray (Alt + volume knob in games), WezTerm and WSL (they hold
# running work), Voicemeeter, reWASD, CrosshairX, and apps that can hold unsaved
# work, whose "Save changes?" could come up over the game (VS Code, Obsidian, Premiere).
param([string]$ListFor)   # not $Game: dot-sourcing would overwrite the caller's

$programs = Join-Path $env:LOCALAPPDATA 'Programs'

# Name     process name, without .exe
# Path     only processes whose path is like this (Claude Code is claude.exe too)
# How      Kill (default): for apps with nothing to lose
#          EndSession: asked to quit as at sign-out, so a browser saves its tabs;
#          left open if it refuses, for example during a download
#          or arguments for its own exe that make it quit
# Open     what opens it again (default: the exe that was running)
# With     arguments for that
# For      a launcher: left open if the game's process name matches, or if the
#          game can't be matched to any launcher
# ForPath  the same, matched against the game's path
$GameApps = @(
    @{ Name = 'Flow.Launcher'; Open = "$env:LOCALAPPDATA\FlowLauncher\Flow.Launcher.exe" }   # Squirrel's stub, which survives updates
    # Its worker (frame-tools.exe) is in a job that ends with it. Windows' own still wallpaper shows meanwhile.
    @{ Name = 'frame-rust'; Open = "$programs\frame-rust\frame-rust.exe"; With = '--minimized' }
    @{ Name = 'Ditto' }
    @{ Name = 'claude'; Path = '*\WindowsApps\Claude_*'; Open = 'shell:AppsFolder\Claude_pzs8sxrjxfjjc!Claude' }
    @{ Name = 'Spotify'; Open = 'shell:AppsFolder\SpotifyAB.SpotifyMusic_zpdnekdrzrea0!Spotify' }
    @{ Name = 'RemoteServerWin' }   # Unified Remote
    @{ Name = 'OneDrive'; How = '/shutdown'; With = '/background' }

    @{ Name = 'steam'; How = '-shutdown'; With = '-silent'; For = '^$'; ForPath = '\\steamapps\\' }
    @{ Name = 'Battle.net'; For = '^(cod|ModernWarfare|Overwatch)'; ForPath = '\\(Call of Duty|Overwatch)\\' }
    @{ Name = 'EpicGamesLauncher'; With = '-silent'; For = '^(Fortnite|FallGuys|RocketLeague)'; ForPath = '\\Epic Games\\' }
    @{ Name = 'EADesktop'; Open = 'C:\Program Files\Electronic Arts\EA Desktop\EA Desktop\EALauncher.exe'; With = '-silent'
       For = '^(bf|FC2|skate|r5apex|EAAntiCheat)'; ForPath = '\\(EA Games|Electronic Arts)\\' }
    @{ Name = 'RiotClientServices'; With = '--launch-background-mode'; For = '^(VALORANT|League)'; ForPath = '\\Riot Games\\' }
    @{ Name = 'RobloxPlayerBeta'; With = '--launch-to-tray'; For = '^Roblox'; ForPath = '\\Roblox\\' }

    # Last: they take a few seconds to save.
    @{ Name = 'zen'; How = 'EndSession' }
    @{ Name = 'brave'; How = 'EndSession'; With = '--restore-last-session' }
    @{ Name = 'msedge'; How = 'EndSession'; With = '--restore-last-session' }
)

# Games started without any launcher in the list.
$Standalone = '^vodka'

# The launchers that must stay open for this game.
function Get-NeededLaunchers([string]$Game) {
    $name = [IO.Path]::GetFileNameWithoutExtension($Game)
    $path = [string](Get-Process -Name $name -ErrorAction SilentlyContinue |
        Where-Object Path | Select-Object -First 1).Path
    $launchers = @($GameApps | Where-Object { $_.For })
    # Steam says when it's running a game, even if anti-cheat hides the path.
    $steamGame = (Get-ItemProperty 'HKCU:\Software\Valve\Steam' -ErrorAction SilentlyContinue).RunningAppID
    $needed = @($launchers | Where-Object {
        $name -match $_.For -or ($path -and $path -match $_.ForPath) -or ($_.Name -eq 'steam' -and $steamGame)
    } | ForEach-Object { $_.Name })
    if (-not $needed -and $name -notmatch $Standalone) { $needed = @($launchers | ForEach-Object { $_.Name }) }
    $needed
}

# Windows still lists a process for some 50 ms after it has exited. Counting those
# made Stop-GameApps think an app it had just killed was still open, so it was
# never opened again.
function Get-AppProcesses($App) {
    Get-Process -Name $App.Name -ErrorAction SilentlyContinue |
        Where-Object { -not $_.HasExited -and (-not $App.Path -or $_.Path -like $App.Path) }
}

# Asks as Windows does at sign-out. One window per process is enough, since the
# app then quits as a whole; closing windows one by one would make a browser
# remember only the last. It has to be a browser window: Windows' own helpers in
# the same process (IME, caps lock indicator) say yes and do nothing.
$BrowserWindow = '^(MozillaWindowClass|Chrome_WidgetWin_1)$'
function Stop-BySessionEnd([int[]]$Ids) {
    if (-not ('GameApps.User32' -as [type])) {
        Add-Type -Namespace GameApps -Name User32 -MemberDefinition @'
[DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern System.IntPtr FindWindowEx(System.IntPtr parent, System.IntPtr after, string cls, string title);
[DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(System.IntPtr hwnd, out uint pid);
[DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetClassName(System.IntPtr hwnd, System.Text.StringBuilder name, int size);
[DllImport("user32.dll")] public static extern System.IntPtr GetWindow(System.IntPtr hwnd, uint which);
[DllImport("user32.dll")] public static extern bool IsWindowVisible(System.IntPtr hwnd);
[DllImport("user32.dll")] public static extern System.IntPtr SendMessageTimeout(System.IntPtr hwnd, uint msg, System.IntPtr w, System.IntPtr l, uint flags, uint ms, out System.IntPtr result);
'@
    }
    $asked = @{}
    $hwnd = [IntPtr]::Zero
    while (($hwnd = [GameApps.User32]::FindWindowEx(0, $hwnd, [NullString]::Value, [NullString]::Value)) -ne 0) {
        $owner = [uint32]0
        [void][GameApps.User32]::GetWindowThreadProcessId($hwnd, [ref]$owner)
        if ($Ids -notcontains $owner -or $asked[$owner] -or -not [GameApps.User32]::IsWindowVisible($hwnd)) { continue }
        $class = New-Object Text.StringBuilder 256
        [void][GameApps.User32]::GetClassName($hwnd, $class, 256)
        # 4: its owner, which popups such as Brave's translate bubble have.
        if ("$class" -notmatch $BrowserWindow -or [GameApps.User32]::GetWindow($hwnd, 4) -ne 0) { continue }
        $asked[$owner] = $true
        $answer = [IntPtr]::Zero
        # WM_QUERYENDSESSION, then WM_ENDSESSION with its answer (0 calls it off).
        $replied = [GameApps.User32]::SendMessageTimeout($hwnd, 0x11, 0, 0, 2, 5000, [ref]$answer)
        $quit = [int]($replied -ne 0 -and $answer -ne 0)
        $ignored = [IntPtr]::Zero
        [void][GameApps.User32]::SendMessageTimeout($hwnd, 0x16, $quit, 0, 2, 10000, [ref]$ignored)
    }
}

function Stop-GameApps([string]$Game) {
    $needed = @(Get-NeededLaunchers $Game)
    foreach ($app in $GameApps) {
        if ($needed -contains $app.Name) { continue }
        $running = @(Get-AppProcesses $app)
        if (-not $running) { continue }
        $exe = ($running | Where-Object Path | Select-Object -First 1).Path
        $open = if ($app.Open) { $app.Open } else { $exe }
        if (-not $open) { continue }   # couldn't be opened again
        try {
            switch ($app.How) {
                $null { $running | Stop-Process -Force -ErrorAction SilentlyContinue }
                'EndSession' { Stop-BySessionEnd $running.Id }
                default { Start-Process $exe $app.How }
            }
        } catch { continue }
        $running | Wait-Process -Timeout 10 -ErrorAction SilentlyContinue
        if (-not (Get-AppProcesses $app)) { [pscustomobject]@{ App = $app; Open = $open } }
    }
}

# Returns the ones it couldn't open, with the error.
function Start-GameApps($Closed) {
    foreach ($c in $Closed) {
        if (Get-AppProcesses $c.App) { continue }   # opened by hand meanwhile
        $start = @{ FilePath = $c.Open }
        if ($c.App.With) { $start.ArgumentList = $c.App.With }
        try { Start-Process @start -ErrorAction Stop }   # one that fails mustn't stop the rest
        catch { [pscustomobject]@{ Name = $c.App.Name; Error = "$_" } }
    }
}

if ($ListFor) {
    $needed = @(Get-NeededLaunchers $ListFor)
    foreach ($app in $GameApps) {
        $running = @(Get-AppProcesses $app)
        if (-not $running) { continue }
        $mb = [int](($running | Measure-Object PrivateMemorySize64 -Sum).Sum / 1MB)
        $verb = if ($needed -contains $app.Name) { 'stays' } else { 'quits' }
        '{0}  {1} ({2} MB)' -f $verb, $app.Name, $mb
    }
}
