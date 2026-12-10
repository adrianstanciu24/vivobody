#!/usr/bin/env bash
# verify.sh — build vivobody, boot the dedicated simulator headless, run UI
# checks, and shut the simulator down again. No simulator window is opened;
# Baguette is the UI boundary. Output lands in .verify/.
#
# Usage:
#   Scripts/verify.sh today-actions            # run one scenario
#   Scripts/verify.sh today-actions me-showcase  # several scenarios, one build and one boot
#   SCENARIO=today-actions Scripts/verify.sh   # same as the first form
#   Scripts/verify.sh                          # build, launch, and capture Today
#   TAB=library Scripts/verify.sh              # launch directly into a tab and capture it
#   LAUNCH_ARGS='--static-body' TAB=today Scripts/verify.sh
#   RESET_STATE=0 Scripts/verify.sh            # preserve the simulator's app data
#   CAPTURE_ONLY=1 Scripts/verify.sh           # capture the app Scripts/run.sh left running, without rebuilding
#   VERBOSE=1 Scripts/verify.sh today-actions  # print every scenario action
#   CLEAN_BUILD=1 Scripts/verify.sh            # discard the build cache before building
#   SIMULATOR_NAME='iPhone Duo' Scripts/verify.sh duo-today-split
#   SIMULATOR_OS=27.2 Scripts/verify.sh        # default: newest runtime that supports SIMULATOR_NAME
#
# The simulator is shut down on exit unless it was already booted when the
# script started. Runs are serialized: a second run waits for the first.
#
# Requires: Xcode with an iOS simulator runtime, baguette (brew install
# baguette). simslim (brew install mobai-app/tap/simslim) is optional and cuts
# the simulator's memory and boot load.

source "$(dirname "${BASH_SOURCE[0]}")/ios_env.sh"

TAB="${TAB:-}"
CAPTURE_ONLY="${CAPTURE_ONLY:-0}"
RESET_STATE="${RESET_STATE:-1}"
READY_TIMEOUT="${READY_TIMEOUT:-15}"
VERBOSE="${VERBOSE:-0}"

SCENARIOS=()
read -r -a SCENARIOS <<<"${SCENARIO:-}"
if (($# > 0)); then
  SCENARIOS+=("$@")
fi
SCENARIO_COUNT=${#SCENARIOS[@]}

if ((SCENARIO_COUNT > 0)); then
  if [[ "$CAPTURE_ONLY" == "1" ]]; then
    die "a scenario cannot be combined with CAPTURE_ONLY=1"
  fi
  for name in "${SCENARIOS[@]}"; do
    if [[ ! -f "Scripts/verify_scenarios/$name.json" ]]; then
      die "unknown scenario '$name'. Scenarios are listed in Scripts/verify_scenarios/index.md."
    fi
  done
fi

case "$TAB" in
  "")       EXPECTED_LABEL="Tab Bar" ;;
  today)    EXPECTED_LABEL="Today"   ;;
  history)  EXPECTED_LABEL="History" ;;
  library)  EXPECTED_LABEL="Library" ;;
  insights) EXPECTED_LABEL="Insights";;
  me)       EXPECTED_LABEL="Me"      ;;
  *) die "unknown TAB '$TAB' (today | history | library | insights | me)" ;;
esac

if ! command -v baguette >/dev/null 2>&1; then
  die "baguette CLI not found. Install via: brew install baguette"
fi

STARTED=$SECONDS
select_xcode
install_exit_traps
acquire_lock
reap_orphaned_simulator
resolve_device

if [[ "$CAPTURE_ONLY" != "1" ]]; then
  build_app
fi

boot_simulator

