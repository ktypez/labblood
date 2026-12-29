#!/usr/bin/env bash
# Smoke check for the Blood thermal-guard on a fixture sysfs tree (never touches live /sys).
set -euo pipefail
REPO_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
BIN="$REPO_DIR/thermal-guard/thermal-guard"
[ -x "$BIN" ] || { echo "missing $BIN — build first" >&2; exit 1; }
WORK="$(mktemp -d)"; trap 'rm -rf "$WORK"' EXIT
mk_fixture() {
  local root=$1 temp=$2
  mkdir -p "$root/class/thermal/thermal_zone0" "$root/class/thermal/thermal_zone1" \
           "$root/devices/system/cpu/cpufreq/policy0" "$root/devices/system/cpu/cpufreq/policy4"
  echo "cpu0-thermal" > "$root/class/thermal/thermal_zone0/type"; echo "$temp" > "$root/class/thermal/thermal_zone0/temp"
  echo "gpu-top-thermal" > "$root/class/thermal/thermal_zone1/type"; echo "$temp" > "$root/class/thermal/thermal_zone1/temp"
  echo 1500000 > "$root/devices/system/cpu/cpufreq/policy0/cpuinfo_max_freq"
  echo "1420800 1324800 1132800 979200 691200" > "$root/devices/system/cpu/cpufreq/policy0/scaling_available_frequencies"
  echo 1420800 > "$root/devices/system/cpu/cpufreq/policy0/scaling_max_freq"
  echo 1420800 > "$root/devices/system/cpu/cpufreq/policy0/scaling_cur_freq"
  echo ondemand > "$root/devices/system/cpu/cpufreq/policy0/scaling_governor"
  echo 2000000 > "$root/devices/system/cpu/cpufreq/policy4/cpuinfo_max_freq"
  echo "1612800 1459200 1286400 1056000 883200" > "$root/devices/system/cpu/cpufreq/policy4/scaling_available_frequencies"
  echo 1612800 > "$root/devices/system/cpu/cpufreq/policy4/scaling_max_freq"
  echo 1612800 > "$root/devices/system/cpu/cpufreq/policy4/scaling_cur_freq"
  echo ondemand > "$root/devices/system/cpu/cpufreq/policy4/scaling_governor"
}
pass() { printf '  ok   %s\n' "$*"; }
fail() { printf '  FAIL %s\n' "$*"; exit 1; }
echo "==> smoke thermal-guard"
for temp in 50000 70000 80000 85000; do
  A="$WORK/a$temp"; mk_fixture "$A" "$temp"
  "$BIN" --once --root "$A" --log "" >/dev/null 2>&1 || fail "--once temp=$temp"
  [ -f "$A/devices/system/cpu/cpufreq/policy0/scaling_max_freq" ] || fail "no cap written temp=$temp"
  pass "temp=$temp capped"
done
A="$WORK/st"; mk_fixture "$A" 70000
"$BIN" --status --root "$A" 2>&1 | grep -qE '^tier=[0-3]\(' && pass "--status verdict" || fail "--status verdict"
echo "==> smoke OK"
