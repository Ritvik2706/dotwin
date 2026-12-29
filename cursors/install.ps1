# Installs a cursor set for this user, or puts back the ones from before it.
#   powershell -ExecutionPolicy Bypass -File install.ps1 [-Set island|islandring|reliquary] [-Restore]
# Saves the current cursors first, so -Restore is exact. No admin needed.
param([ValidateSet('Island', 'IslandRing', 'Reliquary')][string]$Set = 'Island', [switch]$Restore)
$ErrorActionPreference = 'Stop'

$key    = 'HKCU:\Control Panel\Cursors'
$dir    = Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\Cursors' | Join-Path -ChildPath $Set
$backup = Join-Path $dir 'previous-cursors.json'
$roles = [ordered]@{
    Arrow = 'arrow.cur'; Help = 'help.cur'; AppStarting = 'working.ani'; Wait = 'busy.ani'
    Crosshair = 'cross.cur'; IBeam = 'text.cur'; NWPen = 'pen.cur'; No = 'no.cur'
    SizeNS = 'ns.cur'; SizeWE = 'ew.cur'; SizeNWSE = 'nwse.cur'; SizeNESW = 'nesw.cur'
    SizeAll = 'move.cur'; UpArrow = 'up.cur'; Hand = 'link.cur'; Pin = 'pin.cur'; Person = 'person.cur'
}
# A set can have an animated .ani for any of these instead.
foreach ($role in @($roles.Keys)) {
    $animated = $roles[$role] -replace '\.cur$', '.ani'
    if (Test-Path (Join-Path $PSScriptRoot "$($Set.ToLower())\$animated")) { $roles[$role] = $animated }
}

Add-Type -Namespace DesktopCursors -Name Native -MemberDefinition '[DllImport("user32.dll", SetLastError=true)] public static extern bool SystemParametersInfo(uint action, uint param, System.IntPtr value, uint flags);'
function Update-Cursors {
    # SPI_SETCURSORS, written to the profile and announced to running apps.
    $null = [DesktopCursors.Native]::SystemParametersInfo(0x57, 0, [IntPtr]::Zero, 3)
}

if ($Restore) {
    if (-not (Test-Path $backup)) { throw "Nothing to restore: $backup is missing." }
    $saved = Get-Content $backup -Raw | ConvertFrom-Json
    foreach ($p in $saved.PSObject.Properties) { Set-ItemProperty $key -Name $p.Name -Value $p.Value }
    Update-Cursors
    'Previous cursors restored.'
    return
}

$null = New-Item -ItemType Directory -Force $dir
Copy-Item (Join-Path $PSScriptRoot "$($Set.ToLower())\*") $dir -Force

# Only the first install saves: a second one must not save this set as "previous".
if (-not (Test-Path $backup)) {
    $current = Get-ItemProperty $key
    $saved = [ordered]@{ '(default)' = $current.'(default)'; 'Scheme Source' = $current.'Scheme Source' }
    foreach ($role in $roles.Keys) { $saved[$role] = $current.$role }
    $saved | ConvertTo-Json | Set-Content $backup -Encoding UTF8
}

foreach ($role in $roles.Keys) { Set-ItemProperty $key -Name $role -Value (Join-Path $dir $roles[$role]) }
Set-ItemProperty $key -Name '(default)' -Value $Set
Set-ItemProperty $key -Name 'Scheme Source' -Value 1 -Type DWord
$list = ($roles.Values | ForEach-Object { Join-Path $dir $_ }) -join ','
if (-not (Test-Path "$key\Schemes")) { $null = New-Item -Path "$key\Schemes" }
Set-ItemProperty "$key\Schemes" -Name $Set -Value $list
Update-Cursors
"$Set cursors installed."
