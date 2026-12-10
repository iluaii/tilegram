#!/usr/bin/env bash
# Packs the client built by ./build.sh into a portable Linux archive:
# the program, the libraries it needs that a desktop may lack, Qt plugins and
# QML modules, and the customization folder. Libraries every desktop has
# (glibc, graphics drivers, X11/Wayland, fonts, D-Bus, GLib) come from the
# system, so they match its drivers and theme. The archive runs where glibc
# is at least the version it prints at the end.
# Result: out/tilegram-<version>-linux-x86_64.tar.xz
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")" && pwd)
bin="$root/tdesktop/out/tilegram-void/bin"
version=$(grep -o 'kVersion = "[^"]*"' \
    "$root/tdesktop/void-build/Telegram/SourceFiles/tilegram/shell.h" | cut -d'"' -f2)
name="tilegram-$version-linux-x86_64"
out="$root/out"
dir="$out/$name"
qt=$(qtpaths6 --query QT_INSTALL_PLUGINS 2>/dev/null || echo /usr/lib/qt6/plugins)
qml=$(qtpaths6 --query QT_INSTALL_QML 2>/dev/null || echo /usr/lib/qt6/qml)

[[ -x $bin/Telegram ]] || { echo "Build first: ./build.sh" >&2; exit 1; }

rm -rf "$dir"
mkdir -p "$dir/bin" "$dir/lib" "$dir/plugins" "$dir/qml" "$dir/share/tilegram"

# Libraries left to the system: present on every desktop and tied to its
# drivers, display server, fonts or session.
# libstdc++ too: a newer one from the system is what its graphics drivers need.
system='^(ld-linux.*|linux-vdso|libc|libm|libdl|libpthread|librt|libresolv|libutil|libanl|libstdc\+\+|libgcc_s'
system+='|libGL|libGLX|libEGL|libGLdispatch|libOpenGL|libgbm|libdrm|libvulkan|libva.*|libvdpau'
system+='|libX11|libX11-xcb|libxcb.*|libXau|libXdmcp|libXext|libXrender|libXfixes|libXdamage'
system+='|libXcomposite|libXrandr|libXtst|libXi|libXcursor|libXinerama|libxkbcommon.*|libSM|libICE'
system+='|libwayland-.*|libdecor.*|libfontconfig|libfreetype|libharfbuzz.*|libpng16|libz|libexpat'
system+='|libdbus-1|libudev|libsystemd|libelogind|libasound|libpulse.*'
system+='|libglib-2\.0|libgobject-2\.0|libgio-2\.0|libgmodule-2\.0|libgthread-2\.0|libffi|libpcre2-8'
system+='|libmount|libblkid|libselinux|libuuid'
system+='|libpango.*|libcairo.*|libpixman-1|libfribidi|libthai|libdatrie|libgraphite2|libbz2|libbrotli.*'
system+='|libgtk-3|libgdk-3|libatk.*|libgdk_pixbuf.*|libepoxy'
system+='|libgssapi_krb5|libkrb5|libk5crypto|libkrb5support|libcom_err|libkeyutils)\.so'

