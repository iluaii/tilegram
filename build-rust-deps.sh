#!/usr/bin/env bash
# Builds tdesktop_rust: the Rust libraries Telegram Desktop 7.5+ needs
# (tlottie, wallet-engine, tinyasr, tinylid, tmath, tmarkdown) as one
# archive with headers, the way Telegram's Linux Docker image does it.
# Revisions come from Telegram/build/docker/centos_env/Dockerfile, so they
# follow the tdesktop version. Result: tdesktop/out/tdesktop_rust/{lib,include}.
# Needs git, cargo and rustc (Void: xbps-install rust cargo). ./build.sh
# runs it when the result is missing or the revisions changed.
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")" && pwd)
source="$root/tdesktop/void-build"
out="$root/tdesktop/out/tdesktop_rust"
work="$root/tdesktop/out/tdesktop_rust-src"
dockerfile="$source/Telegram/build/docker/centos_env/Dockerfile"
patches="$source/Telegram/ThirdParty/patches"

if ! command -v cargo >/dev/null; then
    echo 'cargo is missing: sudo xbps-install -S rust cargo' >&2
    exit 1
fi
# The revision fetched for each crate, from the Dockerfile's tdesktop_rust stage.
revision() {
    awk -v repo="$1" '
        $0 ~ "remote add origin .*/" repo "\\.git" { found = 1; next }
        found && /git fetch/ { print $NF; exit }
    ' "$dockerfile"
}
declare -A repos=(
    [tlottie]=https://github.com/dkaraush/tlottie.git
    [wallet-engine]=https://github.com/i582/wallet-engine.git
    [tinyasr]=https://github.com/dkaraush/tinyasr.git
    [tinylid]=https://github.com/dkaraush/tinylid.git
    [tmath]=https://github.com/desktop-app/tmath.git
    [tmarkdown]=https://github.com/desktop-app/tmarkdown.git
)
stamp=""
for name in tlottie wallet-engine tinyasr tinylid tmath tmarkdown; do
    rev=$(revision "$name")
    if [[ ! $rev =~ ^[0-9a-f]{40}$ ]]; then
        echo "No revision of $name in $dockerfile" >&2
        exit 1
    fi
    stamp+="$name $rev"$'\n'
done
stamp+="patches $(cat "$patches/wallet-engine.patch" "$patches/tdesktop_rust/Cargo.toml" "$patches/tdesktop_rust/Cargo.lock" | sha256sum | cut -c1-16)"$'\n'
# Both sides through $(...), which drops the trailing newline the same way.
if [[ -f $out/stamp && $(cat "$out/stamp") == "$(printf '%s' "$stamp")" ]]; then
    echo "tdesktop_rust is up to date: $out"
    exit 0
fi

rm -rf "$work"
mkdir -p "$work"
cd "$work"
for name in tlottie wallet-engine tinyasr tinylid tmath tmarkdown; do
    rev=$(revision "$name")
    git init -q "$name"
    git -C "$name" remote add origin "${repos[$name]}"
    if [[ $name == tinyasr ]]; then
        # Only the code: the repository also holds large files.
        git -C "$name" sparse-checkout set --cone include src
        git -C "$name" fetch -q --depth=1 --filter=blob:none origin "$rev"
    else
        git -C "$name" fetch -q --depth=1 origin "$rev"
    fi
    git -C "$name" -c advice.detachedHead=false checkout -q FETCH_HEAD
done
git -C wallet-engine apply "$patches/wallet-engine.patch"

# One archive for every Rust library: each staticlib carries its own copy of
# the Rust standard library, so separate ones clash at link time.
cargo new -q --lib --vcs none tdesktop_rust
cd tdesktop_rust
printf 'pub use ::tlottie;\npub use ::wallet_engine;\npub use ::tinyasr;\npub use ::tinylid;\npub use ::tmath_c;\npub use ::tmarkdown_c;\n' > src/lib.rs
cp "$patches/tdesktop_rust/Cargo.toml" "$patches/tdesktop_rust/Cargo.lock" .
export CARGO_TARGET_DIR="$work/target"
export CARGO_PROFILE_RELEASE_OPT_LEVEL=3 CARGO_PROFILE_RELEASE_CODEGEN_UNITS=1 \
    CARGO_PROFILE_RELEASE_PANIC=unwind CARGO_BUILD_JOBS="${JOBS:-3}"
nice -n 19 cargo rustc --locked --lib --release \
    --crate-type staticlib --crate-type cdylib

rm -rf "$out"
mkdir -p "$out/lib" "$out/include/"{tlottie,wallet_engine,tinyasr,tinylid,tmath,tmarkdown}
cp "$CARGO_TARGET_DIR/release/libtdesktop_rust.a" "$out/lib/"
cp ../tlottie/include/tlottie.h "$out/include/tlottie/"
cp ../tinyasr/include/tinyasr.h "$out/include/tinyasr/"
cp ../tinylid/include/tinylid.h "$out/include/tinylid/"
cp ../tmath/include/tmath.h "$out/include/tmath/"
cp -R ../tmath/replay/. "$out/include/tmath/"
cp ../tmarkdown/include/tmarkdown.h "$out/include/tmarkdown/"
nice -n 19 cargo run -q --manifest-path ../wallet-engine/bindgen/cpp/bindgen/Cargo.toml --locked -- \
    --library --out-dir "$out/include/wallet_engine" \
    "$CARGO_TARGET_DIR/release/libtdesktop_rust.so"
printf '%s' "$stamp" > "$out/stamp"
rm -rf "$work"
echo "Done: $out"
