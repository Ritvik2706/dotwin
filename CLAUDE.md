# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this repo is

Windows application dotfiles managed from WSL. Config files live here and are deployed to their real Windows locations via `deploy.sh`. The repo was created because WSL symlinks to Windows paths can't be tracked by git directly.

## Key commands

```bash
./deploy.sh deploy   # copy repo → Windows (runs automatically on git push via pre-push hook)
./deploy.sh sync     # copy Windows → repo (use this to pull in changes made outside the repo)
```

## Architecture

Each top-level directory maps to a Windows config location:

| Repo dir | Windows path |
|---|---|
| `autohotkey/` | `C:\Users\Ritvik\Documents\AutoHotkey\` |
| `motionwm/config.toml` (window manager; installed from its GitHub setup.exe to `%LOCALAPPDATA%\Programs\MotionWM\`, then deploy replaces its engine with one built with `slide.patch`) | `C:\Users\Ritvik\AppData\Roaming\MotionWM\config.toml` |
| `caelestia-win/` (the bar: caelestia-win plus `island.patch`, a black pill at the top that panels grow out of; deploy builds it, see its `README.md`) | `C:\Users\Ritvik\AppData\Roaming\caelestia-win\config.toml`, `%LOCALAPPDATA%\Programs\caelestia-win\caelestia-shell.exe` |
| `glazewm/`, `zebar/` (retired 2026-12-28, not deployed) | |
| `wezterm.lua` (see-through, so the live wallpaper shows; `TINT` is how dark. It can use a blurred still instead, `frame-rust/terminal-blur.png`: run `frame-rust/blur.py` after changing the wallpaper. Windows' acrylic vanishes in MotionWM's slides) | `C:\Users\Ritvik\.wezterm.lua` |
| `.wslconfig` | `C:\Users\Ritvik\.wslconfig` |
| `flowlauncher/` (retired 2026-12-29, not deployed: the pill's own launcher replaced it, see `caelestia-win/README.md`) | |
| `powertoys/settings.json` | `C:\Users\Ritvik\AppData\Local\Microsoft\PowerToys\settings.json` |
| `powertoys/keyboard-manager/default.json` | `C:\Users\Ritvik\AppData\Local\Microsoft\PowerToys\Keyboard Manager\default.json` |
| `powertoys/fancyzones-settings.json` | `C:\Users\Ritvik\AppData\Local\Microsoft\PowerToys\FancyZones\settings.json` |
| `obs-studio/` | `C:\Users\Ritvik\AppData\Roaming\obs-studio\` |
| `sioyek/` | `C:\Users\Ritvik\AppData\Local\Programs\sioyek\` |
| `mpv/` | `C:\Program Files (x86)\mpv\portable_config\` |
| `rawaccel/settings.json` (deploy also runs `writer.exe` to load it; mouse rotation −2°, no acceleration; the lookup-table curve (1.0× up to 8 counts/ms, smooth rise to 1.5× by 30) is kept in `data`, so setting `mode` back to `lut` re-enables it) | `C:\Program Files\RawAccel\settings.json` |
| `kovaaks/config/` (engine settings: graphics, resolution, input) | `%LOCALAPPDATA%\FPSAimTrainer\Saved\Config\WindowsNoEditor\` |
| `kovaaks/savegames/` (sens/FOV, crosshair, themes, playlists, scenarios, weapons; deploy skips while KovaaK's runs, since it rewrites them on exit) | `C:\Program Files (x86)\Steam\steamapps\common\FPSAimTrainer\FPSAimTrainer\Saved\SaveGames\` |
| `kovaaks/stats/` (score history CSVs; sync only, never deployed) | `...\FPSAimTrainer\FPSAimTrainer\stats\` |
| `kbrgb/` (Rust; deploy cross-compiles it with `~/.cargo/bin/cargo --target x86_64-pc-windows-gnu`, stops the running copy, replaces the exe and starts it again) | `%LOCALAPPDATA%\Programs\kbrgb\kbrgb.exe` |
| `frame-rust/settings.json` (live wallpaper; deploy skips while it runs, since it rewrites them. `autostart.ahk` starts it, so keep its own "start with Windows" off, and `relaunch-after-game.ps1` stops it for games. The app itself is installed from its GitHub MSI) | `C:\Users\Ritvik\AppData\Roaming\frame-rust\settings.json` |
| The wallpapers to pick from in frame-rust (`settings.json` has the current one; the videos are MoeWalls' originals without sound, most of them 4K; `far-from-home` is re-encoded, because the original has one bright frame at 28.95 s that flashed once a loop): `frame-rust/shadow-king.mp4`, `zenitsu.mp4`, `miles-morales.mp4`, `kabuki.mp4`, `goku-nimbus.mp4`, `skyline-sakura.mp4`, `gojo-sukuna.mp4`, `goku-sunset.mp4`, `thorfinn.mp4`, `far-from-home.mp4`, `sunset-cat.png` and `reliquary-loop.mp4` (`render.py` makes it from `wallhaven-zpqr1w.png`) | `C:\Users\Ritvik\Pictures\Wallpapers\` |
| `windows/tweaks.ps1` (not deployed; run by hand, `-Restore` undoes it: classic right-click menu, faster key repeat and submenus, no window shadows) | HKCU registry |
| `cursors/` (not deployed: `generate.py` builds `island/`, the black pill look; and `islandring/`, the same with a plain dot for the arrow (the user found a ring round it distracting, a glow ugly, and a spinning ring for loading too much like Android) and everything in kbrgb's lime, on trial since 2026-12-29; `install.ps1` installs `island`, `-Set islandring` or `-Set reliquary` (the old gothic set) another, `-Restore` with the same `-Set` puts back what was there before it. Over links `islandring` locks on instead of showing the hand: `link.ani`, the dot opens into a crosshair with a red dot; for resizing and moving the dot parts into drops around a red dot (no arrows, by the user's choice). The hand, `link.cur`, is the same in the other two: the user likes it, don't change it) | `%LOCALAPPDATA%\Microsoft\Windows\Cursors\<set>\` |

## deploy.sh internals

- `set -euo pipefail` — aborts on any error except explicitly handled ones
- `copy_dir src dest [names...]` — `cp -r src/. dest/` with `mkdir -p`, then removes listed names from dest
- `copy_app_files src dest` — for files the apps rewrite themselves (PowerToys, OBS, KovaaK's, frame-rust's settings): one that's newer on Windows is kept and reported, so a push can't undo scores or settings changed there; `sync` first, then deploy
- `deploy_wallpapers running` — copies changed wallpapers, except the one on screen while frame-rust runs
- `clean_after_copy dest [find-predicates...]` — post-copy `find ... -delete` for things like `*.bak` and `*.log`
- `try_privileged_copy src dest label` — wraps `cp -r` with a graceful fallback message when write access to Program Files is denied

## Elevation requirement

`mpv/` deploys to `Program Files (x86)`, which requires admin privileges from WSL. The deploy script handles this gracefully: it prints manual copy instructions if the write fails rather than aborting. The `sync` direction (Windows → repo) always works without elevation since those paths are readable.

`sioyek/` was moved to `AppData\Local\Programs\sioyek\` specifically to avoid this — no elevation needed.

## Git hook setup

`hooks/pre-push` is tracked in the repo. Git is pointed at it via:
```
core.hooksPath = hooks   # stored in .git/config, set during initial setup
```
After cloning on a new machine, run `git config core.hooksPath hooks` once to re-activate it.

The hook always exits 0 so a deploy failure never blocks a push.

## MotionWM and caelestia-win

They replaced GlazeWM and Zebar on 2026-12-28, and the pill's launcher (Alt+D) replaced Flow Launcher on 2026-12-29. **Where the sections below mention GlazeWM, Zebar, Flow Launcher, `stop-glazewm.ps1` or `brightness.ahk`, that describes the retired setup**; the AutoHotkey, game and taskbar notes otherwise still hold, with `stop-desktop.ps1` in place of `stop-glazewm.ps1`.

- MotionWM runs in its `niri` style: every workspace is a scrolling strip, workspaces 1-5 are named (so they stay when empty) and there's always one more empty one. Check a config with `motionwm.exe config-check <file>`; deploy reloads it when it changed, as does Alt+Shift+C, but `[bar_compat]` needs a restart (Alt+F9).
- `motionwm/slide.patch` makes workspaces slide the whole height of the screen, behind the bar, as in niri (upstream cuts them off at the work area). `build.sh` cross-compiles the pinned release in `~/.cache/motionwm-patched` (`--save` writes edits there back to the patch), `shaders.ps1` compiles its shaders with Windows' compiler, `install.ps1` swaps the exe. MotionWM's own updater or setup.exe puts the original back: raise `COMMIT` and deploy again. The originals are `*-stock.exe` beside it.
- The same patch stops see-through windows turning black in a slide that starts right after another (MotionWM stacked two live pictures), and makes `border_width` a smooth round ring (for a floating window only while it has the focus). `MotionWMSettings.exe --bars` draws the ring at rest (`desktop/ui/Bars.cs`, built on Windows), the engine draws it on moving tiles. Ordinary screenshots (`CopyFromScreen`) leave the ring out; ffmpeg's `gfxcapture` shows it. The engine also follows Windows' "Show shadows under windows", which is off (`windows/tweaks.ps1`): a shadow jumps to the other window with the focus, and hangs into the screen from a window that has slid off it, which flashes on a colourful wallpaper.
- `renderer = "hybrid"` must stay set: without the line MotionWM uses `legacy`, which has no overview.
- MotionWM's keys are in `[niri.bindings]`. It can't name `` ` ``, `\`, `,`, `.`, Home, End, CapsLock or the wheel without Win, and it ignores simulated key presses, so `autohotkey/modules/MotionWM.ahk` sends those as commands over its WebSocket (`ws://127.0.0.1:6123`, GlazeWM's protocol). Only exact paths in `trusted_clients` may connect. The built-in defaults (`binding()` in its `src/input.rs`) stay active unless they're rebound or set to `unbind`; one that AutoHotkey also uses goes to whichever started last. Alt+Shift+Q (stop tiling) is fixed.
- `slide.patch` also adds `width` (percent) to window rules: the column a window opens in gets that width. `launchers-main` uses it to open Steam, Battle.net and the like full width; their side windows (sign-in, friends) still float. `width` on another rule works the same, for example `to-browser`.
- And it adds H/J/K/L to the arrow keys that move the focus in the overview (`overview_key()` in `src/input.rs`; those keys can't be set in the config).
- The overview leaves out empty workspaces, also from `slide.patch` (`overview_workspaces()` in `src/model/workspace.rs`): it shows those with windows, the current one, and one empty one after the last window. Everywhere else 1-5 stay.
- Window borders are macOS-like greys from `slide.patch`: a black hairline with a light rim inside it, brightest along the top. Tiled windows have niri's corners (`corner_radius = 24`, continuous, spread over 1.84x), and those without the focus are `unfocused_dim` percent darker, which is how the focus shows. `rim()`/`cut_depth()` in `frame.rs` draw it in slides, `Rim()`/`Depth()` in `Bars.cs` at rest: change both. Floating windows and dialogs keep Windows' 8 px (`edge_light()`, `DrawRing`), since the wallpaper isn't what's behind them.
- Windows has no setting for the radius, so `Cut()` in `Bars.cs` covers the corners with live thumbnails of `Progman`. A thumbnail ignores the window's region and fills its whole rectangle (it once covered every window), so each corner is made of a few strips. Don't use `SetWindowRgn` on the apps: they lose their title bar. `corner_radius = 8` turns it off.
- `autohotkey/modules/Borders.ahk` takes the two border colours from `autohotkey/wallpaper-colors.txt` (the wallpapers' own colours are there, commented out) and writes them to the deployed config when the script starts and after frame-rust's window loses the focus. The two `*_border_hex` in the repo's `config.toml` are only the starting value; `deploy.sh` keeps each side's own.
- It isn't elevated, so its shortcuts don't work while an administrator window (Task Manager) has the focus.
- In the niri style a lone column keeps its width (Alt+F fills the screen); niri's auto-fit has no setting here.
- Start and stop it through `MotionWMTray.exe` (`--exit` brings every window back). `motionwm.exe recover` shows windows a crash left hidden. Its "Start with Windows" stays off: `autostart.ahk` starts it.
- caelestia-win reserves the screen's edges and gives them back only when it exits by itself: post `WM_ENDSESSION` to it (`Caelestia.ahk`, `stop-desktop.ps1`), don't kill it. In the stock `frame` style, scrolling on the lower half of its bar sets the monitor's brightness over DDC/CI, behind Twinkle Tray's back; the island only scrolls the volume.
- The taskbar belongs to `TaskbarHiding.ahk` (Win+F4), so MotionWM's `hide_taskbar` stays false. Alt+Win no longer toggles it, since Win+Alt is niri's Mod+Alt.
- `docs/2026-12-28-desktop-switch.md` tells what changed in the switch, what was tried and dropped, and what's still unchecked.
- To go back: `~/.local/share/dotwin-glazewm-backup/` has the old `autohotkey/`, `deploy.sh` and `CLAUDE.md`; GlazeWM and Zebar are still installed.

## Game mode

What starts it and the display settings are under "AutoHotkey: gaming / display behaviour". Besides MotionWM, the bar and the script, `relaunch-after-game.ps1` closes the apps listed in `$GameApps` in `autohotkey/game-apps.ps1` and opens again exactly those it closed: Zen, Brave, Edge, Claude, frame-rust, Ditto, Spotify, OneDrive, Unified Remote and every launcher the game doesn't need (all launchers stay if the game can't be matched to one).

- Stay open by choice: OBS, Discord, Twinkle Tray, WezTerm and WSL. KovaaK's and GTA V don't start game mode. Apps that can hold unsaved work (VS Code, Obsidian, Premiere) are left out too, since their "Save changes?" would come up over the game.
- `powershell -File game-apps.ps1 -ListFor cod.exe` shows what would quit, without doing it.
- Browsers are asked with `WM_QUERYENDSESSION`/`WM_ENDSESSION`, which saves all their windows. It must go to a real browser window: the IME and caps-lock helper windows in the same process answer yes and do nothing.
- It's dot-sourced, so its `param` names overwrite the caller's variables: don't call one `$Game`.
- `relaunch.log` next to the scripts on Windows says what was closed for each game, what was opened again and what couldn't be. A process stays listed for some 50 ms after it exits, so check `HasExited`, not just `Get-Process`.
- Test it with windows on a separate desktop (`CreateDesktop`), not on the user's screen.

## Startup

The "Desktop autostart" task runs `autostart.ahk`, which starts MotionWM, the bar, Twinkle Tray, frame-rust and the script. Besides it, only Ditto (Run key) and OBS (Startup folder) start by themselves; keep the apps' own "start with Windows" off.

## Zebar bar (retired)

`zebar/settings.json` starts pack `ritvik.glazewm-bar`, which Zebar loads from its downloads dir (not `.glzr\zebar\`). The bar's full source (React + Vite) lives in `zebar/glazewm-bar/`; **read its `README.md` first** — it maps every widget to its file, lists the PowerShell helpers in `scripts/`, and explains how to add a widget.

- `deploy.sh` builds the bar (`npm ci` if needed, then `npm run build`, in WSL) and installs `zpack.json`, `scripts/*.ps1` and `dist/` into the pack folder. A failed build leaves the deployed UI untouched. `node_modules/` and `dist/` are gitignored.
- `sync` only pulls back `zpack.json` and `scripts/`; the UI is generated, so edit it here.
- Anything the bar runs through Zebar's `shellExec` (the scripts, `nvidia-smi`, `taskbar.ahk`, power commands) needs a `shellCommands` privilege in `zpack.json`; new privileges only take effect after Zebar restarts (Alt+F7).
- Machine-specific paths are in `src/config.js`; colours and sizes in `src/styles/theme.css`.
- The tray's overflow and the start button's menu are drop-down widget windows (`tray` and `start` in `zpack.json`, sources `src/tray/` and `src/start/`), both on `src/lib/panelLink.js`: started hidden by the bar and shown under their button. They have no providers of their own: the bar sends them a state snapshot and runs their clicks over Tauri events. A new widget or `includeFiles` entry in `zpack.json` also needs a Zebar restart (Alt+F7).
- Zebar's glazewm provider misses windows opening and closing, so the window list comes from `src/lib/monitorTree.js`, which has its own GlazeWM connection. Zebar also never removes icons of crashed apps; `widgets/systray/useDeadIcons.js` finds them. Everything the bar launches goes through Zebar's shell API, not GlazeWM's `shell-exec`, which Zebar has deprecated for widgets.
- Never subscribe to Zebar's `media` provider: in 3.3.1 it corrupts `zebar.exe`'s heap (`0xc0000374` in ntdll, freed from `Windows.Media.MediaControl`) and the bar dies. Now playing comes from `scripts/media.ps1` through `src/lib/nowPlaying.js`. Crash dumps land in `%LOCALAPPDATA%\CrashDumps`.
- GlazeWM has no automatic layouts, so `src/lib/dwindle.js` does Hyprland's dwindle: on each focus change it sets the tiling direction along the focused window's longer side. It needs Zebar running.
- GlazeWM keeps a window that hides itself on a hidden workspace until its process exits, and its `ignore` is permanent, so it can't clear those. After closing a window on a hidden workspace, the bar checks `windowvisible.ps1` and drops it (`markWindowHidden`) until it takes focus again.
- GlazeWM re-runs window rules when a window's title changes, and an `ignore`d window stays ignored until it's closed. So any `ignore` rule matching `window_title` must exclude everyday apps with `not_regex`, or a browser tab can untile the browser permanently.
- A monitor starts on the first workspace bound to it (`bind_to_monitor`), so 1-6 must stay on monitor 0, the only one with a single monitor.
- GlazeWM 3.10 crashes on its way out (`c0000005` at offset `42f8d6` in the event log, each time a game starts and it's told to quit). It's harmless.
- GlazeWM 3.10 can't parse key bindings containing a YAML escape: use names like `alt+oem_pipe`, not `"alt+\\"`.

## Keybindings

They follow `dotnix/niri/conf/binds/`. Alt on Windows is the same physical key as niri's Mod (keyd maps it to Super on Linux). `motionwm/config.toml` owns window and workspace keys; `autohotkey/modules/` owns app and system keys. A key bound in both fires twice. `Alt+Shift+/` shows the sheet (`KEY_SHEET` in `modules/Session.ahk`): update it with any key change. Not mapped, because MotionWM has no equivalent: tabbed columns, the monitor keys, Home/End, Mod+drag (it's Win+drag). `focus_follows_cursor` stays off because the launcher and Ditto close when they lose focus.

## AutoHotkey layout

`autohotkey/CapsEscSwap.ahk` is the one always-running script; it `#Include`s the feature modules in `autohotkey/modules/` (its header lists what each one does) and then starts them. Modules only define state, functions and hotkeys; timers, message handlers and other side effects run from the `Startup` section at the bottom of `CapsEscSwap.ahk`, after all state exists. Every module must end with `#HotIf` reset, since `#HotIf` carries over into the next include. Nothing polls: `modules/WindowEvents.ahk` gets foreground-change (WinEvent hook) and window-created (shell hook) events and feeds game detection and the Sioyek titlebar. Games need no hotkey gating, since the script quits for them (next section); new hotkeys use `#HotIf ShouldRemap()`, which is just the Win+F1 switch. `modules/ErrorLog.ahk` is included first and sends uncaught errors to `errors.log` instead of a dialog; check that file if a hotkey seems dead. Launchers find windows with `FindAppWindow`, not `WinExist`: GlazeWM cloaks windows on other workspaces and AutoHotkey treats cloaked as hidden, so `WinExist` misses them and a second copy opens. `WinActivate` on a cloaked window makes GlazeWM switch to its workspace. `glazewm query` prints JSON (`{"data":true,...}`), so go through `GlazeQuery`, which also times out. The window's process name falls back to the process-list snapshot when anti-cheat denies opening the game's process. Keep it event-driven: no timers that run all the time. `taskbar.ahk` and `brightness.ahk` are short-lived bridges Zebar runs; `taskbar.ahk` finds the main script by its window title, so don't rename `CapsEscSwap.ahk` (`brightness.ahk` talks to Twinkle Tray instead). Games: see the next section. The bar won't launch the `.ahk` bridges while the script's tray icon (tooltip prefix `CapsLock Remap`; the script shows it again 2 s after starting, since Zebar can miss it after a restart) is missing, or before the systray provider has reported (`src/lib/ahk.js`); every bridge call must check `isAhkRunning`. OnExit callbacks must not return non-zero (that cancels the exit), so don't use fat arrows around DllCalls there. The bridges must keep `#SingleInstance Off`: with AutoHotkey's default, a run that overlaps the previous one shows an unanswered "replace it?" prompt and never exits, and Zebar's polling piles hundreds of them up. They must also keep their `OnError` exit, or a write to a closed stdout (Zebar quit mid-run) leaves an unanswered error dialog. Check syntax without running anything: `"/mnt/c/Program Files/AutoHotkey/v2/AutoHotkey64.exe" /ErrorStdOut=UTF-8 /validate 'C:\Users\Ritvik\Documents\AutoHotkey\CapsEscSwap.ahk'` (run it from a Windows directory such as `/mnt/c/Users/Ritvik`).

## AutoHotkey: gaming / display behaviour

`autohotkey/autostart.ahk` runs from the logon scheduled task "Desktop autostart": it loads Raw Accel's settings into its driver (which forgets them at shutdown) and starts GlazeWM, Flow Launcher and the script, so none of them may also be in the Startup folder (a second GlazeWM shows "Platform error: Another instance of the application is already running"). The Startup folder waits behind the Run-key apps, which Windows starts one at a time with up to 30 s each, about 5 minutes in all. `autohotkey/pre-game.ps1` is run by hand before a game (Desktop shortcut) to free RAM: it closes idle launchers, offers to close heavy windowed apps and shut down WSL, and trims the working sets of what's left. It refuses to run while anything in `anticheat-games.txt` is open, so it never touches a game. Don't call it from game detection, since `wsl --shutdown` closes every WSL terminal. Quit GlazeWM only through `autohotkey/stop-glazewm.ps1` (Alt+Shift+E and Alt+F9 run it): plain `wm-exit` and GlazeWM's tray Exit leave windows on hidden workspaces cloaked, so they're invisible and the next GlazeWM won't manage them. The script notes GlazeWM's window handles, stops Zebar, runs `wm-exit` and uncloaks those handles, and takes always-on-top off the windows GlazeWM had fullscreen (its `shown_on_top` sets it and `wm-exit` leaves it, so a borderless game would cover everything; `relaunch-after-game.ps1` does the same for the game's windows 2 s later, for one that went fullscreen after the query); before that it moves every window onto the focused workspace, games included, so with GlazeWM gone everything open is laid out in one place. Alt+Shift+E also brings the taskbar back (`taskbar.ahk show`); the game path passes `-KeepTaskbar`, and Alt+F9 passes `-NoGather` (no moves, no taskbar) and re-hides the taskbar after restarting. Every CLI call has a timeout, and if GlazeWM can't answer it finds cloaked app windows itself. GlazeWM runs elevated, so it can't be killed from a normal process (`Access is denied`): if it really hangs, it needs `Stop-Process -Name glazewm,glazewm-watcher -Force` from an admin shell. A keybinding command that fails opens a modal "Non-fatal error" dialog, and GlazeWM's whole loop blocks until it's dismissed: nothing tiles, and `glazewm query` hangs. So check for that dialog before assuming GlazeWM is frozen, and don't bind commands that can fail, like `focus --monitor <n>` with one monitor plugged in. The same command through the CLI or the bar's `runCommand` only returns an error, so test commands that way. To rescue a stranded window: `stop-glazewm.ps1 -Handles <hwnd>`. Before updating Zebar, make sure no old `zebar.exe` is left: it keeps port 6124 and the new one shows a 404.

**GlazeWM, Zebar, Flow Launcher and `CapsEscSwap.ahk` all quit while a game runs, and come back after it.** Nothing is paused or kept running around a game, so there's no state to get stuck, nothing for an anti-cheat to flag, and everything starts fresh at the normal resolution. A game is a process in `autohotkey/anticheat-games.txt` (CoD is listed there; caught when it opens any window, so before the anti-cheat's first scan), or any focused window `IsGameWindow` recognises, unless it's in `notGames` (`modules/AntiCheatGames.ahk`). Shader preloads (windowless `cod.exe +ogu_mode` from Battle.net, `vodka-continued.exe prepare-shaders` from Vodka's launcher) aren't games: `StartGameWatch` and `relaunch-after-game.ps1` both skip them, and they must agree or they restart each other. `QuitForGame` starts `relaunch-after-game.ps1` hidden and exits at once with `EXIT_FOR_GAME`, which skips the exit-time taskbar restore; it must never wait on anything. The PowerShell script runs `stop-glazewm.ps1` and kills Flow Launcher, then waits in `Wait-Process`, and 10 s after the last game exits starts GlazeWM, whose `startup_commands` start Zebar, then Flow Launcher (if it was running) and the script. Workspaces aren't kept across that: windows go back through `window_rules`, and the rest land on the focused workspace. So remaps don't run in a game (the brightness knob does: it's Twinkle Tray's), and a lone Win tap can open Start. Call of Duty runs exclusive fullscreen at its own 1728x1080, so the desktop's resolution is left alone (setting it gained no frame rate); for as long as it's open `relaunch-after-game.ps1` sets 65% NVIDIA digital vibrance (78% made dark areas harder to see), a 1.2 contrast S-curve (a gamma ramp; `Gamma` and `Shadows` lift the dark end and `Brightness` raises the monitor's over DDC/CI, all left off because they looked bright, grey and washed out) (`$CodDisplay`; the Win32 and NVAPI calls are in `game-display.ps1`) and restores them all when it exits. Only add things there that act after the game's frame is drawn, like these: nothing that costs frame rate, so no NVIDIA game filters. Fortnite gets the same treatment from `$FortniteDisplay`: 65% vibrance, a milder 1.1 contrast curve (its interiors, where first-person fights happen, darken under CoD's 1.2), no dot, since Fortnite draws its own crosshair, and a 1728x1080 desktop mode (`Mode`, set with `CDS_FULLSCREEN` so it never reaches the registry) for as long as it runs: Fortnite stays windowed fullscreen, which always takes the desktop's resolution and can't stretch by itself, so this is how it gets CoD's 16:10 stretch without an exclusive mode switch on alt-tab. `game-display.ps1 -Gamma <n> -Shadows <n> -Contrast <n>` tries a curve by hand. A thread of that PowerShell process re-applies the curve on `WM_DISPLAYCHANGE` (the game's mode switches, including alt-tab, can reset it) and draws a centre-dot crosshair (`Dot`, `DotOutline`, `DotColor` in `$CodDisplay`), off by default (`DotShown`) and switched by clicking its tray icon (in Explorer's tray, reachable because the hidden taskbar comes back as an auto-hide one once the script isn't there to re-hide it), with no window or hook while it's off: a dot-sized, click-through, always-on-top layered window that is painted once per resolution (as an ellipse in the stretched mode, so it looks round), re-centres on `WM_DISPLAYCHANGE` and shows only while a game has the focus (an out-of-context WinEvent hook on focus changes, which asks `GetForegroundWindow` rather than trusting the event's window, and again 300 ms later, because the event alone misses windows that open and close at once), so nothing polls or redraws. `game-display.ps1 -Restore` undoes a mode left behind. VibranceGUI must stay uninstalled, or it fights over both. Display changes outside games (`WM_DISPLAYCHANGE`, Explorer restart) restart Zebar only if the primary monitor's work area has lost the strip. The Windows taskbar is normally hidden outright, since Zebar replaces it (`modules/TaskbarHiding.ahk`): auto-hide releases its strip, its windows are hidden so nothing slides up at the bottom edge, and a WinEvent hook on Explorer's "window shown" events hides it again whenever Explorer brings it back (no polling). A lone Win tap is blocked so Start never opens; the bar's start button opens it on right-click (`taskbar.ahk start`). Alt+Win (either order) or Win+F4 toggles the taskbar. The module only ever touches Explorer's taskbar windows, never Zebar's own hidden `Shell_TrayWnd`, which receives tray-icon updates; once hidden, AutoHotkey's `Win*` functions can't see the taskbar without `DetectHiddenWindows`, so go through `TaskbarWindows()`. GlazeWM ignores commands while paused (Alt+\), so then the Zebar open-apps island's click calls `taskbar.ahk focus <hwnd>`, which reaches `ActivateLikeTaskbar`: it sends `SC_RESTORE` if the window is minimized, then calls `SwitchToThisWindow` and `WinActivate`. Monitor brightness belongs to Twinkle Tray, not the script, so it keeps working in games: Alt + volume knob is `Alt+VolumeUp`/`Alt+VolumeDown` (±5%, all monitors) under `hotkeys` in `%APPDATA%\twinkle-tray\settings.json`. That file isn't tracked, and Twinkle Tray rewrites it, so quit it before editing. `autostart.ahk` starts it; keep its own "launch at startup" off. The Zebar brightness widget reads and steps it through `brightness.ahk`, over the named pipe `\\.\pipe\twinkle-tray\cmds`. Twinkle Tray trusts its own last level rather than reading the monitor, so don't set brightness over DDC/CI from anywhere else. Deploy restarts the running AutoHotkey script when a file in `autohotkey/` changed and it parses; a broken one is copied but the old one keeps running.

## Keyboard lights (kbrgb)

`kbrgb/` drives the Attack Shark X66's per-key lighting (a moving aurora background, cyan stars, a lime glow on each pressed key; a ripple that's off by default) over HID feature reports, the protocol its vendor app uses (`src/device.rs` has the details). The frames it sends live only in the keyboard's RAM and expire 1–3 s after the last one, so it resends the current frame once a second. A moving background sends ~30 frames a second while the screen is on and stops while it's off; with a still background it only wakes for key events. It never writes the keyboard's saved settings, so whatever is set in the vendor app is the fallback when kbrgb isn't running. It is not started automatically for now: adding `StartKeyboardLights()` (`modules/KeyboardLights.ahk`) back to `CapsEscSwap.ahk`'s Startup section makes the script start it, and `relaunch-after-game.ps1` already runs `kbrgb quit` for a game. Change it at run time with `kbrgb send ...` and check a look without the keyboard with `kbrgb preview T` (both in `src/main.rs`); colours and timings are in `src/config.rs` and `src/scene.rs`.

## Gitignored intentionally

- `*.log`, `*.bak` — runtime noise from Windows apps
- `mpv/cache/` — mpv watch history and thumbnail cache
- `frame-rust/*.mp4` (except `reliquary-loop.mp4`), `sunset-cat.png`, `terminal-blur.png` — wallpapers: 400 MB of other people's work. They live in `Pictures\Wallpapers` (videos from moewalls.com, audio removed); deploy skips the ones missing here
- `glazewm/.claude/`, `zebar/.marketplace/` — app-internal dirs that land in those folders on Windows
- `zebar/glazewm-bar/node_modules/`, `zebar/glazewm-bar/dist/` — bar dependencies and build output (deploy rebuilds)
- `.claude/` — Claude Code project metadata

## Sioyek config

Sioyek is a keyboard-driven PDF viewer. Its config files live in `C:\Program Files\sioyek\` (mapped from `sioyek/` in this repo):

- `prefs.config` / `keys.config` — base defaults shipped with sioyek; tracked here as-is
- `prefs_user.config` / `keys_user.config` — user overrides; these take priority and are where all customization goes

**Key concepts:**
- `:` opens the command palette
- `j`/`k` move the visual mark (reading ruler) line-by-line; right-click to place it
- `space`/`S-space` scroll pages; `/` or `C-f` to search
- `F8` dark mode, `F11` fullscreen, `F5` presentation mode
- **Portals** (`p`) — link two locations in a document (e.g. citation ↔ reference); opens both in a helper window side-by-side
- **Marks** — `m`+letter to set, `` ` ``+letter to jump back; lowercase = document-local, uppercase = global
- **Bookmarks** — `b` to add, `gb` to list
- **Highlights** — select text, press `h`, then a letter (a–z, 26 color types)
- `f` opens PDF links via keyboard (vimium-style)

**Color format in prefs:** 0.0–1.0 per channel (not 0–255).

**Setting as Windows default:** Settings → Apps → Default apps → search "pdf" → change `.pdf` association to `sioyek.exe`.

## Git identity

Commits use account `Ritvik2706`. Do not add `Co-Authored-By` trailers to commits.
