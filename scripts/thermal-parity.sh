#!/usr/bin/env bash
# Parity check for thermal-guard: run the bash reference and the Blood port on
# the same fixture sysfs tree (--root), compare --status output and the caps
# written by --once. Uses a throwaway fixture; the live /sys is never touched.
set -euo pipefail
REPO_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
BLOOD="$REPO_DIR/thermal-guard/thermal-guard"
BASH_REF=/usr/local/sbin/thermal-guard.bash
[ -f "$BASH_REF" ] || BASH_REF=/usr/local/sbin/thermal-guard
[ -x "$BLOOD" ] || { echo "missing $BLOOD — build first" >&2; exit 1; }
[ -f "$BASH_REF" ] || { echo "missing reference $BASH_REF" >&2; exit 1; }

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

mk_fixture() {
  local root=$1
  mkdir -p "$root/class/thermal" "$root/devices/system/cpu/cpufreq/policy0" "$root/devices/system/cpu/cpufreq/policy4"
  # monitored zones
  mkdir -p "$root/class/thermal/thermal_zone0" "$root/class/thermal/thermal_zone1" "$root/class/thermal/thermal_zone2" "$root/class/thermal/thermal_zone3"
  echo "cpu0-thermal" > "$root/class/thermal/thermal_zone0/type"; echo "$2" > "$root/class/thermal/thermal_zone0/temp"
  echo "cpu4-thermal" > "$root/class/thermal/thermal_zone1/type"; echo "$2" > "$root/class/thermal/thermal_zone1/temp"
  echo "gpu-top-thermal" > "$root/class/thermal/thermal_zone2/type"; echo "$2" > "$root/class/thermal/thermal_zone2/temp"
  echo "aoss0-thermal" > "$root/class/thermal/thermal_zone3/type"; echo "99999" > "$root/class/thermal/thermal_zone3/temp"
  # policies: little max 1500000, big max 2000000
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

# temp (millidegrees) -> expected tier via the bash reference; compare caps both write.
for temp in 50000 70000 77000 80000 85000; do
  A="$WORK/a$temp"; B="$WORK/b$temp"
  mk_fixture "$A" "$temp"; mk_fixture "$B" "$temp"
  bash "$BASH_REF" --once --root "$A" --log "" >/dev/null 2>&1 || fail "bash --once temp=$temp"
  "$BLOOD" --once --root "$B" --log "" >/dev/null 2>&1 || fail "blood --once temp=$temp"
  for pol in policy0 policy4; do
    fa="$A/devices/system/cpu/cpufreq/$pol/scaling_max_freq"
    fb="$B/devices/system/cpu/cpufreq/$pol/scaling_max_freq"
    [ "$(cat "$fa")" = "$(cat "$fb")" ] || fail "temp=$temp $pol cap differs: bash=$(cat "$fa") blood=$(cat "$fb")"
  done
  pass "temp=$temp caps match"
done

# status output: tier and hottest should match (temperatures are equal in both fixtures)
A="$WORK/sa"; B="$WORK/sb"
mk_fixture "$A" 70000; mk_fixture "$B" 70000
ba="$(bash "$BASH_REF" --status --root "$A" 2>&1 | grep -E '^tier=')"
bb="$("$BLOOD" --status --root "$B" 2>&1 | grep -E '^tier=')"
[ "$ba" = "$bb" ] && pass "status verdict matches ($ba)" || fail "status differs: bash=$ba blood=$bb"
echo "==> thermal parity OK"
