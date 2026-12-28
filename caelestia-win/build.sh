#!/usr/bin/env bash
# Builds caelestia-win with island.patch and prints the exe's path.
#   build.sh          build (fetches and patches the source the first time)
#   build.sh --save   write the source tree's changes back to island.patch
set -euo pipefail

COMMIT=71b7cc3081b4ac58ea42f0a92ff761dc2f834221   # v0.2.0
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC="${XDG_CACHE_HOME:-$HOME/.cache}/caelestia-win-island"
PATCH="$HERE/island.patch"
CARGO="${CARGO:-$HOME/.cargo/bin/cargo}"

if [[ "${1:-}" == --save ]]; then
    git -C "$SRC" add -AN
    git -C "$SRC" diff --binary "$COMMIT" > "$PATCH"
    cp "$PATCH" "$SRC/.git/applied.patch"
    echo "saved $PATCH" >&2
    exit 0
fi

if [[ ! -d "$SRC/.git" ]]; then
    git clone --quiet https://github.com/braces157/caelestia-win "$SRC" >&2
    git -C "$SRC" checkout --quiet --detach "$COMMIT"
fi

# Patch again only when the patch or the pinned commit changed, and never over
# edits that haven't been saved.
if [[ "$(git -C "$SRC" rev-parse HEAD)" != "$COMMIT" ]] || ! cmp -s "$PATCH" "$SRC/.git/applied.patch"; then
    git -C "$SRC" add -AN
    if [[ -n "$(git -C "$SRC" diff HEAD)" ]] && ! git -C "$SRC" diff --binary HEAD | cmp -s - "$SRC/.git/applied.patch"; then
        echo "unsaved changes in $SRC: run build.sh --save, or discard them" >&2
        exit 1
    fi
    git -C "$SRC" cat-file -e "$COMMIT" 2>/dev/null || git -C "$SRC" fetch --quiet origin "$COMMIT"
    git -C "$SRC" reset --quiet --hard "$COMMIT"
    git -C "$SRC" clean -fdq
    git -C "$SRC" apply "$PATCH"
    git -C "$SRC" add -AN
    git -C "$SRC" diff --binary HEAD > "$SRC/.git/applied.patch"
    # The same bytes, so the comparison above holds next time.
    cp "$PATCH" "$SRC/.git/applied.patch"
fi

cd "$SRC"
"$CARGO" build --quiet --release --locked --target x86_64-pc-windows-gnu -p caelestia-shell >&2
echo "$SRC/target/x86_64-pc-windows-gnu/release/caelestia-shell.exe"
