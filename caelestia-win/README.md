# The island

The bar is [caelestia-win](https://github.com/braces157/caelestia-win) (MIT) with
`island.patch`: a black pill at the top centre that the dashboard grows out of,
with the workspaces left and the tray and status icons right (their panels open
below them), after [pocket-dots](https://github.com/diegoMalagrida/pocket-dots)' notch and our
own lumen island. The dashboard is redrawn to match; the services and settings are upstream's.

- `config.toml`: the look and behaviour. `style`, `island_height_dp` and
  `theme = "black"` come from the patch.
- `build.sh`: fetches the pinned commit into `~/.cache/caelestia-win-island`,
  patches it and cross-compiles it. `deploy.sh` runs it, then `install.ps1`.
- To change the code: edit it in that cache folder, run `./deploy.sh deploy`,
  then `caelestia-win/build.sh --save` to write it back to `island.patch`.
- To update upstream: change `COMMIT` in `build.sh` and fix what no longer applies.

Where things are in the source:

| What | Where |
|---|---|
| The pill's face, the workspaces (dots that unfold into app icons under the pointer) and icons beside it, the volume pill and sizes | `render/draw/island.rs` |
| What the pill opens into under the pointer: the player or the time, with the weather and performance (a click opens the dashboard, on their page for those two) | `island.rs`: `draw_glance`, `glance_size`; `main.rs`: `RightPanelMode::Glance` |
| The preview of what was just copied (`copy_preview` in `config.toml`) | `services/clipboard.rs`; `island.rs`: `draw_copied` |
| The springs (duration and bounce, as in SwiftUI) and the swell under the pointer | `island.rs`: `OPEN`, `CLOSE`, `TOUCH`, `SWELL`; `caelestia-core/src/anim.rs`: `SpringAnim` |
| The status icons, drawn as lines of one weight | `render/draw/glyphs.rs` |
| The Control Center (no brightness: that's Twinkle Tray's) | `render/draw/panels/control.rs` |
| What the panels on the right share: heading, round icons lit when on, capsule sliders, green switches, the settings row | `render/draw/panels.rs`: `Panel` |
| Wi-Fi and Bluetooth; notifications (no toggles there, the Control Center has them) | `panels/devices.rs`, `panels/notifications.rs` |
| A pressed slider keeps the pointer until it's let go | `main.rs`: `SliderGrab` |
| The background apps' panel | `render/draw/panels.rs`: `TRAY_*`, `PopoutKind::TrayOverflow` |
| The cover of what's playing, re-read after a track change since browsers send it late | `services/media.rs`: `Cover` |
| The typeface, Inter, the nearest to San Francisco: `InterText-*.ttf` for text, `Inter.ttf` ("Inter Display") for the clock and large numbers, `InterDigits.ttf` for numbers that count (digits of one width). The last two hold only the characters they need | `render/fonts.rs`, `render/draw/numerals.rs` |
| The waveform's colour, from the cover | `render/draw.rs`: `cover_accent` |
| The dashboard's first page: weather, time, calendar, rings, player | `render/draw.rs`: `draw_dashboard_panel` |
| Its header, and the capsule that slides behind the current tab | `panels.rs`: `dashboard_header`; `render/dashboard.rs`: `highlight` |
| The player there and the Media page: the cover (smaller while paused), track, volume and lyrics. The stock pixel-art scene and vinyl are gone | `render/draw/media_page.rs`, `playback.rs` |
| The Weather page; `heat` colours its bars by temperature | `render/draw/panels/weather.rs` |
| The rings, orange from 90% | `render/draw.rs`: `draw_m3_segmented_arc`; `island.rs`: `NEARLY_FULL` |
| What opens grows from 92% to full size with the pill; the clock stays away until the pill is nearly closed | `render/compositor.rs`: `set_panel_bounds`; `main.rs`: `face_opacity` |
| Sizes per panel, hover and closing | `main.rs`: `island_target`, `drop_target`, `compute_island_spec`, `check_timers` |
| The outline, its hairline and the clips | `caelestia-core/src/geometry.rs`, `render/compositor.rs` |
| The black palette | `caelestia-core/src/color.rs`: `black()` |

The stock bar: `style = "frame"` and `theme = "caelestia"` in `config.toml`. The
original exe is next to the installed one as `caelestia-shell-stock.exe`.
