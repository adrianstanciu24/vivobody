#!/usr/bin/env bash
# sim.sh — inspect and clean up simulators.
#
# Usage:
#   Scripts/sim.sh status   # which simulators are booted, and what they cost
#   Scripts/sim.sh down     # shut down every simulator and quit the simulator app
#   Scripts/sim.sh reset    # delete the dedicated "vivobody …" simulators; the next run recreates them
#   Scripts/sim.sh doctor   # check Xcode, tools, runtimes, leftovers, and disk

source "$(dirname "${BASH_SOURCE[0]}")/ios_env.sh"

booted_devices() {
  xcrun simctl list devices booted | grep -E '\(Booted\)' | sed 's/^ *//' || true
}

simulator_app_running() {
  pgrep -xq Simulator || pgrep -xq DeviceHub
}

simulator_process_count() {
  ps -axo comm= | grep -c -E 'CoreSimulator.*(simruntime|Runtimes)|launchd_sim' || true
}

dedicated_udids() {
  xcrun simctl list -j devices | python3 -c '
import json, sys
for devices in json.load(sys.stdin)["devices"].values():
    for device in devices:
        if device["name"].startswith("vivobody "):
            print(device["udid"])
'
}

status() {
  local booted
  booted="$(booted_devices)"
  if [[ -z "$booted" ]]; then
    echo "No simulator is booted."
  else
    echo "Booted simulators:"
    echo "$booted" | sed 's/^/  /'
    echo "Simulator processes: $(simulator_process_count)"
    if command -v simslim >/dev/null 2>&1; then
      echo "$booted" | sed -E 's/.*\(([0-9A-F-]{36})\).*/\1/' | while read -r udid; do
        simslim measure "$udid" 2>/dev/null | head -n 1 | sed 's/^/  /' || true
      done
    fi
  fi
  if simulator_app_running; then
    echo "The simulator app is open."
  fi
  if [[ -d "$LOCK_DIR" ]]; then
    echo "A build or verify run is in progress (pid $(cat "$LOCK_DIR/pid" 2>/dev/null || echo unknown))."
  fi
}

down() {
  with_timeout 120 xcrun simctl shutdown all >/dev/null 2>&1 || true
  if pgrep -xq DeviceHub; then
    osascript -e 'quit app id "com.apple.dt.Devices"' >/dev/null 2>&1 || true
  fi
  if pgrep -xq Simulator; then
    osascript -e 'quit app id "com.apple.iphonesimulator"' >/dev/null 2>&1 || true
  fi
  rm -f "$BOOT_MARKER"
  local booted
  booted="$(booted_devices)"
  if [[ -n "$booted" ]]; then
    echo "$booted" >&2
    die "these simulators did not shut down"
  fi
  echo "All simulators are shut down."
}

reset() {
  local udid
  down
  for udid in $(dedicated_udids); do
    xcrun simctl delete "$udid"
    echo "Deleted dedicated simulator $udid."
  done
  echo "The next build, verify, or run recreates the dedicated simulator."
}

doctor() {
  local failures=0 selected tool free_gb booted size

  check() { # check <ok|warn|FAIL> <message>
    printf '%-5s %s\n' "$1" "$2"
    if [[ "$1" == "FAIL" ]]; then
      failures=$((failures + 1))
    fi
  }

  selected="$(env -u DEVELOPER_DIR xcode-select -p 2>/dev/null || true)"
  check ok "$(xcodebuild -version | tr '\n' ' ')at ${DEVELOPER_DIR:-$selected}"
  if [[ -n "${DEVELOPER_DIR:-}" && "$selected" != "$DEVELOPER_DIR" ]]; then
    check ok "xcode-select points at $selected; the scripts select Xcode themselves, so no sudo is needed"
  fi

  for tool in baguette swiftformat pre-commit; do
    if command -v "$tool" >/dev/null 2>&1; then
      check ok "$tool installed"
    else
      check FAIL "$tool missing: brew install $tool"
    fi
  done
  if command -v simslim >/dev/null 2>&1; then
    check ok "simslim installed"
  else
    check warn "simslim missing, so the simulator boots about 150 unused services: brew install mobai-app/tap/simslim"
  fi

  if (resolve_device) >/dev/null 2>&1; then
    resolve_device >/dev/null
    check ok "simulator '$DEVICE_NAME' on iOS $SIMULATOR_OS ($UDID, $DEVICE_STATE)"
  else
    check FAIL "no installed iOS runtime supports '$SIMULATOR_NAME': install one in Xcode > Settings > Components"
  fi

  booted="$(booted_devices)"
  if [[ -z "$booted" ]]; then
    check ok "no simulator is booted"
  else
    check warn "booted simulators ($(simulator_process_count) processes); run Scripts/sim.sh down when nobody is using them:"
    echo "$booted" | sed 's/^/        /'
  fi
  if simulator_app_running; then
    check warn "the simulator app is open"
  fi

  if [[ -d "$LOCK_DIR" ]]; then
    if kill -0 "$(cat "$LOCK_DIR/pid" 2>/dev/null || echo 0)" 2>/dev/null; then
      check warn "a build or verify run is in progress (pid $(cat "$LOCK_DIR/pid"))"
    else
      check ok "stale run lock found; the next run clears it"
    fi
  fi

  if [[ -d "$DERIVED" ]]; then
    size="$(du -sh "$DERIVED" | cut -f1 | tr -d ' ')"
    check ok "build cache .verify/DerivedData: $size"
  else
    check ok "no build cache yet; the first build is a full build"
  fi

  free_gb="$(df -g "$ROOT" | awk 'NR==2 {print $4}')"
  if ((free_gb < 15)); then
    check warn "only ${free_gb} GB free on disk; builds and simulators fail unpredictably when it runs out"
  else
    check ok "${free_gb} GB free on disk"
  fi

  if ((failures > 0)); then
    die "$failures check(s) failed"
  fi
}

select_xcode
case "${1:-}" in
  status) status ;;
  down)   down ;;
  reset)  reset ;;
  doctor) doctor ;;
  *) die "usage: Scripts/sim.sh status | down | reset | doctor" ;;
esac
