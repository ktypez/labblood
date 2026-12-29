#!/usr/bin/env bash
# Smoke check for the Blood lab-battery-watch (read-only; no Telegram, no charge change).
set -euo pipefail
REPO_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
BIN="$REPO_DIR/battery-watch/battery-watch"
[ -x "$BIN" ] || { echo "missing $BIN — build first" >&2; exit 1; }
pass() { printf '  ok   %s\n' "$*"; }
fail() { printf '  FAIL %s\n' "$*"; exit 1; }
echo "==> smoke battery-watch"
"$BIN" status 2>&1 | grep -qE '^service=.*SoC=[0-9]+%' && pass "status line" || fail "status line"
out="$(sudo -u admin "$BIN" watchdog 2>&1 | tail -1 || true)"
echo "$out" | grep -qE 'no readable token|watchdog healthy' && pass "watchdog no-token path" || fail "watchdog output: $out"
echo "==> smoke OK"
