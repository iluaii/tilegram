#!/bin/sh
# Saves native changes from tdesktop/void-build into patches/.
set -eu
root=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
build="$root/tdesktop/void-build"
version=$(cat "$root/TDESKTOP_VERSION")
mkdir -p "$root/patches"
if [ -n "$(git -C "$build" status --porcelain --ignore-submodules=all)" ]; then
    echo 'Commit the changes in tdesktop/void-build first.' >&2
    exit 1
fi
git -C "$build" diff --binary --ignore-submodules=all "$version" HEAD > "$root/patches/tdesktop.patch"
git -C "$build/Telegram/lib_ui" diff --binary HEAD > "$root/patches/lib_ui.patch"
