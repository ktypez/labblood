#!/usr/bin/env bash
# install.sh — staged install of the Blood device-status-api on the lab host.
# Keeps the Python reference as /usr/local/sbin/device-status-api.py for rollback.
# Usage: deploy/install.sh [--dry-run] [--binary PATH]
set -euo pipefail
REPO_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
BINARY="$REPO_DIR/device-status/device-status"
TARGET=/usr/local/sbin/device-status-api
PY_BACKUP=/usr/local/sbin/device-status-api.py
UNIT=/etc/systemd/system/device-status-api.service
DRY=0
while (($#)); do
  case "$1" in
    --dry-run) DRY=1; shift ;;
    --binary) BINARY="$2"; shift 2 ;;
    -h|--help) sed -n '2,6p' "$0"; exit 0 ;;
    *) echo "unknown option: $1" >&2; exit 2 ;;
  esac
done
run() { if [ "$DRY" = 1 ]; then echo "+ $*"; else eval "$@"; fi; }
[ -x "$BINARY" ] || { echo "missing $BINARY — build first" >&2; exit 1; }

echo "==> staged install: $BINARY -> $TARGET"
# 1. keep the Python reference once (never overwrite an existing backup)
if [ -f "$TARGET" ] && [ ! -f "$PY_BACKUP" ] && head -1 "$TARGET" | grep -q python; then
  run "sudo cp -p '$TARGET' '$PY_BACKUP'"
fi
# 2. stop, swap, start
run "sudo systemctl stop device-status-api.service"
run "sudo install -m 0755 '$BINARY' '$TARGET'"
run "sudo install -m 0644 '$REPO_DIR/deploy/systemd/device-status-api.service' '$UNIT'"
run "sudo systemctl daemon-reload"
run "sudo systemctl start device-status-api.service"
if [ "$DRY" = 0 ]; then
  sleep 1
  curl -fsS -m 3 http://127.0.0.1:8090/health && echo
  echo "==> installed; rollback: deploy/rollback.sh"
fi
