#!/usr/bin/env bash
# rollback.sh — restore the Python device-status-api from the backup and restart.
set -euo pipefail
TARGET=/usr/local/sbin/device-status-api
PY_BACKUP=/usr/local/sbin/device-status-api.py
[ -f "$PY_BACKUP" ] || { echo "no Python backup at $PY_BACKUP" >&2; exit 1; }
sudo systemctl stop device-status-api.service
sudo install -m 0755 "$PY_BACKUP" "$TARGET"
sudo tee /etc/systemd/system/device-status-api.service >/dev/null <<'UNIT'
# /etc/systemd/system/device-status-api.service
[Unit]
Description=Device status API (read-only JSON for widgets)
After=network.target

[Service]
Type=simple
ExecStart=/usr/bin/python3 /usr/local/sbin/device-status-api
Restart=always
RestartSec=5
User=root

[Install]
WantedBy=multi-user.target
UNIT
sudo systemctl daemon-reload
sudo systemctl start device-status-api.service
sleep 1
curl -fsS -m 3 http://127.0.0.1:8090/health && echo
echo "==> rolled back to Python"
