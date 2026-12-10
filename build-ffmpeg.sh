#!/usr/bin/env bash
# Builds FFmpeg for Tilegram the way Telegram's Linux Docker image does: the
# same revision, Telegram's security patches and the same configure flags,
# all taken from Telegram/build/docker/centos_env/Dockerfile, so they follow
# the tdesktop version. Shared libraries go to tdesktop/out/ffmpeg; ./build.sh
# links Tilegram against them instead of the system FFmpeg, which on Void is
# older and lacks Telegram's fixes. ./build.sh runs this when needed.
# Void packages: libdav1d-devel openh264-devel opus-devel libvpx-devel
# libdrm-devel libva-devel libvdpau-devel libXext-devel libXv-devel nasm
# nv-codec-headers.
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")" && pwd)
source="$root/tdesktop/void-build"
out="$root/tdesktop/out/ffmpeg"
work="$root/tdesktop/out/ffmpeg-src"
dockerfile="$source/Telegram/build/docker/centos_env/Dockerfile"
patches="$source/Telegram/ThirdParty/patches/ffmpeg"

# The FFmpeg stage of the Dockerfile: revision and configure flags.
stage=$(awk '/^FROM .* AS ffmpeg$/ { on = 1 } on && /^EOF$/ { exit } on' "$dockerfile")
revision=$(awk '/FFmpeg\.git/ { found = 1; next } found && /git fetch/ { print $NF; exit }' <<< "$stage")
if [[ ! $revision =~ ^[0-9a-f]{40}$ ]]; then
    echo "No FFmpeg revision in $dockerfile" >&2
    exit 1
fi
flags=()
while IFS= read -r line; do
    line=${line#"${line%%[![:space:]]*}"}
    line=${line%\\}
    line=${line%"${line##*[![:space:]]}"}
    # Template conditions and the quotes around values.
    [[ -z $line || $line == "{%"* || $line == --enable-small ]] && continue
    flags+=("${line//\"/}")
done < <(awk '/^\.\/configure/ { on = 1; next } on && /^make/ { exit } on' <<< "$stage")
if (( ${#flags[@]} < 50 )); then
    echo "FFmpeg configure flags not found in $dockerfile" >&2
    exit 1
fi

stamp="$revision $(printf '%s\n' "${flags[@]}" | cat - "$patches"/*.patch | sha256sum | cut -c1-16)"
if [[ -f $out/stamp && $(cat "$out/stamp") == "$stamp" ]]; then
    echo "FFmpeg is up to date: $out"
    exit 0
fi
for tool in nasm pkg-config; do
    if ! command -v "$tool" >/dev/null; then
        echo "$tool is missing, see the package list at the top of $0" >&2
        exit 1
    fi
done

rm -rf "$work"
git init -q "$work"
cd "$work"
git remote add origin https://github.com/FFmpeg/FFmpeg.git
git fetch -q --depth=1 origin "$revision"
git -c advice.detachedHead=false checkout -q FETCH_HEAD
find "$patches" -type f -name '*.patch' -print0 | sort -z | xargs -r0 git apply
rm -rf "$out"
nice -n 19 ./configure --prefix="$out" --enable-shared --disable-static \
    --enable-pic "${flags[@]}"
nice -n 19 make -j"${JOBS:-3}"
make install
printf '%s\n' "$stamp" > "$out/stamp"
rm -rf "$work"
echo "Done: $out"
