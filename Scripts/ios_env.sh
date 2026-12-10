#!/usr/bin/env bash
# ios_env.sh — shared setup for build.sh, verify.sh, run.sh, and sim.sh.
# Source it; it is not an entry point.
#
# Every script builds into one cache (.verify/DerivedData) for one dedicated
# simulator ("vivobody <device type>"), so builds stay incremental and the
# simulators a person uses from Xcode are never touched.

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

SCHEME="vivobody"
BUNDLE_ID="astanciu.vivobody.app"
OUT_DIR="$ROOT/.verify"
DERIVED="$OUT_DIR/DerivedData"
APP_PATH="$DERIVED/Build/Products/Debug-iphonesimulator/${SCHEME}.app"
BUILD_LOG="$OUT_DIR/build.log"
STATE_DIR="$OUT_DIR/state"
LOCK_DIR="$STATE_DIR/lock"
BOOT_MARKER="$STATE_DIR/booted-by-script"
SLIM_PROFILE="$ROOT/Scripts/simslim-profile.json"

SIMULATOR_NAME="${SIMULATOR_NAME:-iPhone 18 Pro}"
SIMULATOR_OS="${SIMULATOR_OS:-}"
DEVICE_NAME="vivobody $SIMULATOR_NAME"
BUILD_TIMEOUT="${BUILD_TIMEOUT:-900}"
LOCK_WAIT="${LOCK_WAIT:-600}"

RUNTIME_ID=""
DEVICE_TYPE=""
UDID=""
DEVICE_STATE=""
LOCK_HELD=0
BOOTED_BY_SCRIPT=0

mkdir -p "$STATE_DIR"

note() { echo "▸ $*"; }

die() {
  echo "error: $*" >&2
  exit 1
}

# macOS ships no `timeout`. Ends a hung tool after the limit and exits 142.
with_timeout() {
  local seconds="$1"
  shift
  perl -e '
    my $seconds = shift;
    my $pid = fork;
    die "fork failed: $!\n" unless defined $pid;
    if (!$pid) { exec { $ARGV[0] } @ARGV or die "exec failed: $!\n" }
    $SIG{ALRM} = sub { kill "TERM", $pid; sleep 2; kill "KILL", $pid; exit 142 };
    $SIG{TERM} = $SIG{INT} = $SIG{HUP} = sub { kill "TERM", $pid; exit 143 };
    alarm $seconds;
    waitpid $pid, 0;
    exit($? & 127 ? 128 + ($? & 127) : $? >> 8);
  ' "$seconds" "$@"
}

# `xcode-select` may point at the Command Line Tools, where xcodebuild and
# simctl do not exist. Changing it needs sudo; DEVELOPER_DIR does not.
select_xcode() {
  if [[ -n "${DEVELOPER_DIR:-}" ]]; then
    return 0
  fi
  local selected candidate
  selected="$(xcode-select -p 2>/dev/null || true)"
  if [[ "$selected" == *.app/Contents/Developer && -x "$selected/usr/bin/xcodebuild" ]]; then
    return 0
  fi
  for candidate in /Applications/Xcode.app /Applications/Xcode*.app "$HOME"/Applications/Xcode*.app; do
    if [[ -x "$candidate/Contents/Developer/usr/bin/xcodebuild" ]]; then
      export DEVELOPER_DIR="$candidate/Contents/Developer"
      return 0
    fi
  done
  die "Xcode is not installed in /Applications. Install it, or set DEVELOPER_DIR to its Contents/Developer."
}

# One run at a time: two builds corrupt the shared cache, and two scenario
# runs fight over the same simulator.
acquire_lock() {
  local waited=0 owner
  while ! mkdir "$LOCK_DIR" 2>/dev/null; do
    owner="$(cat "$LOCK_DIR/pid" 2>/dev/null || true)"
    if [[ -z "$owner" ]]; then
      # The holder may be between mkdir and writing its pid.
      sleep 1
      owner="$(cat "$LOCK_DIR/pid" 2>/dev/null || true)"
    fi
    if [[ -z "$owner" ]] || ! kill -0 "$owner" 2>/dev/null; then
      rm -rf "$LOCK_DIR"
      continue
    fi
    if ((waited == 0)); then
      note "Waiting for another build or verify run (pid $owner) to finish..."
    fi
    if ((waited >= LOCK_WAIT)); then
      die "pid $owner still holds $LOCK_DIR after ${LOCK_WAIT}s. Do not start a second run; wait for it or stop it."
    fi
    sleep 2
    waited=$((waited + 2))
  done
  echo "$$" >"$LOCK_DIR/pid"
  LOCK_HELD=1
}

