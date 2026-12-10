#!/usr/bin/env bash
# Builds Tilegram on Void Linux from tdesktop/void-build (see fetch-source.sh)
# with system libraries. API keys from my.telegram.org: the variables
# TELEGRAM_API_ID and TELEGRAM_API_HASH, otherwise asked on the first build and
# kept in the CMake cache. ./build.sh --api asks for the keys again.
# Runs at low priority with 3 jobs so the desktop stays responsive (JOBS=n).
set -eu
umask 077
root=$(cd -- "$(dirname -- "$0")" && pwd)
source="$root/tdesktop/void-build"
build="$root/tdesktop/out/tilegram-void"
if [[ ! -d $source ]]; then
    echo 'No sources: run ./fetch-source.sh first' >&2
    exit 1
fi

cached_id=$(grep -s '^TDESKTOP_API_ID:' "$build/CMakeCache.txt" | cut -d= -f2 || true)
api=()
if [[ ${1:-} == --api || ( -z ${TELEGRAM_API_ID:-} && -z $cached_id ) ]]; then
    read -r -p 'api_id: ' TELEGRAM_API_ID
    read -r -s -p 'api_hash (hidden): ' TELEGRAM_API_HASH
    printf '\n'
fi
if [[ -n ${TELEGRAM_API_ID:-} ]]; then
    if [[ ! $TELEGRAM_API_ID =~ ^[1-9][0-9]*$ || ! ${TELEGRAM_API_HASH:-} =~ ^[[:xdigit:]]{32}$ ]]; then
        echo 'Check the keys: api_id is a number, api_hash is 32 hex characters.' >&2
        exit 1
    fi
    # Through a file, so the keys don't show up in the process list.
    settings=$(mktemp)
    trap 'rm -f -- "$settings"' EXIT
    export TELEGRAM_API_ID TELEGRAM_API_HASH
    cat > "$settings" <<'CMAKE'
set(TDESKTOP_API_TEST OFF CACHE BOOL "" FORCE)
set(TDESKTOP_API_ID "$ENV{TELEGRAM_API_ID}" CACHE STRING "" FORCE)
set(TDESKTOP_API_HASH "$ENV{TELEGRAM_API_HASH}" CACHE STRING "" FORCE)
CMAKE
    api=(-C "$settings")
fi

# Telegram's Rust libraries (7.5+), FFmpeg with Telegram's security patches
# and WebRTC (tg_owt) instead of the system ones: each is rebuilt only when
# its revision in Telegram's sources changes.
"$root/build-rust-deps.sh"
"$root/build-ffmpeg.sh"
"$root/build-webrtc.sh"
rust="$root/tdesktop/out/tdesktop_rust"
ffmpeg="$root/tdesktop/out/ffmpeg"
export PKG_CONFIG_PATH="$ffmpeg/lib/pkgconfig${PKG_CONFIG_PATH:+:$PKG_CONFIG_PATH}"
# Faster rebuilds when available: ccache keeps compiled files between
# builds, mold links the 400+ MB binary in seconds.
speed=()
if command -v ccache > /dev/null; then
    export CCACHE_MAXSIZE="${CCACHE_MAXSIZE:-15G}"
    speed+=(-D CMAKE_C_COMPILER_LAUNCHER=ccache -D CMAKE_CXX_COMPILER_LAUNCHER=ccache)
fi
if command -v mold > /dev/null; then
    speed+=(-D CMAKE_LINKER_TYPE=MOLD)
fi
# -U: forget an FFmpeg found earlier, pkg-config looks again.
cmake "${api[@]}" "${speed[@]}" -S "$source" -B "$build" -G Ninja \
    -U '*DESKTOP_APP_FFMPEG*' \
    -D CMAKE_BUILD_TYPE=Release \
    -D CMAKE_LIBRARY_PATH="$rust/lib" -D CMAKE_INCLUDE_PATH="$rust/include" \
    -D CMAKE_BUILD_RPATH="$ffmpeg/lib" -D CMAKE_INSTALL_RPATH="$ffmpeg/lib" \
    -D DESKTOP_APP_USE_PACKAGED=ON -D DESKTOP_APP_DISABLE_CRASH_REPORTS=ON \
    -D tde2e_DIR=/usr/lib/cmake/Td \
    -D tg_owt_DIR="$(dirname "$(find "$root/tdesktop/out/tg_owt" -name tg_owtConfig.cmake | head -1)")" \
    -D WaylandScanner_EXECUTABLE=/usr/bin/wayland-scanner \
    -D QT_HOST_PATH=/usr -D QSB_EXECUTABLE=/usr/lib/qt6/bin/qsb
unset TELEGRAM_API_ID TELEGRAM_API_HASH
nice -n 19 cmake --build "$build" --target Telegram --parallel "${JOBS:-3}"
echo 'Done. Run: ./run.sh'
