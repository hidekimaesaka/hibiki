#!/usr/bin/env bash
set -euo pipefail
sdk=/work/ucrt64
qt="$sdk/share/qt6"
mkdir -p dist
stage=$(mktemp -d /work/bundle.XXXXXXXX)
mkdir -p "$stage/"{plugins,qml}
cp /work/obj/Hibiki.exe packaging/windows/qt.conf "$stage/"
cp -a "$qt/plugins/"{platforms,imageformats,iconengines,multimedia} "$stage/plugins/"
cp -a "$qt/qml/"{QtQuick,QtQml,QtCore} "$stage/qml/"
mkdir -p "$stage/qml/Qt/labs"
cp -a "$qt/qml/Qt/labs/folderlistmodel" "$stage/qml/Qt/labs/"
declare -A available
for dll in "$sdk"/bin/*.dll; do
  name=$(basename "$dll")
  available[${name,,}]="$dll"
done
mapfile -t pending < <(find "$stage" -iname '*.dll' -o -iname '*.exe')
while (( ${#pending[@]} )); do
  mapfile -t imports < <(x86_64-w64-mingw32-objdump -p "${pending[@]}" | awk '/DLL Name:/ {print tolower($3)}' | sort -u)
  pending=()
  for name in "${imports[@]}"; do
    file=${available[$name]:-}
    if [[ -n "$file" ]]; then
        cp "$file" "$stage/"
        pending+=("$file")
        unset 'available[$name]'
    fi
  done
done
mkdir -p "$stage/licenses"
install -m644 ui/fonts/Roboto-{COPYRIGHT,LICENSE}.txt "$stage/licenses/"
cp -a "$sdk/share/licenses/." "$stage/licenses/"
find /work -maxdepth 1 -name '*.pkg.tar.zst' -printf '%f\n' | sort > "$stage/licenses/msys2-packages.txt"
du -sh "$stage"
if [[ "${PREVIEW:-0}" == 1 ]]; then
    cd "$stage"
    export QT_QUICK_BACKEND=software QT_QPA_PLATFORM=offscreen
    export HIBIKI_SCREEN='Z:\work\windows.png'
    timeout 45s xvfb-run -a wine64 Hibiki.exe -platform offscreen
    test -s /work/windows.png
else
    output=$(mktemp -d /src/dist/.hibiki-installer.XXXXXXXX)
    makensis -V2 -DSTAGE="$stage" -DOUTPUT="$output/Hibiki-Setup-x64.exe" packaging/windows/hibiki.nsi
    mv "$output/Hibiki-Setup-x64.exe" dist/Hibiki-Setup-x64.exe
    rmdir "$output"
    file dist/Hibiki-Setup-x64.exe
fi
