; Starts the desktop stack at logon, from a scheduled task (see CLAUDE.md).
; The Startup folder is too slow: Windows runs the Run-key apps first, one at a
; time with up to 30 s each, so Startup items began about 5 minutes after logon.
; MotionWM's own "Start with Windows" is off too, and Flow Launcher's
; "start on system startup" is off so it starts only from here.
#Requires AutoHotkey v2.0
#NoTrayIcon
#SingleInstance Off
OnError((*) => ExitApp(1))

; Raw Accel's driver forgets its settings at shutdown (the mouse rotation lives
; in settings.json there), so they're written to it again at every logon.
RawAccel := "C:\Program Files\RawAccel"
if FileExist(RawAccel "\writer.exe")
    Run('"' RawAccel '\writer.exe" settings.json', RawAccel, "Hide")

; Explorer's taskbar first: caelestia-win owns a Shell_TrayWnd of its own, which mustn't
; be there before Explorer creates the real one.
DetectHiddenWindows(true)
WinWait("ahk_class Shell_TrayWnd ahk_exe explorer.exe",, 30)

Programs := EnvGet("LOCALAPPDATA") "\Programs"
if !ProcessExist("MotionWMTray.exe")
    Run('"' Programs '\MotionWM\MotionWMTray.exe"')
if !ProcessExist("caelestia-shell.exe")
    Run('"' Programs '\caelestia-win\caelestia-shell.exe"')
; Squirrel's stub, which survives Flow updates (the real exe is in app-<version>\).
if !ProcessExist("Flow.Launcher.exe")
    Run(EnvGet("LOCALAPPDATA") "\FlowLauncher\Flow.Launcher.exe")
; Monitor brightness (Alt + volume knob), games included. Its own "launch at
; startup" is off so it starts only from here.
Twinkle := EnvGet("LOCALAPPDATA") "\Programs\twinkle-tray\Twinkle Tray.exe"
if FileExist(Twinkle) && !ProcessExist("Twinkle Tray.exe")
    Run('"' Twinkle '"')
; Live wallpaper, straight to the tray. Its own "start with Windows" is off so
; it starts only from here.
FrameRust := EnvGet("LOCALAPPDATA") "\Programs\frame-rust\frame-rust.exe"
if FileExist(FrameRust) && !ProcessExist("frame-rust.exe")
    Run('"' FrameRust '" --minimized')
Run(A_ScriptDir "\CapsEscSwap.ahk")
