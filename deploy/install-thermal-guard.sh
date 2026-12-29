#!/usr/bin/env bash
# install-thermal-guard.sh — staged swap of the thermal guard from bash to Blood.
# Keeps the bash reference at /usr/local/sbin/thermal-guard.bash and the unit as
# thermal-guard.service.bak-blood. Rollback: deploy/rollback-thermal-guard.sh
set -euo pipefail
REPO_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
BINARY="$REPO_DIR/thermal-guard/thermal-guard"
TARGET=/usr/local/sbin/thermal-guard
BASH_BACKUP=/usr/local/sbin/thermal-guard.bash
DRY=0
while (($#)); do
  case "$1" in
    --dry-run) DRY=1; shift ;;
    -h|--help) sed -n '2,5p' "$0"; exit 0 ;;
    *) echo "unknown option: $1" >&2; exit 2 ;;
  esac
done
run() { if [ "$DRY" = 1 ]; then echo "+ $*"; else eval "$@"; fi; }
[ -x "$BINARY" ] || { echo "missing $BINARY — build first" >&2; exit 1; }

# keep the bash reference once
if [ -f "$TARGET" ] && [ ! -f "$BASH_BACKUP" ]; then
  run "sudo cp -p '$TARGET' '$BASH_BACKUP'"
fi
echo "==> pre-check: Blood --status on live /sys"
if [ "$DRY" = 0 ]; then
  "$BINARY" --status >/dev/null || { echo "Blood --status failed; aborting" >&2; exit 1; }
fi
echo "==> swap"
run "sudo systemctl stop thermal-guard.service"
run "sudo install -m 0755 '$BINARY' '$TARGET'"
run "sudo systemctl start thermal-guard.service"
if [ "$DRY" = 0 ]; then
  sleep 2
  systemctl is-active thermal-guard.service
  systemctl show thermal-guard.service -p ExecStart --no-pager | head -1
  echo "==> installed; rollback: deploy/rollback-thermal-guard.sh"
fi
