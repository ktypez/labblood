#!/usr/bin/env bash
# rollback-thermal-guard.sh — restore the bash thermal guard and restart.
set -euo pipefail
TARGET=/usr/local/sbin/thermal-guard
BASH_BACKUP=/usr/local/sbin/thermal-guard.bash
[ -f "$BASH_BACKUP" ] || { echo "no bash backup at $BASH_BACKUP" >&2; exit 1; }
sudo systemctl stop thermal-guard.service
sudo install -m 0755 "$BASH_BACKUP" "$TARGET"
sudo systemctl start thermal-guard.service
sleep 2
systemctl is-active thermal-guard.service
echo "==> rolled back to bash thermal-guard"
