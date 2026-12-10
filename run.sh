#!/bin/sh
set -eu
root=$(CDPATH='' cd -- "$(dirname -- "$(readlink -f -- "$0")")" && pwd)
client="$root/tdesktop/out/tilegram-void/bin/Telegram"
if [ ! -x "$client" ]; then
    echo "Tilegram is not built yet: ./fetch-source.sh, then ./build.sh" >&2
    exit 1
fi
profile="${XDG_DATA_HOME:-$HOME/.local/share}/tilegram"
TILEGRAM_CUSTOMIZATION="$root/customization"
TILEGRAM_CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/tilegram"
export TILEGRAM_CUSTOMIZATION TILEGRAM_CONFIG_DIR
mkdir -p -- "$profile" "$TILEGRAM_CONFIG_DIR"

# A launcher and icons under Tilegram's own app id, so menus, taskbars and
# notifications show Tilegram rather than Telegram. TILEGRAM_NO_DESKTOP=1
# skips it.
if [ -z "${TILEGRAM_NO_DESKTOP:-}" ]; then
    data="${XDG_DATA_HOME:-$HOME/.local/share}"
    id=io.github.iluaii.tilegram
    mkdir -p -- "$data/applications" "$data/icons/hicolor/scalable/apps"
    cp -- "$root/assets/logo.svg" "$data/icons/hicolor/scalable/apps/$id.svg"
    for size in 128 512; do
        mkdir -p -- "$data/icons/hicolor/${size}x${size}/apps"
        cp -- "$root/assets/logo-$size.png" "$data/icons/hicolor/${size}x${size}/apps/$id.png"
    done
    desktop="$data/applications/$id.desktop"
    sed "s|@RUN@|$root/run.sh|" "$root/assets/$id.desktop" > "$desktop.tmp"
    mv -f -- "$desktop.tmp" "$desktop"
fi

exec "$client" -workdir "$profile" "$@"
