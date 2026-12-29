#!/usr/bin/env bash
# rollback-battery-watch.sh — restore the Python battery watch and its unit.
set -euo pipefail
TARGET=/usr/local/sbin/lab-battery-watch
PY_BACKUP=/usr/local/sbin/lab-battery-watch.py
UNIT=/etc/systemd/system/lab-battery-watch.service
[ -f "$PY_BACKUP" ] || { echo "no Python backup at $PY_BACKUP" >&2; exit 1; }
sudo systemctl stop lab-battery-watch.service
sudo install -m 0755 "$PY_BACKUP" "$TARGET"
if [ -f "${UNIT}.bak-blood" ]; then sudo cp -p "${UNIT}.bak-blood" "$UNIT"; fi
if [ -f "/etc/systemd/system/lab-battery-watchdog.service.bak-blood" ]; then
  sudo cp -p "/etc/systemd/system/lab-battery-watchdog.service.bak-blood" "/etc/systemd/system/lab-battery-watchdog.service"
fi
sudo systemctl daemon-reload
sudo systemctl start lab-battery-watch.service
sleep 2
systemctl is-active lab-battery-watch.service
echo "==> rolled back to Python lab-battery-watch"
