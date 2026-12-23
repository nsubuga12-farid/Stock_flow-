#!/usr/bin/env bash
# Start the StockFlow backend and Flutter web app together.
# Press Ctrl+C to stop both services.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BACKEND_URL="http://localhost:3001/health"
MAX_WAIT=60
CLEANUP_DONE=0

cleanup() {
  if [[ "$CLEANUP_DONE" == "1" ]]; then
    return
  fi
  CLEANUP_DONE=1
  echo ""
  echo "Stopping StockFlow backend..."
  if [[ -n "${BACKEND_PID:-}" ]] && kill -0 "$BACKEND_PID" 2>/dev/null; then
    if command -v setsid >/dev/null 2>&1; then
      # Kill the whole process group (npm -> nodemon -> node)
      kill -TERM -- "-$BACKEND_PID" 2>/dev/null || true
    else
      pkill -TERM -P "$BACKEND_PID" 2>/dev/null || true
      kill -TERM "$BACKEND_PID" 2>/dev/null || true
    fi
    wait "$BACKEND_PID" 2>/dev/null || true
  fi
}

trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

echo "Starting backend (npm install && npm run dev)..."
if command -v setsid >/dev/null 2>&1; then
  setsid bash -c 'cd "$1" && npm install && npm run dev' _ "$ROOT_DIR/backend" &
else
  (cd "$ROOT_DIR/backend" && npm install && npm run dev) &
fi
BACKEND_PID=$!

echo "Waiting for $BACKEND_URL ..."
for ((i = 1; i <= MAX_WAIT; i++)); do
  if curl -fsS "$BACKEND_URL" >/dev/null 2>&1; then
    echo "Backend is ready."
    break
  fi
  if ! kill -0 "$BACKEND_PID" 2>/dev/null; then
    echo "Backend exited before becoming healthy." >&2
    exit 1
  fi
  sleep 1
done

if ! curl -fsS "$BACKEND_URL" >/dev/null 2>&1; then
  echo "Backend did not respond at $BACKEND_URL within ${MAX_WAIT}s." >&2
  exit 1
fi

echo "Starting Flutter web app on http://127.0.0.1:8080 ..."
cd "$ROOT_DIR/frontend"
flutter pub get
flutter run -d web-server --web-hostname 127.0.0.1 --web-port 8080
