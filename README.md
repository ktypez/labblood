# labblood — lab host tools in Blood

Blood rewrites of the small system tools that run on the lab POCO F1
(`192.168.1.47`, postmarketOS aarch64). Each service keeps the original
behaviour and data files. The Python/bash originals were removed after the
rollback window; earlier revisions are in git history where they exist.

The dashboard **web UI stays SvelteKit** (`~/projects/dashboard`). Blood owns
the backend: `/api/stats` now comes from `dashboard-stats.service`, and the
SvelteKit route proxies to it with the old Node code as fallback.

## Services

| Package | Binary (installed) | Service | Port | Replaces |
|---|---|---|---|---|
| `device-status` | `/usr/local/sbin/device-status-api` | `device-status-api.service` | `0.0.0.0:8090` | Python `device-status-api` |
| `dashboard-stats` | `/usr/local/sbin/dashboard-stats` | `dashboard-stats.service` | `127.0.0.1:8092` | `src/routes/api/stats/+server.ts` body |
| `thermal-guard` | `/usr/local/sbin/thermal-guard` | `thermal-guard.service` | — | bash `thermal-guard` |
| `battery-watch` | `/usr/local/sbin/lab-battery-watch` | `lab-battery-watch.service` + watchdog timer | — | Python `lab-battery-watch` |
| `vitals` | `/usr/local/bin/vitals` | (shim at `~/scripts/vitals.sh`) | — | bash `vitals.sh` |
| `mem-health` | `/usr/local/bin/mem-health` | `mem-health.service` + timer | — | sh `mem-health` |
| `vaultctl-health` | `/usr/local/bin/vaultctl-health` | `vaultctl-health.service` + timer | — | sh `vaultctl-health` |
| `netmon` | `/usr/local/bin/netmon` | `netmon.timer` | — | sh `netmon.sh` |
| `slpi-off` | `/usr/local/bin/slpi-off` | `slpi-off.service` | — | bash `slpi-off.sh` |
| `lab-thermal-setup` | `/usr/local/sbin/lab-thermal-setup` | `lab-thermal.service` | — | sh `lab-thermal-setup` |
| `boot-report` | `/usr/local/bin/boot-report` | `boot-report.service` | — | bash `boot-report.sh` |

## Build

Needs clang 16+ (on the lab: `~/clang-local`) and the Blood 0.0.22 toolchain
(`~/.blood/bin/blood`):

```sh
export LD_LIBRARY_PATH=~/clang-local/usr/lib/llvm-21/lib:~/clang-local/usr/lib/aarch64-linux-gnu
export BLOOD_CC=~/clang-local/bin/clang
cd device-status    && blood build --release -o device-status
cd dashboard-stats  && blood build --release -o dashboard-stats
cd thermal-guard    && blood build --release -o thermal-guard
cd battery-watch    && blood build --release -o battery-watch
```

## Deploy

Each service has `deploy/install-*.sh` (stop, install, start, health check):

```sh
deploy/install.sh                  # device-status-api
deploy/install-dashboard-stats.sh  # dashboard-stats + dashboard restart
deploy/install-thermal-guard.sh    # thermal-guard
deploy/install-battery-watch.sh    # battery-watch + watchdog unit
```

The Python/bash backups were removed after the rollback window. To go back,
restore the previous Blood build from git and reinstall, or re-apply the
original source if kept elsewhere.

## Smoke checks

The Python/bash reference implementations were removed, so the checks now
verify the Blood services on their own:

```sh
scripts/smoke-device-status.sh    # /health, auth, JSON shape (needs the token file)
scripts/smoke-dashboard-stats.sh  # /health, /api/stats JSON shape
scripts/smoke-thermal-guard.sh    # caps for 4 temperatures + --status on a fixture tree
scripts/smoke-battery-watch.sh    # status line + watchdog no-token path (read-only)
```

## Notes

- Telegram is sent through `curl` (Blood's TLS is still pre-alpha), same as the
  bash thermal-guard.
- `battery-watch` state files under `/run/lab-battery-watch` are recreated on
  service restart by systemd's `RuntimeDirectory`, as before.
- The dashboard `/memory` and `/hermes` routes stay SvelteKit proxies; they
  already forward to the Blood `mem` service on `:3200` and to Hermes on `:9119`.
