#!/usr/bin/env bash
# install-small-tools.sh — install the Blood small host tools:
#   vitals, mem-health, vaultctl-health, mem-git-sync
set -euo pipefail
REPO_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
DRY=0
while (($#)); do case "$1" in --dry-run) DRY=1; shift ;; *) echo "unknown option $1" >&2; exit 2 ;; esac; done
run() { if [ "$DRY" = 1 ]; then echo "+ $*"; else eval "$@"; fi; }
for p in vitals mem-health vaultctl-health mem-git-sync; do
  [ -x "$REPO_DIR/$p/$p" ] || { echo "missing $REPO_DIR/$p/$p — build first" >&2; exit 1; }
done
echo "==> install vitals"
run "sudo install -m 0755 '$REPO_DIR/vitals/vitals' /usr/local/bin/vitals"
if [ -f /home/admin/scripts/vitals.sh ]; then
  run "sudo cp -p /home/admin/scripts/vitals.sh /home/admin/scripts/vitals.sh.orig"
fi
cat > /tmp/vitals-shim.sh <<'SH'
#!/bin/sh
# vitals — Blood binary (see ~/projects/labblood/vitals)
exec /usr/local/bin/vitals "$@"
SH
run "sudo install -m 0755 /tmp/vitals-shim.sh /home/admin/scripts/vitals.sh"
echo "==> install mem-health / vaultctl-health / mem-git-sync"
run "sudo install -m 0755 '$REPO_DIR/mem-health/mem-health' /usr/local/bin/mem-health"
run "sudo install -m 0755 '$REPO_DIR/vaultctl-health/vaultctl-health' /usr/local/bin/vaultctl-health"
run "sudo install -m 0755 '$REPO_DIR/mem-git-sync/mem-git-sync' /usr/local/bin/mem-git-sync"
if [ "$DRY" = 0 ]; then
  /usr/local/bin/vitals | head -2
  /usr/local/bin/mem-health; echo "mem-health rc=$?"
  /usr/local/bin/vaultctl-health; echo "vaultctl-health rc=$?"
fi
