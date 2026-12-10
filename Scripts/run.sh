#!/usr/bin/env bash
# run.sh — for a person: build vivobody, then install and launch it in a
# visible simulator window. Agents use verify.sh, which stays headless and
# shuts the simulator down.
#
# Usage:
#   Scripts/run.sh                         # launch with the simulator's saved app data
#   Scripts/run.sh --pro --ui-test-reset   # pass launch arguments to the app
#
# The simulator stays open so you can use the app. Quit the simulator app or
# run Scripts/sim.sh down when you are done.

source "$(dirname "${BASH_SOURCE[0]}")/ios_env.sh"

select_xcode
install_exit_traps
acquire_lock
reap_orphaned_simulator
resolve_device
build_app

LEAVE_BOOTED=1 boot_simulator
xcrun simctl terminate "$UDID" "$BUNDLE_ID" >/dev/null 2>&1 || true
with_timeout 180 xcrun simctl install "$UDID" "$APP_PATH"
open_simulator_app
xcrun simctl launch "$UDID" "$BUNDLE_ID" "$@" >/dev/null
note "Vivobody is running. Select '$DEVICE_NAME' in the simulator app's sidebar to see it."
note "Quit the simulator app or run Scripts/sim.sh down when you are done."
