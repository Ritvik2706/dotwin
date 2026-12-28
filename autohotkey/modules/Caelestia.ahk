; ── caelestia-win: restart — Alt+F7 ──────────────────────
; It reserves the screen's edges and gives them back only when it quits by
; itself, so it's asked the way Windows does at sign-out, and killed only if it
; doesn't answer. It follows display changes and Explorer restarts on its own.

CAELESTIA_EXE := EnvGet("LOCALAPPDATA") "\Programs\caelestia-win\caelestia-shell.exe"

StopCaelestia() {
    static WM_ENDSESSION := 0x16
    prev := DetectHiddenWindows(true)
    for hwnd in WinGetList("ahk_class CaelestiaShellWnd ahk_exe caelestia-shell.exe")
        try PostMessage(WM_ENDSESSION, 1, 0,, "ahk_id " hwnd)
    DetectHiddenWindows(prev)
    if ProcessWaitClose("caelestia-shell.exe", 4)
        ProcessClose("caelestia-shell.exe")
}

RestartCaelestia() {
    if ProcessExist("caelestia-shell.exe")
        StopCaelestia()
    Run('"' CAELESTIA_EXE '"')
}

#HotIf ShouldRemap()
!F7:: RestartCaelestia()
#HotIf
