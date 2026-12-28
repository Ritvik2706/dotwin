# 28 December 2026: the switch to MotionWM and the island

What changed on the Windows desktop that day, and why. `CLAUDE.md` describes how things
work now; this is the story and the loose ends. **Nothing here is committed yet.**

## In short

| | Before | Now |
|---|---|---|
| Window manager | GlazeWM | MotionWM 0.2.2, `niri` style, with our `slide.patch` |
| Bar | Zebar (`ritvik.glazewm-bar`) | caelestia-win 0.2.0 with our `island.patch`: a black pill |
| Wallpaper | a still picture | frame-rust, live videos |
| Terminal | 90% opaque | see-through, darkened by `TINT = 0.85` |
| Launcher, clipboard | Flow Launcher, Ditto | the same |
| Monitor brightness | Twinkle Tray | the same; the bar no longer touches it |

GlazeWM and Zebar are still installed, but don't start.

## 1. Live wallpaper (frame-rust)

- Installed 3.5.0; it was at 3.6.0 later that evening. Starts at logon through
  `autostart.ahk`, quits for games.
- The first wallpaper was a loop we made ourselves from the silver-on-black figure
  (`frame-rust/render.py`). Then the sunset cat, Kabuki, Miles Morales, Zenitsu and more.
- To choose from: `shadow-king`, `zenitsu`, `miles-morales`, `kabuki`, `goku-nimbus`,
  `skyline-sakura`, `gojo-sukuna`, `goku-sunset`, `thorfinn`, `far-from-home`,
  `reliquary-loop` (videos) and `sunset-cat` (picture).
- First 1080p, 30 fps copies, then swapped for the originals without sound, to have the
  highest resolution. Eight are 4K; Kabuki came as 1440p, Miles Morales and Goku on the
  Nimbus as 1080p. The screen is 1080p, so frame-rust scales them down.

## 2. GlazeWM to MotionWM

- Set up after `dotnix/niri`: scrolling strips, five named workspaces, Alt as Mod. App
  shortcuts and the workspaces apps open on stayed the same. Alt+Shift+/ shows all keys.
- MotionWM can't bind some keys (Alt+Tab, Alt+`, Alt+\, Alt+wheel), so
  `autohotkey/modules/MotionWM.ahk` sends those as commands.
- `stop-desktop.ps1` replaced `stop-glazewm.ps1`. The game scripts, `autostart.ahk` and
  `deploy.sh` were changed to match. The old AutoHotkey files are in `glazewm/autohotkey/`.
- `motionwm/slide.patch`:
  - workspaces slide the whole height of the screen, behind the bar, as in niri;
  - no black flash when a slide starts right after another (see-through windows were
    stacked twice);
  - the focused window has a smooth, round 2 px ring;
  - slides follow Windows' shadow setting.
- Window shadows are off in all of Windows (`windows/tweaks.ps1`): they caused the flashes
  on empty workspaces and when the focus moved left or right.

## 3. Zebar to the island (caelestia-win)

It started as the stock sidebar, with corners matched to the windows, and became a pill
after pocket-dots, lumen and Apple's Dynamic Island. All of it is in
`caelestia-win/island.patch`; its `README.md` says where each part is.

- **Pill:** solid black, no border, 40 high, Inter Semibold for the numerals (Unbounded at first), corners like
  Apple's continuous ones. It shows the day and time, or the track while something plays,
  and is then only as wide as the title or artist needs (up to 430).
- **Hover:** opens at once into the time or the player, with the weather and rings for
  processor, memory and disk. A click opens the dashboard. It closes when the pointer
  leaves. Real springs drive it, with a little bounce on opening only.
- **Copying:** the pill shows what was just copied for about 2 s: text, links, files,
  images. Things marked as private aren't read. `copy_preview` turns it off.
- **Left:** one dot per workspace in use, which unfold into app icons under the pointer.
- **Right:** an arrow for the background apps, network (hidden while a cable works),
  volume, and a Control Center.
- **Panels** open inside the window's border instead of on top of it.
- **Thumbnails** of what's playing are read again for about 4 s after a track change,
  since browsers send them late.

Tried and dropped: the sidebar and frame, a bordered pill, hand-drawn joined numerals, app
icons always showing on the left, the ethernet icon, a 160 ms wait before opening, and the
whole dashboard on hover.

## 4. Terminal (WezTerm)

- Windows' own blur was too strong and vanished in slides. Next came a blurred still of the
  wallpaper (`frame-rust/blur.py`). Now it's see-through, so the live wallpaper shows.
- `TINT` in `wezterm.lua` is how dark it is: 0.85 for bright wallpapers, 0.8 for dark ones.

## 5. Game mode, launchers and startup

- Game mode also closes the browser, Claude, launchers the game doesn't need and other
  background apps (`autohotkey/game-apps.ps1`), and opens them again afterwards. OBS,
  Discord, Twinkle Tray, WezTerm and WSL stay.
- Steam, Battle.net and other launchers are tiled at full width instead of floating
  (`width` in MotionWM's rules, new in `slide.patch`).
- Window borders take their colours from the wallpaper (`autohotkey/wallpaper-colors.txt`).
- The bar's dots and icons sit 10 px further in from the screen's edges.
- Startup: removed a Voicemeeter entry whose program is gone, and leftover on/off records of
  GlazeWM and others. Backup: `Documents\startup-backup-2026-12-28`.

## Not checked yet

- A real game: the desktop should quit for it and come back afterwards.
- On screen: the pill's fitted width with a short title, the player in the hover view,
  and previews of copied text, links and files (these were only seen as test pictures).
- Clicking the weather or the rings, the buttons in the Control Center, the thumbnail fix
  with a real video, and the network icon when the connection drops.
- Ctrl+Alt+O (solid terminal), and the see-through terminal during workspace slides.

## Loose ends

- `render.py` now renders in 4K and a new Reliquary loop is rendered, but it's neither
  checked nor installed. The one in use is still 1080p, 30 fps.
- The wallpaper videos stay out of git (`.gitignore`): 400 MB of other people's work. Their
  only copies are here and in `Pictures\Wallpapers`.
- A 4K wallpaper keeps the graphics card's video decoder busy: 61–82% was measured, perhaps
  with other video playing. The 1080p copies were much lighter files.
- An update of MotionWM or caelestia-win removes our patches: raise `COMMIT` in its
  `build.sh`, fix what no longer applies, and deploy.
- Some uncommitted changes are older than this day, such as `kbrgb/` (13 and 14 December),
  so a commit should separate them.

## Going back

`~/.local/share/dotwin-glazewm-backup/` has the old `autohotkey/`, `deploy.sh`,
`CLAUDE.md` and GlazeWM and Zebar settings, and `uncommitted.patch`. The original
programs are next to the patched ones as `*-stock.exe`.
