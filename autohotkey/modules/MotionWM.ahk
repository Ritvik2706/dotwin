; ── MotionWM: commands, the keys it can't bind, restart — Alt+F9 ──
; MotionWM's own shortcuts are in motionwm/config.toml. It can't name some of
; niri's keys (Alt+CapsLock, `, \, the wheel with Alt) and ignores simulated key
; presses, so those go to it as commands over its local WebSocket (the
; [bar_compat] section, where AutoHotkey64.exe is a trusted client).

MOTION_DIR  := EnvGet("LOCALAPPDATA") "\Programs\MotionWM"
MOTION_TRAY := MOTION_DIR "\MotionWMTray.exe"
MOTION_PORT := 6123
WHEEL_COOLDOWN_MS := 150   ; niri's cooldown-ms

motionSocket := 0   ; {session, connection, socket}, kept open between commands

MotionCommand(command) => MotionRequest("command " command)

; Sends one message and returns the JSON reply, or "" if MotionWM isn't there.
; A restart of MotionWM breaks the open connection, so it's retried once.
MotionRequest(message) {
    global motionSocket
    ; Without a listener, Windows takes 2 s to give up on a local port.
    if !ProcessExist("motionwm.exe") {
        CloseMotionSocket()
        return ""
    }
    loop 2 {
        if !motionSocket
            motionSocket := OpenMotionSocket()
        if !motionSocket
            return ""
        if (reply := ExchangeOnSocket(motionSocket.socket, message)) != ""
            return reply
        CloseMotionSocket()
    }
    return ""
}

OpenMotionSocket() {
    static NO_PROXY := 1, UPGRADE_TO_WEB_SOCKET := 114
    static lib := DllCall("LoadLibrary", "Str", "winhttp", "Ptr")
    session := DllCall("winhttp\WinHttpOpen", "Str", "CapsEscSwap", "UInt", NO_PROXY, "Ptr", 0, "Ptr", 0, "UInt", 0, "Ptr")
    DllCall("winhttp\WinHttpSetTimeouts", "Ptr", session, "Int", 500, "Int", 500, "Int", 1000, "Int", 1000)
    connection := DllCall("winhttp\WinHttpConnect", "Ptr", session, "Str", "127.0.0.1", "UShort", MOTION_PORT, "UInt", 0, "Ptr")
    request := DllCall("winhttp\WinHttpOpenRequest", "Ptr", connection, "Str", "GET", "Str", "/", "Ptr", 0, "Ptr", 0, "Ptr", 0, "UInt", 0, "Ptr")
    DllCall("winhttp\WinHttpSetOption", "Ptr", request, "UInt", UPGRADE_TO_WEB_SOCKET, "Ptr", 0, "UInt", 0)
    socket := 0
    if DllCall("winhttp\WinHttpSendRequest", "Ptr", request, "Ptr", 0, "UInt", 0, "Ptr", 0, "UInt", 0, "UInt", 0, "Ptr", 0)
        && DllCall("winhttp\WinHttpReceiveResponse", "Ptr", request, "Ptr", 0)
        socket := DllCall("winhttp\WinHttpWebSocketCompleteUpgrade", "Ptr", request, "Ptr", 0, "Ptr")
    DllCall("winhttp\WinHttpCloseHandle", "Ptr", request)
    if socket
        return {session: session, connection: connection, socket: socket}
    DllCall("winhttp\WinHttpCloseHandle", "Ptr", connection)
    DllCall("winhttp\WinHttpCloseHandle", "Ptr", session)
    return 0
}

CloseMotionSocket() {
    global motionSocket
    if !motionSocket
        return
    for handle in [motionSocket.socket, motionSocket.connection, motionSocket.session]
        DllCall("winhttp\WinHttpCloseHandle", "Ptr", handle)
    motionSocket := 0
}

