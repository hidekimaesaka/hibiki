#!/usr/bin/env bash
set -euo pipefail
export WINEPATH='Z:\work\ucrt64\bin'
qt=/work/ucrt64/share/qt6
src=/src
mkdir -p /work/obj /src/dist "$WINEPREFIX"
cd /work/obj
wineserver64 -p120
for header in audio library; do
    wine64 "$qt/bin/moc.exe" -DQ_OS_WIN "Z:\\src\\src\\$header.h" -o "moc_$header.cpp"
done
wine64 "$qt/bin/rcc.exe" --name ui 'Z:\src\ui.qrc' -o qrc_ui.cpp
flags=(-std=c++20 -O2 -mcrtdll=ucrt -DNOMINMAX -DWIN32_LEAN_AND_MEAN -DQT_NO_DEBUG -D_WIN32_WINNT=0x0A00 -DUNICODE -D_UNICODE
    -I/src/src -I/work/ucrt64/include -I/work/ucrt64/include/qt6)
for module in Core Concurrent Gui Widgets Qml Quick QuickControls2 Multimedia Network; do
    flags+=("-I/work/ucrt64/include/qt6/Qt$module")
done
if [[ "${PREVIEW:-0}" == 1 ]]; then flags+=(-DHIBIKI_PREVIEW); fi
jobs=()
for file in /src/src/*.cpp moc_library.cpp moc_audio.cpp qrc_ui.cpp; do
    base=$(basename "$file" .cpp)
    x86_64-w64-mingw32-g++ "${flags[@]}" -c "$file" -o "$base.o" &
    jobs+=($!)
    if (( ${#jobs[@]}>=5 )); then
        for job in "${jobs[@]}"; do wait "$job"; done
        jobs=()
    fi
done
for job in "${jobs[@]}"; do wait "$job"; done
x86_64-w64-mingw32-g++ -mwindows -mcrtdll=ucrt -s *.o -L/work/ucrt64/lib \
    -lQt6QuickControls2 -lQt6Quick -lQt6Qml -lQt6Widgets -lQt6Multimedia -lQt6Gui -lQt6Network -lQt6Concurrent -lQt6Core \
    -ltag -lsqlite3 -lavformat -lavcodec -lavutil -lswresample -lole32 -luuid -lksuser -o Hibiki.exe
file Hibiki.exe
