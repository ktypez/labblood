#!/usr/bin/env bash
# install-dashboard-stats.sh — install the Blood /api/stats service and restart the dashboard.
# The SvelteKit route proxies to http://127.0.0.1:8092/api/stats and keeps the old
# Node implementation as fallback, so a Blood outage does not blank the dashboard.
set -euo pipefail
REPO_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
BINARY="$REPO_DIR/dashboard-stats/dashboard-stats"
TARGET=/usr/local/sbin/dashboard-stats
UNIT=/etc/systemd/system/dashboard-stats.service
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
echo "==> install dashboard-stats"
run "sudo install -m 0755 '$BINARY' '$TARGET'"
run "sudo install -m 0644 '$REPO_DIR/deploy/systemd/dashboard-stats.service' '$UNIT'"
run "sudo systemctl daemon-reload"
run "sudo systemctl enable --now dashboard-stats.service"
if [ "$DRY" = 0 ]; then
  sleep 1
  curl -fsS -m 3 http://127.0.0.1:8092/health && echo
  echo "==> restarting dashboard to pick up the proxy route"
  run "sudo systemctl restart dashboard.service"
  sleep 2
  curl -fsS -m 5 http://127.0.0.1/api/stats | head -c 120 && echo
fi
