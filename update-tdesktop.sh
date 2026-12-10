#!/bin/sh
# Moves Tilegram to another Telegram Desktop tag: ./update-tdesktop.sh v7.5.2
# See docs/updating.md for when to update and what to check afterwards.
#
# 1. Checks that patches/ match tdesktop/void-build.
# 2. Tags the current state as tilegram-before-<tag>, to come back to.
# 3. Puts the tilegram-void branch on the new tag, updates submodules.
# 4. Applies patches/ with a 3-way merge: the whole Tilegram change at once,
#    so each conflict shows up once, not once per commit.
# 5. Writes the tag to TDESKTOP_VERSION.
#
# Conflicts stay in the files as <<<<<<< markers. Resolve them, build, test,
# commit in tdesktop/void-build, then ./export-patches.sh.
set -eu
root=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
build="$root/tdesktop/void-build"
old=$(cat "$root/TDESKTOP_VERSION")
new=${1:-}
if [ -z "$new" ] || [ "$new" = "$old" ]; then
    echo "Usage: $0 <tag>, other than the current $old" >&2
    exit 1
fi
if [ -n "$(git -C "$build" status --porcelain --ignore-submodules=all)" ]; then
    echo 'Commit the changes in tdesktop/void-build first.' >&2
    exit 1
fi
current=$(mktemp)
trap 'rm -f -- "$current"' EXIT
git -C "$build" diff --binary --ignore-submodules=all "$old" HEAD > "$current"
if ! cmp -s "$current" "$root/patches/tdesktop.patch" \
    || [ -n "$(git -C "$root" status --porcelain -- patches)" ]; then
    echo 'patches/ are behind tdesktop/void-build: run ./export-patches.sh and commit.' >&2
    exit 1
fi

echo "Fetching $new"
git -C "$build" fetch --no-tags origin tag "$new"
backup="tilegram-before-$new"
git -C "$build" tag -f "$backup" HEAD >/dev/null
# lib_ui's change is saved in patches/lib_ui.patch; the new revision gets it
# again below.
git -C "$build/Telegram/lib_ui" checkout -q -- .
git -C "$build" switch -q -C tilegram-void "$new"
echo 'Updating submodules'
git -C "$build" submodule update --init --recursive
printf '%s\n' "$new" > "$root/TDESKTOP_VERSION"

conflicts=0
git -C "$build/Telegram/lib_ui" apply --3way "$root/patches/lib_ui.patch" \
    || conflicts=1
git -C "$build" apply --3way "$root/patches/tdesktop.patch" || conflicts=1
if [ "$conflicts" = 0 ]; then
    echo "Applied cleanly on $new. Build, test, then commit in tdesktop/void-build."
else
    echo "Applied on $new with conflicts in:"
    git -C "$build" diff --name-only --diff-filter=U
    git -C "$build/Telegram/lib_ui" diff --name-only --diff-filter=U \
        | sed 's|^|Telegram/lib_ui/|'
    echo 'Resolve the <<<<<<< markers, build, test, then commit.'
fi
echo "To go back to $old: docs/updating.md, section Going back."
