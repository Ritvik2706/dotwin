; ── Keyboard lights: kbrgb (repo kbrgb/, deployed by deploy.sh) ──
; Per-key lighting for the Attack Shark X66: a base colour with a ripple from
; each keypress. It waits on key events and uses no CPU while idle. It quits for
; games (relaunch-after-game.ps1), and the keyboard then falls back to the
; effect saved in its vendor app.

KBRGB_EXE := EnvGet("LOCALAPPDATA") "\Programs\kbrgb\kbrgb.exe"

; Started here, so it comes back with the script at logon and after a game.
; Not restarted on a script reload: starting it again would replace it.
StartKeyboardLights() {
    if FileExist(KBRGB_EXE) && !ProcessExist("kbrgb.exe")
        Run('"' KBRGB_EXE '"')
}

#HotIf
