# Now playing for the Zebar bar, in a process of its own: Zebar's built-in media
# provider corrupts zebar.exe's heap (0xc0000374) and takes the whole bar down.
#   media.ps1 watch                 -> a JSON line whenever the session changes (and every 10 s):
#                                      {"title":"...","artist":"...","isPlaying":true}, or null
#   media.ps1 toggle|next|previous  -> controls the current session
# Zebar never stops what a widget spawns, so `watch` ends by itself when Zebar
# exits, or when a newer watch (the bar reloaded) has written its pid.
param([string]$Action = 'watch')
$ErrorActionPreference = 'Stop'
$POLL_MS = 1000
$REPEAT_MS = 10000

Add-Type -AssemblyName System.Runtime.WindowsRuntime
$asTaskGeneric = ([System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object {
    $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and
    $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1'
})[0]
function Await($op, [Type]$type) {
    $task = $asTaskGeneric.MakeGenericMethod($type).Invoke($null, @($op))
    if (-not $task.Wait(5000)) { throw 'timed out' }
    $task.Result
}

[Windows.Media.Control.GlobalSystemMediaTransportControlsSessionManager, Windows.Media.Control, ContentType = WindowsRuntime] | Out-Null
[Windows.Media.Control.GlobalSystemMediaTransportControlsSessionMediaProperties, Windows.Media.Control, ContentType = WindowsRuntime] | Out-Null
$manager = Await ([Windows.Media.Control.GlobalSystemMediaTransportControlsSessionManager]::RequestAsync()) ([Windows.Media.Control.GlobalSystemMediaTransportControlsSessionManager])

if ($Action -ne 'watch') {
    $session = $manager.GetCurrentSession()
    if (-not $session) { exit }
    $op = switch ($Action) {
        'toggle'   { $session.TryTogglePlayPauseAsync() }
        'next'     { $session.TrySkipNextAsync() }
        'previous' { $session.TrySkipPreviousAsync() }
    }
    if ($op) { Await $op ([bool]) | Out-Null }
    exit
}

function Get-NowPlaying {
    $session = $manager.GetCurrentSession()
    if (-not $session) { return 'null' }
    $props = Await ($session.TryGetMediaPropertiesAsync()) ([Windows.Media.Control.GlobalSystemMediaTransportControlsSessionMediaProperties])
    $json = [pscustomobject]@{
        title     = $props.Title
        artist    = $props.Artist
        isPlaying = "$($session.GetPlaybackInfo().PlaybackStatus)" -eq 'Playing'
    } | ConvertTo-Json -Compress
    # Plain ASCII, so the console's code page can't mangle a title.
    [regex]::Replace($json, '[^\x00-\x7f]', { param($m) '\u{0:x4}' -f [int]$m.Value[0] })
}

$zebar = Get-Process -Id (Get-CimInstance Win32_Process -Filter "ProcessId=$PID").ParentProcessId
$pidFile = Join-Path $env:APPDATA 'zebar\ritvik-bar-media.pid'
[IO.File]::WriteAllText($pidFile, "$PID")

$last = $null
$sinceRepeat = 0
do {
    try { if ([IO.File]::ReadAllText($pidFile) -ne "$PID") { exit } } catch [IO.IOException] {}
    # A session can close between two calls: keep what's shown until the next poll.
    try { $now = Get-NowPlaying } catch { $now = $last }
    if ($null -ne $now -and ($now -ne $last -or $sinceRepeat -ge $REPEAT_MS)) {
        [Console]::Out.WriteLine($now)
        $last = $now
        $sinceRepeat = 0
    }
    $sinceRepeat += $POLL_MS
} until ($zebar.WaitForExit($POLL_MS))