if [[ "$CAPTURE_ONLY" != "1" ]]; then
  # A simulator this run just booted has no app running, and asking it to
  # terminate one costs about four seconds.
  if [[ "$BOOTED_BY_SCRIPT" != 1 ]]; then
    xcrun simctl terminate "$UDID" "$BUNDLE_ID" >/dev/null 2>&1 || true
  fi
  with_timeout 180 xcrun simctl install "$UDID" "$APP_PATH" \
    || die "could not install the app. Run Scripts/sim.sh reset, then retry."

  if ((SCENARIO_COUNT > 0)); then
    RUNNER_FLAGS=(--quiet)
    if [[ "$VERBOSE" == "1" ]]; then
      RUNNER_FLAGS=()
    fi
    FAILED=0
    for name in "${SCENARIOS[@]}"; do
      if ! python3 Scripts/verify_scenario.py \
        --scenario "$name" \
        --udid "$UDID" \
        --bundle-id "$BUNDLE_ID" \
        --output-dir "$OUT_DIR/scenarios/$name" \
        --timeout "$READY_TIMEOUT" \
        ${RUNNER_FLAGS[@]+"${RUNNER_FLAGS[@]}"}; then
        FAILED=$((FAILED + 1))
      fi
    done
    echo "$((SCENARIO_COUNT - FAILED)) passed, $FAILED failed in $((SECONDS - STARTED))s. Evidence: .verify/scenarios/<name>/"
    if ((FAILED > 0)); then
      exit 1
    fi
    exit 0
  fi

  note "Launching $BUNDLE_ID..."
  APP_ARGS=()
  if [[ "$RESET_STATE" == "1" ]]; then
    APP_ARGS+=(--ui-test-reset)
  fi
  if [[ -n "$TAB" ]]; then
    APP_ARGS+=(--verify-tab "$TAB")
  fi
  if [[ -n "${LAUNCH_ARGS:-}" ]]; then
    read -r -a EXTRA_ARGS <<<"$LAUNCH_ARGS"
    APP_ARGS+=("${EXTRA_ARGS[@]}")
  fi
  xcrun simctl launch "$UDID" "$BUNDLE_ID" ${APP_ARGS[@]+"${APP_ARGS[@]}"} >/dev/null
else
  PROBE_TREE="$OUT_DIR/probe-ui.json"
  if ! with_timeout 30 baguette describe-ui --udid "$UDID" --output "$PROBE_TREE" >/dev/null 2>&1 \
    || ! python3 -c '
import json, sys
tree = json.load(open(sys.argv[1]))
ready = (tree.get("label") or "").lower() == "vivobody" and bool(tree.get("children"))
sys.exit(0 if ready else 1)
' "$PROBE_TREE"; then
    note "Relaunching the installed app..."
    xcrun simctl launch "$UDID" "$BUNDLE_ID" >/dev/null
  fi
fi

READY_TREE="$OUT_DIR/readiness-ui.json"
REQUIRED_LABEL=""
if [[ -n "$TAB" ]]; then
  REQUIRED_LABEL="$EXPECTED_LABEL"
elif [[ "$CAPTURE_ONLY" != "1" && "$RESET_STATE" == "1" ]]; then
  REQUIRED_LABEL="$EXPECTED_LABEL"
fi
DEADLINE=$((SECONDS + READY_TIMEOUT))
until with_timeout 30 baguette describe-ui --udid "$UDID" --output "$READY_TREE" >/dev/null 2>&1 \
  && python3 -c '
import json, sys
tree = json.load(open(sys.argv[1]))
required = sys.argv[2]
def contains(node):
    return node.get("label") == required or any(contains(child) for child in node.get("children", []))
ready = (tree.get("label") or "").lower() == "vivobody" and bool(tree.get("children"))
ready = ready and (not required or contains(tree))
sys.exit(0 if ready else 1)
' "$READY_TREE" "$REQUIRED_LABEL"; do
  if ((SECONDS >= DEADLINE)); then
    die "app UI did not become accessible within ${READY_TIMEOUT}s"
  fi
  sleep 0.5
done

if [[ -n "$TAB" ]]; then
  STEM="$OUT_DIR/$TAB"
else
  STEM="$OUT_DIR/launch"
fi

with_timeout 30 baguette screenshot --udid "$UDID" --output "${STEM}.jpg" >/dev/null
with_timeout 30 baguette describe-ui --udid "$UDID" --output "${STEM}-ui.json" >/dev/null 2>&1
if ! python3 -c '
import json, sys
tree = json.load(open(sys.argv[1]))
ready = (tree.get("label") or "").lower() == "vivobody" and bool(tree.get("children"))
sys.exit(0 if ready else 1)
' "${STEM}-ui.json"; then
  die "capture does not contain the Vivobody UI"
fi

echo "Screenshot:   ${STEM#"$ROOT"/}.jpg"
echo "UI tree:      ${STEM#"$ROOT"/}-ui.json"
echo "Visible labels (first 25):"
python3 -c "
import json
tree = json.load(open('${STEM}-ui.json'))
out = []
def walk(n):
    if n.get('label') and not n.get('hidden'):
        out.append((n.get('role',''), n['label']))
    for c in n.get('children', []):
        walk(c)
walk(tree)
for role, label in out[:25]:
    print(f'  {role:22s} | {label}')
"
