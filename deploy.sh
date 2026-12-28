#!/usr/bin/env bash
set -euo pipefail

if [[ ! -d /mnt/c/Users ]]; then
    echo "Error: Windows filesystem not mounted at /mnt/c — run this from WSL." >&2
    exit 1
fi

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WIN_USER="/mnt/c/Users/Ritvik"
WIN_ROAMING="$WIN_USER/AppData/Roaming"
WIN_LOCAL="$WIN_USER/AppData/Local"
SIOYEK_DIR="$WIN_LOCAL/Programs/sioyek"
MPV_DIR="/mnt/c/Program Files (x86)/mpv/portable_config"
RAWACCEL_DIR="/mnt/c/Program Files/RawAccel"
KOVAAKS_DIR="/mnt/c/Program Files (x86)/Steam/steamapps/common/FPSAimTrainer/FPSAimTrainer"
KOVAAKS_CONFIG_DIR="$WIN_LOCAL/FPSAimTrainer/Saved/Config/WindowsNoEditor"
KBRGB_DIR="$WIN_LOCAL/Programs/kbrgb"

# Copy contents of src/ into dest/ (creating dest if needed).
# Additional args are names to remove from dest after copying.
copy_dir() {
    local src="$1" dest="$2"; shift 2
    mkdir -p "$dest"
    cp -r "$src/." "$dest/"
    local name
    for name in "$@"; do
        rm -rf "${dest:?}/$name"
    done
}

# Copy a file, or the contents of a directory, that an app also writes to. A file
# on Windows that differs and is newer than the repo's holds changes made there
# (scores, window positions, settings), so it's kept: `sync` brings it here.
copy_app_files() {
    local src="$1" dest="$2" file to
    while IFS= read -r -d '' file; do
        to="$dest"
        [[ -d "$src" ]] && to="$dest/${file#"$src"/}"
        cmp -s "$file" "$to" && continue
        if [[ "$to" -nt "$file" ]]; then
            echo "    KEPT $(basename "$to") — newer on Windows; run ./deploy.sh sync to bring it here"
            continue
        fi
        mkdir -p "$(dirname "$to")"
        cp "$file" "$to"
    done < <(find "$src" -type f -print0)
}

# Copy the wallpapers that changed. The one frame-rust is showing is left alone
# while it runs, since it's reading from it.
deploy_wallpapers() {
    local running="$1" dest="$WIN_USER/Pictures/Wallpapers" file name
    mkdir -p "$dest"
    for file in "$REPO_DIR"/frame-rust/*.mp4 "$REPO_DIR/frame-rust/sunset-cat.png"; do
        [[ -e "$file" ]] || continue   # most aren't in git (.gitignore)
        name="$(basename "$file")"
        cmp -s "$file" "$dest/$name" && continue
        if (( running )) && grep '"wallpaper_path"' "$WIN_ROAMING/frame-rust/settings.json" 2>/dev/null | grep -qF "$name"; then
            echo "    SKIPPED $name — it's on screen; quit frame-rust from the tray and deploy again"
            continue
        fi
        cp "$file" "$dest/$name"
    done
}

# Delete files under dest matching the given find predicates.
clean_after_copy() {
    local dest="$1"; shift
    find "$dest" \( "$@" \) -delete 2>/dev/null || true
}

# Attempt a directory copy into a path requiring elevation.
# Prints manual instructions on failure instead of aborting.
try_privileged_copy() {
    local src="$1" dest="$2" label="$3"
    echo "  $label (requires admin)..."
    if cp -r "$src/." "$dest/" 2>/dev/null; then
        echo "    OK"
    else
        echo "    SKIPPED — no write access. Run from an elevated shell:"
        printf '    cp -r "%s/." "%s/"\n' "$src" "$dest"
    fi
}

# Install each .ttf in src/ as a per-user font (no admin needed): copy it to
# %LOCALAPPDATA%\Microsoft\Windows\Fonts and register it under HKCU. A font in
# use is locked, so unchanged files aren't copied again. Apps see a new font
# once they restart.
install_user_fonts() {
    local src="$1" dest="$WIN_LOCAL/Microsoft/Windows/Fonts" font name
    mkdir -p "$dest"
    for font in "$src"/*.ttf; do
        [[ -e "$font" ]] || continue
        name="$(basename "$font")"
        if ! cmp -s "$font" "$dest/$name"; then
            cp "$font" "$dest/$name" || { echo "    $name is in use; close the apps using it and deploy again"; continue; }
        fi
        reg.exe add 'HKCU\Software\Microsoft\Windows NT\CurrentVersion\Fonts' \
            /v "${name%.ttf} (TrueType)" /t REG_SZ /d "$(wslpath -w "$dest/$name")" /f >/dev/null \
            || echo "    couldn't register $name"
    done
}

# Build kbrgb (Rust, cross-compiled for Windows) and install it. A running copy
# holds its exe open, so it's stopped first and started again afterwards
# (CapsEscSwap.ahk starts it at logon and after games).
deploy_kbrgb() {
    local src="$REPO_DIR/kbrgb" cargo="${CARGO:-$HOME/.cargo/bin/cargo}"
    local exe="$src/target/x86_64-pc-windows-gnu/release/kbrgb.exe" dest="$KBRGB_DIR/kbrgb.exe"
    if [[ ! -x "$cargo" ]]; then
        echo "    SKIPPED — cargo not found (rustup with the x86_64-pc-windows-gnu target)"
        return 0
    fi
    if ! (cd "$src" && "$cargo" build --quiet --release --target x86_64-pc-windows-gnu); then
        echo "    SKIPPED — build failed"
        return 0
    fi
    cmp -s "$exe" "$dest" && return 0
    mkdir -p "$KBRGB_DIR"
    local running=0 i
    if tasklist.exe /FI "IMAGENAME eq kbrgb.exe" 2>/dev/null | grep -qi '^kbrgb'; then
        running=1
        "$exe" quit
        for i in {1..30}; do
            tasklist.exe /FI "IMAGENAME eq kbrgb.exe" 2>/dev/null | grep -qi '^kbrgb' || break
            sleep 0.1
        done
    fi
    cp "$exe" "$dest" || { echo "    couldn't replace $dest (still running?)"; return 0; }
    # Through PowerShell, so it isn't a child of this WSL session.
    if (( running )); then
        powershell.exe -NoProfile -Command "Start-Process '$(wslpath -w "$dest")'" >/dev/null
    fi
}

# Build MotionWM with our patch and install it over the released engine.
# Copies MotionWM's config but leaves the destination's border colours: on Windows
# they follow the wallpaper (autohotkey/modules/Borders.ahk).
copy_motionwm_config() {
    local src="$1" dest="$2" key old args=(-e "")
    for key in focused_border_hex unfocused_border_hex; do
        old="$(grep -m1 "^$key = " "$dest" 2>/dev/null | tr -d '\r')" || true
        [[ -n "$old" ]] && args+=(-e "s/^$key = .*/$old/")
    done
    sed "${args[@]}" "$src" > "$dest.new"
    mv "$dest.new" "$dest"
}

