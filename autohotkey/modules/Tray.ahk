; ── Tray menu ────────────────────────────────────────────
; Check marks mirror the toggles; UpdateTray() refreshes them.

TRAY_REMAPS  := "Remaps`tWin+F1"
TRAY_TASKBAR := "Hide Windows Taskbar`tWin+F4"
TRAY_AWAKE   := "Caffeine`tAlt+Ctrl+I"

BuildTrayMenu() {
    A_TrayMenu.Delete()
    A_TrayMenu.Add(TRAY_REMAPS,     (*) => ToggleRemaps())
    A_TrayMenu.Add(TRAY_TASKBAR,    (*) => ToggleTaskbar())
    A_TrayMenu.Add(TRAY_AWAKE,      (*) => ToggleCaffeine())
    A_TrayMenu.Add("Reload Script", (*) => Reload())
    A_TrayMenu.Add("Edit Script",   (*) => Edit())
    A_TrayMenu.Add()
    A_TrayMenu.Add("Exit",          (*) => ExitApp())
}

UpdateTray() {
    A_IconTip := "CapsLock Remap"
    SetTrayCheck(TRAY_REMAPS,  remapsActive)
    SetTrayCheck(TRAY_TASKBAR, taskbarHidden)
    SetTrayCheck(TRAY_AWAKE,   caffeineOn)
}

; Shows the icon again under its final tooltip. After a restart the bar can miss the
; first one, and the bar then takes the script for dead (no brightness widget).
ReannounceTrayIcon() {
    A_IconHidden := true
    A_IconHidden := false
}

SetTrayCheck(item, on) {
    if on
        A_TrayMenu.Check(item)
    else
        A_TrayMenu.Uncheck(item)
}
