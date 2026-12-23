#!/usr/bin/env bash
# Start the StockFlow backend and Flutter web app together.
# Press Ctrl+C to stop both services.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BACKEND_URL="http://localhost:3001/health"
MAX_WAIT=60
CLEANUP_DONE=0
CODESPACE_ENTRY="$ROOT_DIR/frontend/lib/codespace_main.dart"

# In GitHub Codespaces, point the web client at the forwarded API port so the app
# works both through local port forwarding and the Codespaces HTTPS URLs.
API_BASE_URL=""
CODESPACE_DOMAIN="${GITHUB_CODESPACES_PORT_FORWARDING_DOMAIN:-}"
if [[ -n "${CODESPACE_NAME:-}" && -n "$CODESPACE_DOMAIN" ]]; then
  API_BASE_URL="https://${CODESPACE_NAME}-3001.${CODESPACE_DOMAIN}"
fi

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
  rm -f "$CODESPACE_ENTRY"
}

trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

BACKEND_SCRIPT='
  set -e
  cd "$1"
  if [ ! -f .env ]; then
    if [ ! -f .env.example ]; then
      echo "Missing .env.example in $1" >&2
      exit 1
    fi
    echo "Creating .env from .env.example..."
    cp .env.example .env
    if [ -n "${2:-}" ] && [ -n "${3:-}" ]; then
      sed -i "s|^WEBAUTHN_RP_ID=.*|WEBAUTHN_RP_ID=$3|" .env
      sed -i "s|^WEBAUTHN_ORIGIN=.*|WEBAUTHN_ORIGIN=https://$2-8080.$3|" .env
    fi
  fi
  npm install
  if [ ! -d node_modules/.prisma/client ]; then
    echo "Generating Prisma Client..."
    npx prisma generate
  fi
  if [ ! -f prisma/dev.db ]; then
    echo "Creating SQLite database..."
    npx prisma db push
  fi
  npm run dev
'

echo "Starting backend (npm install && npm run dev)..."
if command -v setsid >/dev/null 2>&1; then
  setsid bash -c "$BACKEND_SCRIPT" _ "$ROOT_DIR/backend" "${CODESPACE_NAME:-}" "$CODESPACE_DOMAIN" &
else
  bash -c "$BACKEND_SCRIPT" _ "$ROOT_DIR/backend" "${CODESPACE_NAME:-}" "$CODESPACE_DOMAIN" &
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

FLUTTER_ARGS=(-d web-server --web-hostname 127.0.0.1 --web-port 8080)
if [[ -n "$API_BASE_URL" ]]; then
  cat > "$CODESPACE_ENTRY" <<EOF
import 'package:flutter/material.dart';
import 'api_service.dart';
import 'main.dart' as stockflow;

void main() => runApp(stockflow.StockFlowApp(
      api: ApiService(baseUrl: '$API_BASE_URL'),
    ));
EOF
  FLUTTER_ARGS=(-t lib/codespace_main.dart "${FLUTTER_ARGS[@]}")
  echo "Codespace detected: using API at $API_BASE_URL"
fi

echo "Starting Flutter web app on http://127.0.0.1:8080 ..."
cd "$ROOT_DIR/frontend"
flutter pub get
flutter run "${FLUTTER_ARGS[@]}"
