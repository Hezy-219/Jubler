#!/usr/bin/env bash
# Streams the Jubler desktop GUI to a browser: Xvfb -> x11vnc -> websockify/noVNC.
# Usage: scripts/web-preview.sh [subtitle files to open...]
# Env: PORT (default 6080), BUILD_DIR (default build), NOVNC_DIR, WEBSOCKIFY
set -euo pipefail

cd "$(dirname "$0")/.."

PORT="${PORT:-6080}"
BUILD_DIR="${BUILD_DIR:-build}"
NOVNC_DIR="${NOVNC_DIR:-/opt/novnc}"
WEBSOCKIFY="${WEBSOCKIFY:-/opt/websockify/bin/websockify}"
DISPLAY_NUM="${DISPLAY_NUM:-99}"
VNC_PORT="${VNC_PORT:-5999}"
GEOMETRY="${GEOMETRY:-1280x800x24}"

JUBLER="$BUILD_DIR/jubler"
[[ -x "$JUBLER" ]] || { echo "Missing $JUBLER; build the app first." >&2; exit 1; }
[[ -d "$NOVNC_DIR" ]] || { echo "Missing noVNC at $NOVNC_DIR." >&2; exit 1; }

export DISPLAY=":$DISPLAY_NUM"
export QT_QPA_PLATFORM=xcb
export LD_LIBRARY_PATH="/usr/local/lib64:/usr/local/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"

pids=()
cleanup() { kill "${pids[@]}" 2>/dev/null || true; }
trap cleanup EXIT INT TERM

rm -f "/tmp/.X${DISPLAY_NUM}-lock" "/tmp/.X11-unix/X${DISPLAY_NUM}"
Xvfb "$DISPLAY" -screen 0 "$GEOMETRY" -nolisten tcp &
pids+=($!)
for _ in $(seq 50); do [[ -e "/tmp/.X11-unix/X${DISPLAY_NUM}" ]] && break; sleep 0.1; done

x11vnc -display "$DISPLAY" -rfbport "$VNC_PORT" -localhost -forever -shared -nopw -quiet &
pids+=($!)

(
  while true; do
    "$JUBLER" "$@" || true
    sleep 1
  done
) &
pids+=($!)

web_dir="$(mktemp -d)"
for entry in "$NOVNC_DIR"/*; do ln -s "$entry" "$web_dir/"; done
cat > "$web_dir/index.html" <<'HTML'
<!doctype html>
<meta http-equiv="refresh" content="0; url=vnc.html?autoconnect=true&resize=scale&reconnect=true">
<title>Jubler</title>
HTML

"$WEBSOCKIFY" --web "$web_dir" "0.0.0.0:$PORT" "localhost:$VNC_PORT"
