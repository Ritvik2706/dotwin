; Bridge for the Zebar bar: read or step Twinkle Tray's monitor brightness.
; Prints {"available":true,"level":60} to stdout.
;   AutoHotkey64.exe brightness.ahk get|up|down
; Twinkle Tray owns brightness (Alt + volume knob is a hotkey in its settings);
; this asks it over its named pipe and never talks to the monitor itself.
#Requires AutoHotkey v2.0
#NoTrayIcon
; Zebar can start a new run before the last one exits; without this, AutoHotkey's
; "already running, replace it?" prompt blocks each run forever and they pile up.
#SingleInstance Off
; Any error ends the run. A write to a closed stdout (Zebar quit mid-run) would
; otherwise show an unanswered error dialog, and the process would stay forever.
OnError((*) => ExitApp(1))

STEP       := 5     ; % per scroll notch, same as Twinkle Tray's hotkeys
; Hanging up before Twinkle Tray replies makes it show an "Uncaught Exception:
; write EPIPE" dialog, so wait far longer than a slow reply takes. Counted in
; polls (~15 ms each, about 30 s), not clock time: the clock runs on during
; sleep, so a run caught by it would give up the moment the PC woke.
MAX_POLLS  := 2000
action := A_Args.Length ? A_Args[1] : "get"

try {
    ; The first monitor's level; the hotkeys and steps move them all together.
    if !RegExMatch(AskTwinkle('{"type":"list"}'), '"brightness":(\d+)', &m)
        throw Error("no brightness")
    level := Integer(m[1])
    if action = "up" || action = "down" {
        delta := action = "up" ? STEP : -STEP
        AskTwinkle('{"type":"set","monitor":"all","vcp":"brightness","mode":"offset","value":' delta '}')
        level := Max(0, Min(100, level + delta))
    }
    FileAppend('{"available":true,"level":' level '}', "*")
} catch {
    ; Twinkle Tray not running, or no monitor it can control.
    FileAppend('{"available":false,"level":null}', "*")
}

; Sends one JSON command and returns the reply. Peeks before reading, since a
; plain read would block forever if Twinkle Tray hung.
AskTwinkle(json) {
    static GENERIC_READ_WRITE := 0xC0000000, OPEN_EXISTING := 3
    pipe := DllCall("CreateFileW", "Str", "\\.\pipe\twinkle-tray\cmds", "UInt", GENERIC_READ_WRITE,
        "UInt", 0, "Ptr", 0, "UInt", OPEN_EXISTING, "UInt", 0, "Ptr", 0, "Ptr")
    if pipe = -1
        throw Error("Twinkle Tray isn't running")
    try {
        msg := Buffer(StrPut(json, "UTF-8") - 1)
        StrPut(json, msg, msg.Size, "UTF-8")
        if !DllCall("WriteFile", "Ptr", pipe, "Ptr", msg, "UInt", msg.Size, "UInt*", 0, "Ptr", 0)
            throw Error("write failed")
        polls := 0
        loop {
            if !DllCall("PeekNamedPipe", "Ptr", pipe, "Ptr", 0, "UInt", 0, "Ptr", 0, "UInt*", &size := 0, "Ptr", 0)
                throw Error("pipe closed")
            if size
                break
            if ++polls > MAX_POLLS
                throw Error("no reply")
            Sleep(10)
        }
        reply := Buffer(size)
        if !DllCall("ReadFile", "Ptr", pipe, "Ptr", reply, "UInt", size, "UInt*", &got := 0, "Ptr", 0)
            throw Error("read failed")
        return StrGet(reply, got, "UTF-8")
    } finally
        DllCall("CloseHandle", "Ptr", pipe)
}
