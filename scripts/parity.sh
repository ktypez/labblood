#!/usr/bin/env bash
# Parity check: Blood device-status vs the Python reference on the same host.
# Runs both binaries on throwaway ports against the live /proc + /sys and compares
# /health, /status auth behavior and the JSON key set / values that should match.
# Usage: scripts/parity.sh [--blood PORT] [--py PORT] [--token-file FILE]
set -euo pipefail
BLOOD_PORT=18091
PY_PORT=18090
TOKEN_FILE=/etc/device-status.token
REPO_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
while (($#)); do
  case "$1" in
    --blood) BLOOD_PORT="$2"; shift 2 ;;
    --py) PY_PORT="$2"; shift 2 ;;
    --token-file) TOKEN_FILE="$2"; shift 2 ;;
    *) echo "unknown option: $1" >&2; exit 2 ;;
  esac
done
BLOOD_BIN="$REPO_DIR/device-status/device-status"
PY_SRC=/usr/local/sbin/device-status-api
[ -x "$BLOOD_BIN" ] || { echo "missing $BLOOD_BIN — build: (cd $REPO_DIR/device-status && blood build --release -o device-status)" >&2; exit 1; }
[ -f "$PY_SRC" ] || { echo "missing reference $PY_SRC" >&2; exit 1; }

TOKEN="$(cat "$TOKEN_FILE" 2>/dev/null || true)"
BPID=""; PPID_=""
cleanup() { [ -n "$BPID" ] && kill "$BPID" 2>/dev/null || true; [ -n "$PPID_" ] && kill "$PPID_" 2>/dev/null || true; }
trap cleanup EXIT

# Python reference has a hardcoded port; run a copy with PORT patched for the test.
PY_TMP="$(mktemp -d)/device-status-api"
rm -f /tmp/parity-py.log /tmp/parity-blood.json /tmp/parity-py.json
sed "s/^PORT = 8090/PORT = $PY_PORT/" "$PY_SRC" > "$PY_TMP"
python3 "$PY_TMP" >/tmp/parity-py.log 2>&1 &
PPID_=$!
DEVICE_STATUS_PORT="$BLOOD_PORT" "$BLOOD_BIN" >/dev/null 2>&1 &
BPID=$!
for _ in $(seq 1 50); do
  curl -fsS -m 1 "http://127.0.0.1:$BLOOD_PORT/health" >/dev/null 2>&1 && break
  sleep 0.1
done
for _ in $(seq 1 100); do
  curl -fsS -m 1 "http://127.0.0.1:$PY_PORT/health" >/dev/null 2>&1 && break
  sleep 0.1
done

pass() { printf '  ok   %s\n' "$*"; }
fail() { printf '  FAIL %s\n' "$*"; exit 1; }

echo "==> parity blood :$BLOOD_PORT vs python :$PY_PORT"
hb="$(curl -fsS -m 2 "http://127.0.0.1:$BLOOD_PORT/health" | python3 -c 'import json,sys; print(json.load(sys.stdin)=={"ok":True})')"
hp="$(curl -fsS -m 2 "http://127.0.0.1:$PY_PORT/health" | python3 -c 'import json,sys; print(json.load(sys.stdin)=={"ok":True})')"
[ "$hb" = "True" ] && pass "blood /health" || fail "blood /health"
[ "$hp" = "True" ] && pass "python /health" || fail "python /health"

code_b="$(curl -sS -m 2 -o /dev/null -w '%{http_code}' "http://127.0.0.1:$BLOOD_PORT/status")"
code_p="$(curl -sS -m 2 -o /dev/null -w '%{http_code}' "http://127.0.0.1:$PY_PORT/status")"
[ "$code_b" = "$code_p" ] && pass "no-token status code ($code_b)" || fail "no-token status code differs: blood=$code_b python=$code_p"

if [ -n "$TOKEN" ]; then
  curl -fsS -m 3 "http://127.0.0.1:$BLOOD_PORT/status?token=$TOKEN" > /tmp/parity-blood.json
  curl -fsS -m 3 "http://127.0.0.1:$PY_PORT/status?token=$TOKEN" > /tmp/parity-py.json
  python3 - <<'PY'
import json, sys
a = json.load(open('/tmp/parity-blood.json'))
b = json.load(open('/tmp/parity-py.json'))
def keys(o, p=''):
    out = set()
    if isinstance(o, dict):
        for k, v in o.items():
            out.add(p + k)
            out |= keys(v, p + k + '.')
    return out
ka, kb = keys(a), keys(b)
if ka != kb:
    print('key sets differ:', sorted(ka ^ kb)); sys.exit(1)
for k in ('hostname', 'services'):
    if a.get(k) != b.get(k):
        print('value differs for', k, a.get(k), b.get(k)); sys.exit(1)
# battery fields that change only on charge transitions
for k in ('capacity_pct', 'status', 'charger_online', 'current_max', 'charge_mode'):
    if a['battery'].get(k) != b['battery'].get(k):
        print('battery differs for', k, a['battery'].get(k), b['battery'].get(k)); sys.exit(1)
# volatile counters: shape and small tolerance
if abs(a['memory']['total_mb'] - b['memory']['total_mb']) > 0:
    print('memory total differs'); sys.exit(1)
for k in ('available_mb', 'used_mb', 'swap_used_mb'):
    if abs(a['memory'][k] - b['memory'][k]) > 64:
        print('memory volatile differs for', k); sys.exit(1)
if a.get('cpu_temp_max_c') is None or b.get('cpu_temp_max_c') is None:
    print('cpu_temp_max_c missing'); sys.exit(1)
if not (isinstance(a.get('loadavg'), list) and len(a['loadavg']) == 3):
    print('loadavg shape wrong', a.get('loadavg')); sys.exit(1)
print('  ok   json key set and stable fields match')
PY
  pass "token status parity"
  [ "$(curl -sS -m 2 -o /dev/null -w '%{http_code}' -H "X-Device-Token: $TOKEN" "http://127.0.0.1:$BLOOD_PORT/status")" = "200" ] && pass "X-Device-Token header" || fail "X-Device-Token header"
  [ "$(curl -sS -m 2 -o /dev/null -w '%{http_code}' "http://127.0.0.1:$BLOOD_PORT/status?token=wrong")" = "401" ] && pass "bad token 401" || fail "bad token not 401"
else
  echo "  skip token checks (no readable token file)"
fi
echo "==> parity OK"
