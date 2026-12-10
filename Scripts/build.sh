#!/usr/bin/env bash
# build.sh — incremental build of vivobody for the simulator. No simulator is
# booted. Prints errors and warnings only; the full log is .verify/build.log.
#
# Usage:
#   Scripts/build.sh                # incremental build
#   CLEAN_BUILD=1 Scripts/build.sh  # discard the build cache first
#
# Use this instead of calling xcodebuild directly. It shares one cache with
# verify.sh and run.sh, builds one architecture, and keeps output short.

source "$(dirname "${BASH_SOURCE[0]}")/ios_env.sh"

select_xcode
install_exit_traps
acquire_lock
reap_orphaned_simulator
resolve_device
build_app
