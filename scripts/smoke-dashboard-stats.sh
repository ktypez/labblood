#!/usr/bin/env bash
# Smoke check for the Blood dashboard-stats service on the live host.
set -euo pipefail
REPO_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
BIN="$REPO_DIR/dashboard-stats/dashboard-stats"
PORT=18092
[ -x "$BIN" ] || { echo "missing $BIN — build first" >&2; exit 1; }
PID=""
cleanup() { [ -n "$PID" ] && kill "$PID" 2>/dev/null || true; }
trap cleanup EXIT
DASHBOARD_STATS_PORT="$PORT" "$BIN" >/dev/null 2>&1 &
PID=$!
for _ in $(seq 1 50); do curl -fsS -m 1 "http://127.0.0.1:$PORT/health" >/dev/null 2>&1 && break; sleep 0.1; done
pass() { printf '  ok   %s\n' "$*"; }
fail() { printf '  FAIL %s\n' "$*"; exit 1; }
echo "==> smoke dashboard-stats on :$PORT"
[ "$(curl -fsS -m 2 "http://127.0.0.1:$PORT/health")" = '{"ok":true}' ] && pass "/health" || fail "/health"
curl -fsS -m 5 "http://127.0.0.1:$PORT/api/stats" | python3 -c '
import json,sys
d=json.load(sys.stdin)
need={"cpu","memory","disk","uptime","loadAvg","network","host","os","cores","processes","battery","temps"}
missing=need-set(d)
if missing: raise SystemExit(f"missing keys: {missing}")
if len(d["loadAvg"])!=3: raise SystemExit("loadAvg shape")
print("  ok   /api/stats JSON shape")
'
echo "==> smoke OK"
