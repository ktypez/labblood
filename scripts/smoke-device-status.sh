#!/usr/bin/env bash
# Smoke check for the Blood device-status API on the live host.
# Runs the binary on a throwaway port and checks /health, auth and the JSON shape.
set -euo pipefail
REPO_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
BIN="$REPO_DIR/device-status/device-status"
PORT=18091
[ -x "$BIN" ] || { echo "missing $BIN — build first" >&2; exit 1; }
TOKEN="$(cat /etc/device-status.token 2>/dev/null || true)"
PID=""
cleanup() { [ -n "$PID" ] && kill "$PID" 2>/dev/null || true; }
trap cleanup EXIT
DEVICE_STATUS_PORT="$PORT" "$BIN" >/dev/null 2>&1 &
PID=$!
for _ in $(seq 1 50); do curl -fsS -m 1 "http://127.0.0.1:$PORT/health" >/dev/null 2>&1 && break; sleep 0.1; done
pass() { printf '  ok   %s\n' "$*"; }
fail() { printf '  FAIL %s\n' "$*"; exit 1; }
echo "==> smoke device-status on :$PORT"
[ "$(curl -fsS -m 2 "http://127.0.0.1:$PORT/health")" = '{"ok":true}' ] && pass "/health" || fail "/health"
code="$(curl -sS -m 2 -o /dev/null -w '%{http_code}' "http://127.0.0.1:$PORT/status")"
if [ -n "$TOKEN" ]; then
  [ "$code" = "401" ] && pass "no-token 401" || fail "no-token expected 401, got $code"
  curl -fsS -m 3 "http://127.0.0.1:$PORT/status?token=$TOKEN" | python3 -c '
import json,sys
d=json.load(sys.stdin)
need={"hostname","timestamp","uptime_s","loadavg","cpu_temp_max_c","memory","battery","services"}
missing=need-set(d)
if missing: raise SystemExit(f"missing keys: {missing}")
if not isinstance(d["battery"].get("capacity_pct"), (int,type(None))): raise SystemExit("battery shape")
print("  ok   /status JSON shape")
'
  [ "$(curl -sS -m 2 -o /dev/null -w '%{http_code}' -H "X-Device-Token: $TOKEN" "http://127.0.0.1:$PORT/status")" = "200" ] && pass "X-Device-Token header" || fail "X-Device-Token header"
  [ "$(curl -sS -m 2 -o /dev/null -w '%{http_code}' "http://127.0.0.1:$PORT/status?token=wrong")" = "401" ] && pass "bad token 401" || fail "bad token not 401"
else
  echo "  skip token checks (no readable token file)"
fi
echo "==> smoke OK"
