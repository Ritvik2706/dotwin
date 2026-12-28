; ── Window borders that match the wallpaper ──────────────
; Looks up the wallpaper frame-rust shows in wallpaper-colors.txt, writes its two
; colours into MotionWM's config and has MotionWM reload it. Runs when the
; script starts and each time frame-rust's window loses the focus, since that's
; where wallpapers are picked.

WALLPAPER_SETTINGS := A_AppData "\frame-rust\settings.json"
WALLPAPER_COLORS   := A_ScriptDir "\wallpaper-colors.txt"
MOTION_CONFIG      := A_AppData "\MotionWM\config.toml"

MatchBorders() {
    try {
        name := "default"
        if RegExMatch(FileRead(WALLPAPER_SETTINGS, "UTF-8"), '"wallpaper_path":\s*"([^"]+)"', &m)
            SplitPath(StrReplace(m[1], "\\", "\"),,,, &name)
        colors := BorderColors(name)
        if !colors
            return
        old := FileRead(MOTION_CONFIG, "UTF-8")
        new := RegExReplace(old, 'm)^(focused_border_hex = )"[^"]*"', '$1"' colors[1] '"')
        new := RegExReplace(new, 'm)^(unfocused_border_hex = )"[^"]*"', '$1"' colors[2] '"')
        if new = old
            return
        file := FileOpen(MOTION_CONFIG, "w", "UTF-8-RAW")
        file.Write(new)
        file.Close()
        MotionCommand("wm-reload-config")
    }
}

; The two colours of a wallpaper, or of "default" if it isn't listed.
BorderColors(name) {
    fallback := 0
    loop read WALLPAPER_COLORS {
        if !RegExMatch(A_LoopReadLine, "^([^#\s]\S*)\s+(#[[:xdigit:]]{6})\s+(#[[:xdigit:]]{6})", &m)
            continue
        if m[1] = name
            return [m[2], m[3]]
        if m[1] = "default"
            fallback := [m[2], m[3]]
    }
    return fallback
}

; From WindowEvents.ahk, for every focus change.
NoteWallpaperApp(proc) {
    static inFrameRust := false
    if inFrameRust && proc != "frame-rust.exe"
        SetTimer(MatchBorders, -1000)   ; once: gives frame-rust time to save
    inFrameRust := proc = "frame-rust.exe"
}