# Copies the libraries a file needs, except the system's, into lib/.
bundle() {
    ldd "$1" 2>/dev/null | awk '/=> \// { print $1, $3 }' | while read -r soname path; do
        soname=${soname##*/}
        if [[ $soname =~ $system ]] || [[ -e $dir/lib/$soname ]]; then
            continue
        fi
        cp -L "$path" "$dir/lib/$soname"
        bundle "$path"
    done
}

echo "Program"
strip -o "$dir/bin/Telegram" "$bin/Telegram"
cp "$bin/tilegramctl" "$dir/bin/"
bundle "$bin/Telegram"

echo "Qt plugins"
for sub in platforms platformthemes platforminputcontexts imageformats iconengines tls \
        networkinformation xcbglintegrations \
        wayland-decoration-client wayland-graphics-integration-client wayland-shell-integration; do
    [[ -d $qt/$sub ]] && cp -rL "$qt/$sub" "$dir/plugins/"
done
echo "QML modules"
for module in QtQml QtQuick QtCore; do
    [[ -d $qml/$module ]] && cp -rL "$qml/$module" "$dir/qml/"
done
# Debug and designer leftovers.
find "$dir/qml" -name '*.qmltypes' -o -name 'designer' -type d | xargs rm -rf
find "$dir/plugins" "$dir/qml" -name '*.so' | while read -r plugin; do
    bundle "$plugin"
done

echo "Customization"
cp -r "$root/customization" "$dir/share/tilegram/"
rm -rf "$dir/share/tilegram/customization/tests"

# Qt looks for plugins and QML next to the program.
cat > "$dir/bin/qt.conf" <<'EOF'
[Paths]
Prefix = ..
Plugins = plugins
Qml2Imports = qml
EOF

install -m 644 "$root/assets/logo.svg" "$dir/share/tilegram/tilegram.svg"
install -m 644 "$root/assets/logo-512.png" "$dir/share/tilegram/tilegram.png"
sed 's|"@RUN@"|tilegram|' "$root/assets/io.github.iluaii.tilegram.desktop" \
    > "$dir/share/tilegram/io.github.iluaii.tilegram.desktop"

cat > "$dir/tilegram" <<'EOF'
#!/bin/sh
# Starts Tilegram from this folder. --install puts a launcher and an icon
# into ~/.local/share, so it shows up in the application menu.
here=$(CDPATH='' cd -- "$(dirname -- "$(readlink -f -- "$0")")" && pwd)
if [ "${1:-}" = "--install" ]; then
    data="${XDG_DATA_HOME:-$HOME/.local/share}"
    mkdir -p "$data/applications" "$data/icons/hicolor/scalable/apps" "$data/icons/hicolor/512x512/apps"
    sed "s|^Exec=tilegram|Exec=\"$here/tilegram\"|" "$here/share/tilegram/io.github.iluaii.tilegram.desktop" \
        > "$data/applications/io.github.iluaii.tilegram.desktop"
    cp "$here/share/tilegram/tilegram.svg" "$data/icons/hicolor/scalable/apps/io.github.iluaii.tilegram.svg"
    cp "$here/share/tilegram/tilegram.png" "$data/icons/hicolor/512x512/apps/io.github.iluaii.tilegram.png"
    echo "Tilegram is in the application menu now."
    exit 0
fi
export LD_LIBRARY_PATH="$here/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
export QT_PLUGIN_PATH="$here/plugins"
export QML2_IMPORT_PATH="$here/qml"
exec "$here/bin/Telegram" "$@"
EOF
chmod +x "$dir/tilegram"

cat > "$dir/README.txt" <<EOF
Tilegram $version — https://github.com/iluaii/tilegram

Run:      ./tilegram
Menu:     ./tilegram --install   (a launcher and icon in ~/.local/share)
Config:   ~/.config/tilegram/config.toml
Profile:  ~/.local/share/tilegram (separate from the official Telegram)

The built-in themes and the QML shell are in share/tilegram/customization.
Tilegram is an unofficial client, not made or supported by Telegram.
Report bugs at https://github.com/iluaii/tilegram/issues
EOF
cp "$root/LICENSE" "$dir/"

# The newest glibc any packed file asks for.
glibc=$(find "$dir" -type f \( -name '*.so*' -o -path '*/bin/*' \) -exec strings {} + 2>/dev/null \
    | grep -o 'GLIBC_2\.[0-9]*' | sort -uV | tail -1)
glibcxx=$(find "$dir" -type f \( -name '*.so*' -o -path '*/bin/*' \) -exec strings {} + 2>/dev/null \
    | grep -o 'GLIBCXX_3\.4\.[0-9]*' | sort -uV | tail -1)
echo "Archive"
XZ_OPT="-T3" nice -n 19 tar -C "$out" -cJf "$out/$name.tar.xz" "$name"
du -sh "$dir" "$out/$name.tar.xz"
echo "Needs $glibc and $glibcxx (libstdc++) or newer."