release_lock() {
  if [[ "$LOCK_HELD" == 1 ]]; then
    rm -rf "$LOCK_DIR"
    LOCK_HELD=0
  fi
}

shutdown_simulator() {
  with_timeout 60 xcrun simctl shutdown "$1" >/dev/null 2>&1 || true
  rm -f "$BOOT_MARKER"
}

# A run that was killed outright never reached finish(). Call this while
# holding the lock, when no live run can own the marker.
reap_orphaned_simulator() {
  if [[ -f "$BOOT_MARKER" ]]; then
    shutdown_simulator "$(cat "$BOOT_MARKER")"
  fi
}

finish() {
  local status=$?
  trap - EXIT
  if [[ "$BOOTED_BY_SCRIPT" == 1 ]]; then
    shutdown_simulator "$UDID"
    note "Simulator shut down"
  fi
  release_lock
  exit "$status"
}

# Signals exit through the EXIT trap so the simulator never outlives the run.
install_exit_traps() {
  trap finish EXIT
  trap 'exit 130' INT
  trap 'exit 143' TERM
  trap 'exit 129' HUP
}

# Sets RUNTIME_ID, SIMULATOR_OS, DEVICE_TYPE, UDID, and DEVICE_STATE, creating
# the dedicated device on the newest runtime that supports SIMULATOR_NAME.
resolve_device() {
  local fields
  if ! fields="$(with_timeout 60 xcrun simctl list -j 2>/dev/null \
    | SIMULATOR_NAME="$SIMULATOR_NAME" SIMULATOR_OS="$SIMULATOR_OS" DEVICE_NAME="$DEVICE_NAME" python3 -c '
import json, os, sys
data = json.load(sys.stdin)
type_name, wanted_os, device_name = (os.environ[key] for key in ("SIMULATOR_NAME", "SIMULATOR_OS", "DEVICE_NAME"))
runtimes = [r for r in data["runtimes"]
            if r.get("isAvailable") and ".SimRuntime.iOS-" in r["identifier"]
            and (not wanted_os or r["version"] == wanted_os)
            and any(t["name"] == type_name for t in r.get("supportedDeviceTypes", []))]
if not runtimes:
    sys.exit(3)
runtime = max(runtimes, key=lambda r: [int(p) for p in r["version"].split(".")])
device_type = next(t["identifier"] for t in runtime["supportedDeviceTypes"] if t["name"] == type_name)
device = next((d for d in data["devices"].get(runtime["identifier"], [])
               if d["name"] == device_name and d.get("isAvailable", True)), None)
print("|".join([runtime["identifier"], runtime["version"], device_type,
                device["udid"] if device else "", device["state"] if device else ""]))
')"; then
    die "no installed iOS ${SIMULATOR_OS:+$SIMULATOR_OS }runtime supports '$SIMULATOR_NAME' (or CoreSimulator did not answer). Run Scripts/sim.sh doctor."
  fi
  IFS='|' read -r RUNTIME_ID SIMULATOR_OS DEVICE_TYPE UDID DEVICE_STATE <<<"$fields"
  if [[ -z "$UDID" ]]; then
    note "Creating simulator '$DEVICE_NAME' on iOS $SIMULATOR_OS..."
    UDID="$(with_timeout 120 xcrun simctl create "$DEVICE_NAME" "$DEVICE_TYPE" "$RUNTIME_ID")"
    DEVICE_STATE="Shutdown"
  fi
}

