#!/bin/sh
# Downloads Telegram Desktop (the tag in TDESKTOP_VERSION) with submodules
# into tdesktop/void-build and applies Tilegram's patches from patches/.
# Then run ./build.sh.
set -eu
root=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
version=$(cat "$root/TDESKTOP_VERSION")
source="$root/tdesktop/void-build"
if [ -e "$source" ]; then
    echo "Sources already exist: $source" >&2
    exit 1
fi
mkdir -p "$root/tdesktop"
git clone --branch "$version" --depth 1 \
    --recurse-submodules --shallow-submodules \
    https://github.com/telegramdesktop/tdesktop.git "$source"
git -C "$source" apply "$root/patches/tdesktop.patch"
git -C "$source/Telegram/lib_ui" apply "$root/patches/lib_ui.patch"
# tdesktop changes become one commit on top of the tag, as export-patches.sh
# expects; the lib_ui change stays in the working copy.
git -C "$source" rev-parse -q --verify "$version" >/dev/null \
    || git -C "$source" tag "$version"
git -C "$source" switch -q -c tilegram-void
git -C "$source" add -A
git -C "$source" -c user.name=Tilegram -c user.email=tilegram@localhost \
    commit -qm "Tilegram" --no-verify
echo "Done: $source. Now run ./build.sh"