ExchangeOnSocket(socket, message) {
    static UTF8_MESSAGE := 2, UTF8_FRAGMENT := 3
    out := Buffer(StrPut(message, "UTF-8"))
    StrPut(message, out, "UTF-8")
    if DllCall("winhttp\WinHttpWebSocketSend", "Ptr", socket, "UInt", UTF8_MESSAGE, "Ptr", out, "UInt", out.Size - 1)
        return ""
    ; Pieces are joined as bytes: one can end in the middle of a character.
    data := Buffer(65536), used := 0
    loop {
        if data.Size - used < 16384
            data.Size *= 2
        if DllCall("winhttp\WinHttpWebSocketReceive", "Ptr", socket, "Ptr", data.Ptr + used, "UInt", data.Size - used, "UInt*", &read := 0, "UInt*", &type := 0)
            return ""
        used += read
        if type = UTF8_MESSAGE
            return StrGet(data, used, "UTF-8")
        if type != UTF8_FRAGMENT
            return ""
    }
}

; Set of the window handles MotionWM manages (handle → true).
GetManagedWindowHandles() {
    handles := Map()
    out := MotionRequest("query windows")
    pos := 1
    while pos := RegExMatch(out, '"handle":\s*(\d+)', &m, pos) {
        handles[Integer(m[1])] := true
        pos += m.Len
    }
    return handles
}

OverviewOpen() => WinExist("ahk_class MotionWM_Overview") != 0

; The tray program owns the session: --exit brings every window back first.
RestartMotionWM() {
    CloseMotionSocket()
    try RunWait('"' MOTION_TRAY '" --exit',, "Hide")
    if ProcessExist("motionwm.exe") {
        TrayTip("MotionWM didn't quit, so it wasn't restarted.", "MotionWM", 3)
        return
    }
    Run('"' MOTION_TRAY '"')
    ; Alt+Shift+E brings the taskbar back for plain Windows.
    if !taskbarHidden
        SetTaskbarHidden(true)
    if !ProcessExist("caelestia-shell.exe")
        RestartCaelestia()
}

WheelMotion(command) {
    static last := 0
    if A_TickCount - last < WHEEL_COOLDOWN_MS
        return
    last := A_TickCount
    MotionCommand(command)
}

; ── Alt+O: back to the window you came from ──────────────
; Fed by WindowEvents.ahk with every newly focused window.
currentWindow  := 0
previousWindow := 0

RememberFocus(proc, hwnd) {
    global currentWindow, previousWindow
    static WS_EX_TOOLWINDOW := 0x80
    static passing := MakeSet(["caelestia-shell.exe", "Flow.Launcher.exe", "Ditto.exe", "motionwm.exe", "SearchHost.exe", "StartMenuExperienceHost.exe", "ShellExperienceHost.exe"])
    if !hwnd || hwnd = currentWindow || passing.Has(proc)
        return
    try {
        if WinGetTitle("ahk_id " hwnd) = "" || WinGetClass("ahk_id " hwnd) ~= "^(Progman|WorkerW)$" || (WinGetExStyle("ahk_id " hwnd) & WS_EX_TOOLWINDOW)
            return
    } catch
        return
    previousWindow := currentWindow
    currentWindow := hwnd
}

FocusPreviousWindow() {
    DetectHiddenWindows(true)   ; this thread only: it may be on another workspace
    if previousWindow && WinExist("ahk_id " previousWindow)
        try WinActivate("ahk_id " previousWindow)
}

#HotIf ShouldRemap()
; The overview. Alt+Tab stays Windows' switcher, which also reaches other workspaces.
; Goes before *CapsLock in Remaps.ahk. Waits, or a held key would open and close it.
!CapsLock:: {
    MotionCommand("toggle-overview")
    KeyWait("CapsLock")
}
!SC029:: MotionCommand("focus --recent-workspace")   ; the ` key
!o::    FocusPreviousWindow()
!\::    MotionCommand("wm-toggle-pause")
!F9::   RestartMotionWM()
!WheelUp::    WheelMotion("focus --direction left")
!WheelDown::  WheelMotion("focus --direction right")
!+WheelUp::   WheelMotion("focus --prev-workspace")
!+WheelDown:: WheelMotion("focus --next-workspace")
#HotIf
