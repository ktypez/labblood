#!/usr/bin/env bash
# install-battery-watch.sh — staged swap of lab-battery-watch from Python to Blood.
# Keeps the Python reference at /usr/local/sbin/lab-battery-watch.py; the unit
# command changes from `python3 -u <script> daemon` to `<binary> daemon`.
# Rollback: deploy/rollback-battery-watch.sh
set -euo pipefail
REPO_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
BINARY="$REPO_DIR/battery-watch/battery-watch"
TARGET=/usr/local/sbin/lab-battery-watch
PY_BACKUP=/usr/local/sbin/lab-battery-watch.py
UNIT=/etc/systemd/system/lab-battery-watch.service
DRY=0
while (($#)); do
  case "$1" in
    --dry-run) DRY=1; shift ;;
    -h|--help) sed -n '2,6p' "$0"; exit 0 ;;
    *) echo "unknown option: $1" >&2; exit 2 ;;
  esac
done
run() { if [ "$DRY" = 1 ]; then echo "+ $*"; else eval "$@"; fi; }
[ -x "$BINARY" ] || { echo "missing $BINARY — build first" >&2; exit 1; }
if [ -f "$TARGET" ] && [ ! -f "$PY_BACKUP" ] && head -1 "$TARGET" | grep -q python; then
  run "sudo cp -p '$TARGET' '$PY_BACKUP'"
fi
# keep the original unit for rollback
[ -f "${UNIT}.bak-blood" ] || run "sudo cp -p '$UNIT' '${UNIT}.bak-blood'"
# the watchdog unit also runs the script through python3; point it at the binary
WUNIT=/etc/systemd/system/lab-battery-watchdog.service
[ -f "${WUNIT}.bak-blood" ] || run "sudo cp -p '$WUNIT' '${WUNIT}.bak-blood'"
echo "==> swap"
run "sudo systemctl stop lab-battery-watch.service"
run "sudo install -m 0755 '$BINARY' '$TARGET'"
run "sudo sed -i 's|^ExecStart=/usr/bin/python3 -u /usr/local/sbin/lab-battery-watch daemon|ExecStart=/usr/local/sbin/lab-battery-watch daemon|' '$UNIT'"
run "sudo sed -i 's|^ExecStart=/usr/bin/python3 /usr/local/sbin/lab-battery-watch watchdog|ExecStart=/usr/local/sbin/lab-battery-watch watchdog|' '$WUNIT'"
run "sudo systemctl daemon-reload"
run "sudo systemctl start lab-battery-watch.service"
if [ "$DRY" = 0 ]; then
  sleep 2
  systemctl is-active lab-battery-watch.service
  systemctl show lab-battery-watch.service -p ExecStart --no-pager | head -1
  "$TARGET" status || true
  echo "==> installed; rollback: deploy/rollback-battery-watch.sh"
fi
