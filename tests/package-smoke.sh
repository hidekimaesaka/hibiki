#!/usr/bin/env bash
# Run in hibiki-test with the finished AppImage mounted at /src/dist.
set -euo pipefail
export HOME=$(mktemp -d)
export XDG_RUNTIME_DIR=$(mktemp -d)
export XDG_DATA_HOME="$HOME/.local/share" XDG_CONFIG_HOME="$HOME/.config"
export QT_QPA_PLATFORM=xcb QT_QUICK_BACKEND=software DISPLAY=:88
ulimit -c 0
Xvfb "$DISPLAY" -ac -screen 0 1600x1000x24 >"$HOME/xvfb.log" 2>&1 &
xvfb=$!
pid=
cleanup() {
    if [[ -n "$pid" ]]; then
        kill "$pid" 2>/dev/null || true
        wait "$pid" 2>/dev/null || true
    fi
    kill "$xvfb" 2>/dev/null || true
    if [[ -f "$HOME/hibiki.log" ]]; then cat "$HOME/hibiki.log"; fi
}
trap cleanup EXIT
sleep 1
mkdir -p "$HOME/Music/Album"
ffmpeg -v error -f lavfi -i sine=frequency=440:duration=3 -metadata title='Folder test' -c:a flac "$HOME/Music/Album/Folder.flac"
ffmpeg -v error -f lavfi -i sine=frequency=880:duration=3 -metadata title='File test' -c:a flac "$HOME/Music/Loose.flac"
pulseaudio --daemonize=yes --exit-idle-time=-1 -n --load=module-native-protocol-unix --load='module-null-sink sink_name=test rate=48000'
(cd "$HOME" && /src/dist/Hibiki-x86_64.AppImage --appimage-extract >/dev/null)
"$HOME/squashfs-root/AppRun" >"$HOME/hibiki.log" 2>&1 &
pid=$!
window=$(timeout 20s xdotool search --sync --name '^Hibiki$' | head -1)
sleep 1

assert_scale() {
    for _ in $(seq 1 25); do
        if grep -qx "fontScale=$1" "$XDG_CONFIG_HOME/Hibiki/Hibiki.conf" 2>/dev/null; then
            echo "Saved font scale: $1%"
            return
        fi
        sleep 0.2
    done
    echo "Font scale $1% was not saved" >&2
    return 1
}

# Check the actual settings controls and persisted value, then restore the default.
xdotool mousemove --window "$window" 700 110 click 1
xdotool key --window "$window" ctrl+comma
sleep 0.7
xdotool mousemove --window "$window" 918 318 click 1
assert_scale 55
xdotool mousemove --window "$window" 898 264 click 1
assert_scale 50
xdotool mousemove --window "$window" 925 213 click 1

assert_tracks() {
    python3 - "$XDG_DATA_HOME/Hibiki/Hibiki/hibiki.db" "$@" <<'PY'
import sqlite3
import sys
import time

expected = set(sys.argv[2:])
for _ in range(30):
    with sqlite3.connect(sys.argv[1]) as db:
        actual = {row[0] for row in db.execute('SELECT title FROM tracks')}
    if actual == expected:
        print('Imported:', ', '.join(sorted(actual)))
        break
    time.sleep(0.2)
else:
    raise SystemExit(f'Expected {expected}, found {actual}')
PY
    kill -0 "$pid"
    if grep -E 'Failed to load non-native|module .* is not installed' "$HOME/hibiki.log"; then
        return 1
    fi
}

# Click the actual welcome-page button, choose the fixture folder, and accept.
xdotool mousemove --window "$window" 825 391 click 1
sleep 0.7
xdotool mousemove --window "$window" 500 322 click 1
xdotool mousemove --window "$window" 880 626 click 1
assert_tracks 'Folder test'

# Open the multi-file picker using its public shortcut and import the loose file.
xdotool key --window "$window" ctrl+o
sleep 0.7
xdotool mousemove --window "$window" 500 360 click 1
xdotool mousemove --window "$window" 880 626 click 1
assert_tracks 'Folder test' 'File test'

# Start playback through the songs view and verify that the track enters history.
xdotool mousemove --window "$window" 1180 164 click 1
sleep 0.7
xdotool mousemove --window "$window" 400 235 click --repeat 2 1
python3 - "$XDG_DATA_HOME/Hibiki/Hibiki/hibiki.db" <<'PY'
import sqlite3
import sys
import time

for _ in range(20):
    with sqlite3.connect(sys.argv[1]) as db:
        if db.execute('SELECT count(*) FROM history').fetchone()[0] > 0:
            print('Playback entered history')
            break
    time.sleep(0.2)
else:
    raise SystemExit('Playback did not enter history')
PY
kill -0 "$pid"

# Opening and cancelling a picker must keep the catalog and process intact.
xdotool key --window "$window" ctrl+o
sleep 0.7
xdotool mousemove --window "$window" 968 626 click 1
assert_tracks 'Folder test' 'File test'