is_running() {
    tasklist.exe /FI "IMAGENAME eq $1" 2>/dev/null | grep -i "^$1" >/dev/null
}

# Copies the scripts, then restarts the running one if any of them changed. While
# a game runs it isn't running, and it's not started here then. A script that
# doesn't parse isn't started either: the old one keeps running.
deploy_autohotkey() {
    local dest="$WIN_USER/Documents/AutoHotkey" script='C:\Users\Ritvik\Documents\AutoHotkey\CapsEscSwap.ahk'
    diff -rq -x '*.log' "$REPO_DIR/autohotkey" "$dest" >/dev/null 2>&1 && return 0
    rm -rf "$dest/modules"   # so deleted modules don't linger
    copy_dir "$REPO_DIR/autohotkey" "$dest"
    if ! (cd "$dest" && "/mnt/c/Program Files/AutoHotkey/v2/AutoHotkey64.exe" /ErrorStdOut=UTF-8 /validate "$script"); then
        echo "    the new script has an error, so the old one was left running"
        return 0
    fi
    # Through PowerShell, so it isn't a child of this WSL session.
    (cd "$dest" && powershell.exe -NoProfile -Command "
        if (Get-CimInstance Win32_Process -Filter \"Name='AutoHotkey64.exe'\" | ? CommandLine -match 'CapsEscSwap\.ahk') {
            Start-Process '$script'; '    script restarted' }" </dev/null)
}

deploy_motionwm() {
    local exe
    if ! exe="$("$REPO_DIR/motionwm/build.sh")"; then
        echo "    SKIPPED — build failed; the installed MotionWM is unchanged"
        return 0
    fi
    cmp -s "$exe" "$WIN_LOCAL/Programs/MotionWM/motionwm.exe" &&
        cmp -s "$(dirname "$exe")/MotionWMSettings.exe" "$WIN_LOCAL/Programs/MotionWM/MotionWMSettings.exe" && return 0
    powershell.exe -NoProfile -ExecutionPolicy Bypass \
        -File "$(wslpath -w "$REPO_DIR/motionwm/install.ps1")" "$(wslpath -w "$exe")" </dev/null
}

# Build the bar with our island patch and install it (caelestia-win/README.md).
deploy_caelestia() {
    local exe dest="$WIN_LOCAL/Programs/caelestia-win/caelestia-shell.exe"
    if ! exe="$("$REPO_DIR/caelestia-win/build.sh")"; then
        echo "    SKIPPED — build failed; the installed bar is unchanged"
        return 0
    fi
    cmp -s "$exe" "$dest" && return 0
    mkdir -p "$(dirname "$dest")"
    powershell.exe -NoProfile -ExecutionPolicy Bypass \
        -File "$(wslpath -w "$REPO_DIR/caelestia-win/install.ps1")" "$(wslpath -w "$exe")" </dev/null
}

deploy() {
    echo "=== Deploying configs to Windows ==="

    echo "  autohotkey"
    deploy_autohotkey

    # glazewm/ and zebar/ are retired (kept to go back to), so they aren't deployed.
    echo "  motionwm"
    mkdir -p "$WIN_ROAMING/MotionWM"
    local motion_before motion_exe="$WIN_LOCAL/Programs/MotionWM/motionwm.exe"
    motion_before="$(cat "$WIN_ROAMING/MotionWM/config.toml" 2>/dev/null)" || true
    copy_motionwm_config "$REPO_DIR/motionwm/config.toml" "$WIN_ROAMING/MotionWM/config.toml"
    deploy_motionwm
    if [[ "$motion_before" != "$(cat "$WIN_ROAMING/MotionWM/config.toml")" ]] && is_running motionwm.exe; then
        "$motion_exe" reload >/dev/null 2>&1 && echo "    reloaded" || echo "    couldn't reload; press Alt+Shift+C"
    fi

    echo "  caelestia-win"
    mkdir -p "$WIN_ROAMING/caelestia-win"
    cp "$REPO_DIR/caelestia-win/config.toml" "$WIN_ROAMING/caelestia-win/config.toml"
    deploy_caelestia

    echo "  wezterm"
    mkdir -p "$WIN_USER/Pictures/Wallpapers"
    if [[ -e "$REPO_DIR/frame-rust/terminal-blur.png" ]]; then
        cp "$REPO_DIR/frame-rust/terminal-blur.png" "$WIN_USER/Pictures/Wallpapers/"
    fi
    cp "$REPO_DIR/wezterm.lua" "$WIN_USER/.wezterm.lua"

    echo "  wslconfig"
    cp "$REPO_DIR/.wslconfig" "$WIN_USER/.wslconfig"

    echo "  flowlauncher"
    copy_app_files "$REPO_DIR/flowlauncher/settings.json" "$WIN_ROAMING/FlowLauncher/Settings/Settings.json"
    # Reliquary theme, and the blackletter font it names in settings.json
    copy_dir "$REPO_DIR/flowlauncher/themes" "$WIN_ROAMING/FlowLauncher/Themes"
    install_user_fonts "$REPO_DIR/flowlauncher/fonts"

    echo "  powertoys"
    copy_app_files "$REPO_DIR/powertoys/settings.json" "$WIN_LOCAL/Microsoft/PowerToys/settings.json"
    copy_app_files "$REPO_DIR/powertoys/keyboard-manager/default.json" \
                   "$WIN_LOCAL/Microsoft/PowerToys/Keyboard Manager/default.json"
    copy_app_files "$REPO_DIR/powertoys/fancyzones-settings.json" "$WIN_LOCAL/Microsoft/PowerToys/FancyZones/settings.json"

    echo "  obs-studio"
    copy_app_files "$REPO_DIR/obs-studio" "$WIN_ROAMING/obs-studio"

    echo "  sioyek"
    copy_dir "$REPO_DIR/sioyek" "$SIOYEK_DIR"

    echo "  kbrgb"
    deploy_kbrgb

    # It rewrites its settings while it runs, so they're only copied when it's closed.
    echo "  frame-rust"
    local frame_running=0
    if tasklist.exe 2>/dev/null | grep -i '^frame-rust' >/dev/null; then
        frame_running=1
        echo "    settings SKIPPED — frame-rust is running; quit it from the tray and deploy again"
    else
        copy_app_files "$REPO_DIR/frame-rust/settings.json" "$WIN_ROAMING/frame-rust/settings.json"
    fi
    deploy_wallpapers "$frame_running"

    try_privileged_copy "$REPO_DIR/mpv" "$MPV_DIR" "mpv"

    # The driver only holds settings until shutdown, so write them to it now too
    # (autostart.ahk does it at logon).
    echo "  rawaccel"
    if [[ ! -d "$RAWACCEL_DIR" ]]; then
        echo "    SKIPPED — Raw Accel isn't in Program Files"
    elif ! cp "$REPO_DIR/rawaccel/settings.json" "$RAWACCEL_DIR/settings.json" 2>/dev/null; then
        echo "    SKIPPED — no write access to $RAWACCEL_DIR"
    elif ! (cd "$RAWACCEL_DIR" && ./writer.exe settings.json >/dev/null 2>&1); then
        echo "    copied, but writer.exe failed (is the driver installed?)"
    fi

    # KovaaK's rewrites its settings when it exits, so a deploy while it runs
    # would be lost. Stats are history: they only come back with sync.
    echo "  kovaaks"
    if [[ ! -d "$KOVAAKS_DIR" ]]; then
        echo "    SKIPPED — KovaaK's isn't installed"
    elif tasklist.exe 2>/dev/null | grep -qi '^FPSAimTrainer'; then
        echo "    SKIPPED — KovaaK's is running; close it and deploy again"
    else
        copy_app_files "$REPO_DIR/kovaaks/config"    "$KOVAAKS_CONFIG_DIR"
        copy_app_files "$REPO_DIR/kovaaks/savegames" "$KOVAAKS_DIR/Saved/SaveGames"
    fi

    echo "=== Done ==="
}

sync() {
    echo "=== Syncing configs from Windows into repo ==="

    echo "  autohotkey"
    copy_dir "$WIN_USER/Documents/AutoHotkey" "$REPO_DIR/autohotkey"

    echo "  motionwm"
    copy_motionwm_config "$WIN_ROAMING/MotionWM/config.toml" "$REPO_DIR/motionwm/config.toml"

    echo "  caelestia-win"
    cp "$WIN_ROAMING/caelestia-win/config.toml" "$REPO_DIR/caelestia-win/config.toml"

    echo "  wezterm"
    cp "$WIN_USER/.wezterm.lua" "$REPO_DIR/wezterm.lua"

    echo "  wslconfig"
    cp "$WIN_USER/.wslconfig" "$REPO_DIR/.wslconfig"

    echo "  flowlauncher"
    cp "$WIN_ROAMING/FlowLauncher/Settings/Settings.json" "$REPO_DIR/flowlauncher/settings.json"
    cp "$WIN_ROAMING/FlowLauncher/Themes/Reliquary.xaml" "$REPO_DIR/flowlauncher/themes/" 2>/dev/null || true

    echo "  powertoys"
    cp "$WIN_LOCAL/Microsoft/PowerToys/settings.json" \
                                                       "$REPO_DIR/powertoys/settings.json"
    cp "$WIN_LOCAL/Microsoft/PowerToys/Keyboard Manager/default.json" \
                                                       "$REPO_DIR/powertoys/keyboard-manager/default.json"
    cp "$WIN_LOCAL/Microsoft/PowerToys/FancyZones/settings.json" \
                                                       "$REPO_DIR/powertoys/fancyzones-settings.json"

    echo "  obs-studio"
    cp "$WIN_ROAMING/obs-studio/global.ini" "$REPO_DIR/obs-studio/global.ini"
    cp "$WIN_ROAMING/obs-studio/user.ini"   "$REPO_DIR/obs-studio/user.ini"
    copy_dir "$WIN_ROAMING/obs-studio/basic/scenes"   "$REPO_DIR/obs-studio/basic/scenes"
    copy_dir "$WIN_ROAMING/obs-studio/basic/profiles" "$REPO_DIR/obs-studio/basic/profiles"
    clean_after_copy "$REPO_DIR/obs-studio" -name "*.bak" -o -name "*.log"

    echo "  sioyek"
    # Only the settings: the folder also holds the program (100+ MB).
    cp "$SIOYEK_DIR/"*.config "$REPO_DIR/sioyek/"

    echo "  frame-rust"
    cp "$WIN_ROAMING/frame-rust/settings.json" "$REPO_DIR/frame-rust/settings.json" 2>/dev/null || true

    echo "  mpv"
    copy_dir "$MPV_DIR" "$REPO_DIR/mpv" "cache"
    clean_after_copy "$REPO_DIR/mpv" -name "*.log"

    echo "  rawaccel"
    cp "$RAWACCEL_DIR/settings.json" "$REPO_DIR/rawaccel/settings.json"

    echo "  kovaaks"
    copy_dir "$KOVAAKS_CONFIG_DIR"            "$REPO_DIR/kovaaks/config"
    copy_dir "$KOVAAKS_DIR/Saved/SaveGames"   "$REPO_DIR/kovaaks/savegames"
    copy_dir "$KOVAAKS_DIR/stats"             "$REPO_DIR/kovaaks/stats"

    echo "=== Done ==="
}

case "${1:-}" in
    deploy) deploy ;;
    sync)   sync ;;
    *) printf 'Usage: %s {deploy|sync}\n' "$0" >&2; exit 1 ;;
esac
