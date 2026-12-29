# AGENTS.md — labblood

Blood workspace (`workspace.blood`): four lab-host tools, each a package.

- `device-status/` — `/status` + `/health` JSON for Android widgets, port 8090.
- `dashboard-stats/` — `/api/stats` for the SvelteKit dashboard, port 8092.
- `thermal-guard/` — CPU frequency cap daemon with hysteresis, `--alert`.
- `battery-watch/` — battery charge control + Telegram alerts, `daemon|watchdog|status`.

Build with clang 16+ (`BLOOD_CC`, `LD_LIBRARY_PATH`); `blood check` / `blood test`
from the package directory. Install and rollback scripts live in `deploy/`,
parity scripts in `scripts/`. Keep the Python/bash backups on the host until a
rollback window has passed. See README.md for the service table.
