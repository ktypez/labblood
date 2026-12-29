#!/usr/bin/env bash
# Parity check for lab-battery-watch: run Blood and Python `status` against the
# same live sysfs/state (read-only), and run `watchdog` with a token-less env so
# neither sends a Telegram message. Never changes charge state.
set -euo pipefail
REPO_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
BLOOD="$REPO_DIR/battery-watch/battery-watch"
PY_REF=/usr/local/sbin/lab-battery-watch
[ -x "$BLOOD" ] || { echo "missing $BLOOD — build first" >&2; exit 1; }
[ -f "$PY_REF" ] || { echo "missing reference $PY_REF" >&2; exit 1; }
pass() { printf '  ok   %s\n' "$*"; }
fail() { printf '  FAIL %s\n' "$*"; exit 1; }

# status: compare everything except heartbeat_age (advances between runs)
strip() { sed -E 's/heartbeat_age=[-0-9]+s/heartbeat_age=Xs/'; }
b="$("$BLOOD" status 2>&1 | strip)"
p="$(python3 "$PY_REF" status 2>&1 | strip)"
[ "$b" = "$p" ] && pass "status output matches" || fail "status differs:\n blood=$b\n py=$p"

# watchdog with an env file that has no token: both must log the same no-token line
WORK="$(mktemp -d)"; trap 'rm -rf "$WORK"' EXIT
printf '# empty\n' > "$WORK/empty.env"
# The Blood port reads /etc/lab-battery-watch.env first, so run it as the
# unprivileged user: the root-only env is unreadable, the /etc/overwatch/env
# fallback is absent, so load_env finds no token and sends nothing.
bw="$(sudo -u admin "$BLOOD" watchdog 2>&1 | tail -1 || true)"
pw="$(sudo -u admin python3 "$PY_REF" watchdog 2>&1 | tail -1 || true)"
[ "$bw" = "$pw" ] && pass "watchdog no-token path matches" || fail "watchdog differs:\n blood=$bw\n py=$pw"
echo "==> battery parity OK"
