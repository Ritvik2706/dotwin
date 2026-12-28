#!/usr/bin/env bash
# Builds MotionWM with slide.patch and prints the exe's path. MotionWMSettings.exe,
# which draws the thick border of the focused window, ends up beside it.
#   build.sh          build (fetches and patches the source the first time)
#   build.sh --save   write the source tree's changes back to slide.patch
set -euo pipefail

COMMIT=b73baeb98dea037045c232fe5ac58671c57dccdf   # v0.2.2
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC="${XDG_CACHE_HOME:-$HOME/.cache}/motionwm-patched"
PATCH="$HERE/slide.patch"
CARGO="${CARGO:-$HOME/.cargo/bin/cargo}"

if [[ "${1:-}" == --save ]]; then
    git -C "$SRC" add -AN
    git -C "$SRC" diff "$COMMIT" > "$PATCH"
    cp "$PATCH" "$SRC/.git/applied.patch"
    echo "saved $PATCH" >&2
    exit 0
fi

if [[ ! -d "$SRC/.git" ]]; then
    git clone --quiet https://github.com/braces157/MotionWM "$SRC" >&2
    git -C "$SRC" checkout --quiet --detach "$COMMIT"
fi

# Patch again only when the patch or the pinned commit changed, and never over
# edits that haven't been saved.
if [[ "$(git -C "$SRC" rev-parse HEAD)" != "$COMMIT" ]] || ! cmp -s "$PATCH" "$SRC/.git/applied.patch"; then
    git -C "$SRC" add -AN
    if [[ -n "$(git -C "$SRC" diff HEAD)" ]] && ! git -C "$SRC" diff HEAD | cmp -s - "$SRC/.git/applied.patch"; then
        echo "unsaved changes in $SRC: run build.sh --save, or discard them" >&2
        exit 1
    fi
    git -C "$SRC" cat-file -e "$COMMIT" 2>/dev/null || git -C "$SRC" fetch --quiet origin "$COMMIT"
    git -C "$SRC" reset --quiet --hard "$COMMIT"
    git -C "$SRC" clean -fdq
    git -C "$SRC" apply "$PATCH"
    git -C "$SRC" add -AN
    cp "$PATCH" "$SRC/.git/applied.patch"
fi

# The shaders need Windows' own compiler.
export MOTIONWM_SHADERS="$SRC/target/shaders"
if ! compgen -G "$MOTIONWM_SHADERS/*.cso" >/dev/null ||
    [[ -n "$(find "$SRC/src/render/compositor" -name '*.hlsl' -newer "$MOTIONWM_SHADERS")" ]]; then
    mkdir -p "$MOTIONWM_SHADERS"
    powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$(wslpath -w "$HERE/shaders.ps1")" \
        "$(wslpath -w "$SRC/src/render/compositor")" "$(wslpath -w "$MOTIONWM_SHADERS")" </dev/null >&2
    touch "$MOTIONWM_SHADERS"
fi

cd "$SRC"
"$CARGO" build --quiet --release --locked --target x86_64-pc-windows-gnu --bin motionwm >&2
OUT="$SRC/target/x86_64-pc-windows-gnu/release"
if [[ ! -f "$OUT/MotionWMSettings.exe" || -n "$(find desktop -type f -newer "$OUT/MotionWMSettings.exe")" ]]; then
    powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$(wslpath -w "$SRC/desktop/build-settings.ps1")" \
        "$(wslpath -w "$OUT")\\MotionWMSettings.exe" </dev/null >&2
fi
echo "$OUT/motionwm.exe"
