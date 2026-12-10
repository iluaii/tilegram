#!/bin/sh
# Shell preview with demo chats.
# The argument is a folder with config.toml and shell.qml, ~/.config/tilegram by default.
set -eu
root=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
build="${XDG_CACHE_HOME:-$HOME/.cache}/tilegram-preview"
cmake -S "$root" -B "$build" -G Ninja -D CMAKE_BUILD_TYPE=RelWithDebInfo ${TOMLPP:+-D TILEGRAM_TOMLPLUSPLUS_INCLUDE_DIR="$TOMLPP"} >/dev/null
cmake --build "$build" --target tilegram-preview >/dev/null
TILEGRAM_CUSTOMIZATION="$root" exec "$build/tilegram-preview" "$@"