# Boots headless; no simulator window is opened. A simulator this function
# boots is shut down again by finish(); one that was already booted is left
# as it was found.
boot_simulator() {
  if [[ "$DEVICE_STATE" == "Booted" ]]; then
    note "Using the already booted $DEVICE_NAME"
    return 0
  fi
  note "Booting $DEVICE_NAME headless..."
  if [[ "${LEAVE_BOOTED:-0}" != 1 ]]; then
    echo "$UDID" >"$BOOT_MARKER"
    BOOTED_BY_SCRIPT=1
  fi
  # `simslim on` applies the profile to a device that lacks it, then boots it;
  # on a device that is already slim it only boots.
  if command -v simslim >/dev/null 2>&1; then
    if ! with_timeout 600 simslim on "$UDID" --profile "$SLIM_PROFILE" >"$OUT_DIR/simslim.log" 2>&1; then
      echo "warning: simslim failed (see .verify/simslim.log); booting the stock simulator" >&2
    fi
  else
    echo "warning: simslim is not installed, so the simulator boots about 150 unused services." >&2
    echo "         Install it with: brew install mobai-app/tap/simslim" >&2
  fi
  with_timeout 180 xcrun simctl bootstatus "$UDID" -b >/dev/null \
    || die "$DEVICE_NAME did not finish booting. Run Scripts/sim.sh reset, then retry."
}

# The simulator window is Device Hub from Xcode 27 on, and Simulator.app before.
open_simulator_app() {
  local developer app
  developer="$(xcode-select -p)"
  for app in "${developer%/Developer}/Applications/DeviceHub.app" "$developer/Applications/Simulator.app"; do
    if [[ -d "$app" ]]; then
      open "$app"
      return 0
    fi
  done
  echo "warning: Xcode has no simulator app; the simulator is booted without a window" >&2
}

# Prints each distinct diagnostic of one kind (error or warning) once, with
# repository-relative paths, capped so a broken build cannot flood the caller.
print_build_diagnostics() {
  local kind="$1" limit="$2" lines total
  # Lines that start with whitespace or a bar are the compiler's source excerpt.
  lines="$(grep -E "^[^[:space:]|].*(^|[^[:alnum:]])${kind}: |^${kind}: " "$BUILD_LOG" \
    | grep -v 'AppIntents.framework dependency' \
    | sed "s|$ROOT/||g" | awk '!seen[$0]++' || true)"
  if [[ -z "$lines" ]]; then
    return 1
  fi
  total="$(printf '%s\n' "$lines" | wc -l | tr -d ' ')"
  printf '%s\n' "$lines" | head -n "$limit"
  if ((total > limit)); then
    echo "… $((total - limit)) more ${kind}s in ${BUILD_LOG#"$ROOT"/}"
  fi
}

# Incremental Debug build for the dedicated simulator. The full xcodebuild
# output goes to .verify/build.log; only diagnostics are printed.
build_app() {
  local started=$SECONDS status=0
  if [[ "${CLEAN_BUILD:-0}" == 1 ]]; then
    note "Removing the build cache..."
    rm -rf "$DERIVED"
  fi
  note "Building $SCHEME..."
  with_timeout "$BUILD_TIMEOUT" xcodebuild \
    -project vivobody.xcodeproj \
    -scheme "$SCHEME" \
    -configuration Debug \
    -destination "id=$UDID" \
    -derivedDataPath "$DERIVED" \
    build >"$BUILD_LOG" 2>&1 || status=$?

  if ((status == 142)); then
    echo "error: build timed out after ${BUILD_TIMEOUT}s; full log: ${BUILD_LOG#"$ROOT"/}" >&2
    return 1
  fi
  if ((status != 0)); then
    if ! print_build_diagnostics error 40; then
      tail -n 15 "$BUILD_LOG"
    fi
    echo "error: build failed after $((SECONDS - started))s; full log: ${BUILD_LOG#"$ROOT"/}" >&2
    return 1
  fi
  print_build_diagnostics warning 15 || true
  if [[ ! -d "$APP_PATH" ]]; then
    echo "error: build artifact not found at $APP_PATH" >&2
    return 1
  fi
  note "Build succeeded in $((SECONDS - started))s"
}
