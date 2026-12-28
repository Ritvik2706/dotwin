; ── Session: lock, screens off, caffeine, key sheet ──────
; niri's system binds. These use #HotIf rather than the swallow-and-ignore
; check in Launchers.ahk, so in a game the keys reach the game untouched.

caffeineOn := false
keySheet   := 0   ; created on first use

; Alt+CapsLock, handled in Remaps.ahk's CapsLock hotkey.
LockSession() {
    DllCall("LockWorkStation")
}

; Releasing the keys would wake the screens again, so wait for that first.
ScreensOff() {
    static WM_SYSCOMMAND := 0x112, SC_MONITORPOWER := 0xF170, HWND_BROADCAST := 0xFFFF, POWER_OFF := 2
    for key in ["b", "Shift", "Alt"]
        KeyWait(key, "T3")
    DllCall("PostMessage", "Ptr", HWND_BROADCAST, "UInt", WM_SYSCOMMAND, "Ptr", SC_MONITORPOWER, "Ptr", POWER_OFF)
}

; Keeps the system and display awake, like niri's caffeine.sh. The state
; belongs to this thread, and Windows drops it when the script exits.
ToggleCaffeine() {
    static ES_CONTINUOUS := 0x80000000, ES_SYSTEM_REQUIRED := 1, ES_DISPLAY_REQUIRED := 2
    global caffeineOn := !caffeineOn
    DllCall("SetThreadExecutionState", "UInt"
        , ES_CONTINUOUS | (caffeineOn ? ES_SYSTEM_REQUIRED | ES_DISPLAY_REQUIRED : 0))
    TrayTip(caffeineOn ? "Staying awake" : "Normal sleep", "Caffeine", 1)
    UpdateTray()
}

; niri's hotkey overlay. Alt+Shift+/ again, or Escape (CapsLock), closes it.
ToggleKeySheet() {
    global keySheet
    if !keySheet
        keySheet := CreateKeySheet()
    if WinExist("ahk_id " keySheet.Hwnd)
        keySheet.Hide()
    else
        keySheet.Show("Center")
}

CreateKeySheet() {
    g := Gui("+AlwaysOnTop -Caption +ToolWindow +Border")
    g.BackColor := "000000"
    g.MarginX := 20, g.MarginY := 16
    ; Titled in the bar's blackletter; the sheet itself stays monospace so its
    ; columns line up. Grenze Gotisch is installed by deploy.sh.
    g.SetFont("s18 cFFFFFF q3", "Segoe UI")   ; q3: greyscale, no ClearType fringes
    g.SetFont(, "Grenze Gotisch Medium")
    g.Add("Text",, "Keys")
    g.SetFont("s10 cD9D7DF q3", "Consolas")
    g.SetFont(, "JetBrains Mono")
    g.Add("Text", "y+6", KEY_SHEET)
    g.OnEvent("Escape", (*) => g.Hide())
    return g
}

KEY_SHEET := "
(
Alt is niri's Mod, and Win+Alt is niri's Mod+Alt.

WINDOWS                               APPS
Alt+H/J/K/L        focus              Alt+Enter          terminal
Alt+Ctrl+H/J/K/L   move               Alt+Shift+Enter    new terminal
Alt+Ctrl+Shift+H/L swap               Alt+G / +Shift     Zen / new window
Alt+Shift+H/J/K/L  resize             Alt+R, Alt+Y       Files
Alt+Shift+R        resize mode        Alt+S              Claude
Win+Alt+H/L        stack left/right   Alt+B              SumatraPDF
Win+Alt+K          unstack            Alt+;              Settings
Win+Alt+1/2/3      full, 1/2, 1/3     Alt+D              Flow Launcher
Win+Alt+Shift+3    2/3                Alt+C              Ditto clipboard
Alt+Z / +Shift     next / prev width  Alt+P              wallpapers
Alt+=              back to 1/2        Alt+X              Task Manager
Alt+F              fill the screen    Alt+E              emoji
Alt+Shift+F        fullscreen         Alt+V              screenshot
Alt+M              centre column      Alt+Shift+V        copy text off screen
Alt+Space          float / tile
Alt+Ctrl+Space     float <> tile      SYSTEM
Alt+Q              close              Alt+Shift+D        dashboard
Alt+Shift+M        minimize           Alt+Shift+N        notifications
Alt+O              previous window    Alt+Shift+P        power menu
Win+drag / right   move / resize      Alt+CapsLock       lock
                                      Alt+Shift+B        screens off
WORKSPACES                            Alt+Ctrl+I         caffeine
Alt+Tab, Win+O     overview           Alt+Shift+C        reload MotionWM
Alt+1..0           go                 Alt+Shift+W        redraw
Alt+Shift+1..0     take window        Alt+\              pause tiling
Alt+Ctrl+1..0      send, stay         Alt+F7 / F9        restart bar / MotionWM
Alt+``              previous one       Alt+F8             stop/start this script
Alt+[ / ]          prev / next        Alt+Shift+E        quit the desktop
Alt+Ctrl+Shift+J/K send next / prev   Win+F4             taskbar on / off
Alt+Wheel / +Shift columns / spaces   Win+Tab            Windows' task view
)"

#HotIf ShouldRemap()
!+b:: ScreensOff()
!^i:: ToggleCaffeine()
!+/:: ToggleKeySheet()
#HotIf
