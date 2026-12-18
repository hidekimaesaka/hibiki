#!/usr/bin/env bash
set -euo pipefail
export XDG_RUNTIME_DIR=$(mktemp -d)
export XDG_CONFIG_HOME=$(mktemp -d)
export XDG_DATA_HOME=$(mktemp -d)
export HIBIKI_VIRTUAL_AUDIO=1
pulseaudio --daemonize=yes --exit-idle-time=-1 -n --load=module-native-protocol-unix --load="module-null-sink sink_name=test rate=48000"
pactl info
ctest --test-dir "${1:-build}" -V
