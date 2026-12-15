#!/usr/bin/env bash
# Builds tg_owt, Telegram's WebRTC for calls, at the revision Telegram's
# Linux Docker image uses (taken from Telegram/build/docker/centos_env/
# Dockerfile, so it follows the tdesktop version), against Tilegram's own
# FFmpeg from build-ffmpeg.sh. Void's tg_owt package lags behind and newer
# tgcalls doesn't compile with it. Result: tdesktop/out/tg_owt; ./build.sh
# runs this when needed. patches/tg_owt.patch is applied on top.
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")" && pwd)
source="$root/tdesktop/void-build"
out="$root/tdesktop/out/tg_owt"
work="$root/tdesktop/out/tg_owt-src"
dockerfile="$source/Telegram/build/docker/centos_env/Dockerfile"
ffmpeg="$root/tdesktop/out/ffmpeg"
patch="$root/patches/tg_owt.patch"

revision=$(awk '/tg_owt\.git/ { found = 1; next } found && /git fetch/ { print $NF; exit }' "$dockerfile")
if [[ ! $revision =~ ^[0-9a-f]{40}$ ]]; then
    echo "No tg_owt revision in $dockerfile" >&2
    exit 1
fi
stamp="$revision $(cat "$ffmpeg/stamp" 2>/dev/null) $(sha256sum "$patch" | cut -c1-16)"
if [[ -f $out/stamp && $(cat "$out/stamp") == "$stamp" ]]; then
    echo "tg_owt is up to date: $out"
    exit 0
fi

rm -rf "$work"
git init -q "$work"
cd "$work"
git remote add origin https://github.com/desktop-app/tg_owt.git
git fetch -q --depth=1 origin "$revision"
git -c advice.detachedHead=false checkout -q FETCH_HEAD
git submodule -q update --init --recursive --depth=1
git apply "$patch"
rm -rf "$out"
export PKG_CONFIG_PATH="$ffmpeg/lib/pkgconfig${PKG_CONFIG_PATH:+:$PKG_CONFIG_PATH}"
cmake -B build -G Ninja . -D CMAKE_BUILD_TYPE=Release \
    -D CMAKE_INSTALL_PREFIX="$out" -D TG_OWT_DLOPEN_PIPEWIRE=ON
nice -n 19 cmake --build build --parallel "${JOBS:-3}"
cmake --install build
printf '%s\n' "$stamp" > "$out/stamp"
rm -rf "$work"
echo "Done: $out"
