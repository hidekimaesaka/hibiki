#!/usr/bin/env bash
# Run from the project root in hibiki-builder.
set -euo pipefail
mkdir -p dist
stage=$(mktemp -d)
dest="$stage/Hibiki.AppDir"
runtime="$stage/runtime"
qt=/usr/lib/x86_64-linux-gnu/qt6
mkdir -p "$dest/usr/"{lib,bin,plugins}
install -m755 packaging/AppRun "$dest/"
install -m644 packaging/hibiki.desktop "$dest/"
install -m644 ui/logo.svg "$dest/hibiki.svg"
ln -s hibiki.svg "$dest/.DirIcon"
install -m644 packaging/qt.conf "$dest/usr/bin/"
install -m755 "${1:-build/hibiki}" "$dest/usr/bin/hibiki"
cp -a "$qt/qml" "$dest/usr/"
test -f "$dest/usr/qml/Qt/labs/folderlistmodel/qmldir"
for plugin in platforms imageformats xcbglintegrations wayland* iconengines platforminputcontexts multimedia; do
    for path in "$qt"/plugins/$plugin; do
        if [[ -d "$path" ]]; then cp -a "$path" "$dest/usr/plugins/"; fi
    done
done
# ldd returns transitive dependencies. Use the host's libc, GPU drivers and display servers.
find "$dest/usr" -type f \( -name '*.so*' -o -name hibiki \) -exec ldd {} + |
    awk '/=> \// {print $3}' | sort -u |
    while read -r lib; do
        case "$(basename "$lib")" in
            libc.so.*|libm.so.*|libpthread.so.*|libdl.so.*|librt.so.*|libresolv.so.*|libGL*.so.*|libEGL*.so.*|libdrm*.so.*|libwayland-*.so.*|libX11*.so.*|libxcb.so.*) continue ;;
        esac
        cp -L "$lib" "$dest/usr/lib/"
    done
# Preserve the license notices and package versions from the build environment.
mkdir -p "$dest/usr/share/licenses/ubuntu"
install -m644 ui/fonts/Roboto-{COPYRIGHT,LICENSE}.txt "$dest/usr/share/licenses/"
for notice in /usr/share/doc/*/copyright; do
    [[ -f "$notice" ]] || continue
    package=$(basename "$(dirname "$notice")")
    install -m644 "$notice" "$dest/usr/share/licenses/ubuntu/$package.txt"
done
cp -a /usr/share/common-licenses "$dest/usr/share/licenses/"
dpkg-query -W -f='${Package}\t${Version}\n' > "$dest/usr/share/licenses/ubuntu-packages.tsv"
if [[ -f /work/runtime-x86_64 ]]; then
    cp /work/runtime-x86_64 "$runtime"
else
    curl -fsSL --retry 3 https://github.com/AppImage/type2-runtime/releases/download/continuous/runtime-x86_64 -o "$runtime"
fi
printf '617aa77314d57c8b8e4fae9c3f0b35af7b30d5529cb69e98f64f92510ed98a46  %s\n' "$runtime" | sha256sum -c -
desktop-file-validate "$dest/hibiki.desktop"
out=dist/Hibiki-x86_64.AppImage
offset=$(stat -c%s "$runtime")
mksquashfs "$dest" "$stage/image" -noappend -offset "$offset" -all-root -comp zstd -no-progress
dd if="$runtime" of="$stage/image" conv=notrunc status=none
install -m755 "$stage/image" "$out"
sha256sum "$out"
