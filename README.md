# labblood — lab host tools in Blood

Blood rewrites of the small system tools that run on the lab POCO F1
(`192.168.1.47`, postmarketOS aarch64). Each service keeps the original
behaviour and data files so the Python/bash version remains a rollback.

The dashboard **web UI stays SvelteKit** (`~/projects/dashboard`). Blood owns
the backend: `/api/stats` now comes from `dashboard-stats.service`, and the
SvelteKit route proxies to it with the old Node code as fallback.

## Services

| Package | Binary (installed) | Service | Port | Replaces |
|---|---|---|---|---|
| `device-status` | `/usr/local/sbin/device-status-api` | `device-status-api.service` | `0.0.0.0:8090` | `/usr/local/sbin/device-status-api.py` |
| `dashboard-stats` | `/usr/local/sbin/dashboard-stats` | `dashboard-stats.service` | `127.0.0.1:8092` | `src/routes/api/stats/+server.ts` body |
| `thermal-guard` | `/usr/local/sbin/thermal-guard` | `thermal-guard.service` | — | `/usr/local/sbin/thermal-guard.bash` |
| `battery-watch` | `/usr/local/sbin/lab-battery-watch` | `lab-battery-watch.service` + watchdog timer | — | `/usr/local/sbin/lab-battery-watch.py` |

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

## Deploy / rollback

Each service has `deploy/install-*.sh` (staged: keep the old file as a backup,
stop, install, start, health check) and `deploy/rollback-*.sh`:

```sh
deploy/install.sh                  # device-status-api (rollback: deploy/rollback.sh)
deploy/install-dashboard-stats.sh  # dashboard-stats + dashboard restart
deploy/install-thermal-guard.sh    # thermal-guard (rollback: deploy/rollback-thermal-guard.sh)
deploy/install-battery-watch.sh    # battery-watch + watchdog unit (rollback: deploy/rollback-battery-watch.sh)
```

Backups kept on the host: `device-status-api.py`, `thermal-guard.bash`,
`lab-battery-watch.py`, `lab-battery-watch.service.bak-blood`,
`lab-battery-watchdog.service.bak-blood`.

## Parity checks

```sh
scripts/parity.sh           # device-status: health, auth, JSON key set (needs the token file)
scripts/thermal-parity.sh   # thermal-guard: caps for 5 temperatures + status verdict on a fixture tree
scripts/battery-parity.sh   # battery-watch: status + watchdog no-token path (read-only)
```

## Notes

- Telegram is sent through `curl` (Blood's TLS is still pre-alpha), same as the
  bash thermal-guard.
- `battery-watch` state files under `/run/lab-battery-watch` are recreated on
  service restart by systemd's `RuntimeDirectory`, as before.
- The dashboard `/memory` and `/hermes` routes stay SvelteKit proxies; they
  already forward to the Blood `mem` service on `:3200` and to Hermes on `:9119`.
