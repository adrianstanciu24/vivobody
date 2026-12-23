# Semantic verification scenarios

Run a scenario through the normal build, simulator, and installation path:

```bash
Scripts/verify.sh active-restoration
Scripts/verify.sh today-actions today-up-next   # one build and one boot for both
```

The script builds, boots the dedicated `vivobody iPhone 18 Pro` simulator
headless, runs each scenario, prints `PASS` or `FAIL` per scenario, and shuts
the simulator down. `VERBOSE=1` prints every action as it happens; the same
trace is always in `actions.log`.

Each JSON file declares an initial `launch`, ordered `steps`, and final
`required` / `forbidden` accessibility selectors. Outputs land in
`.verify/scenarios/<name>/` as a screenshot, UI tree, runtime log, action trace,
and result JSON. Screenshots are evidence for review; the pass/fail decision is
made from accessibility semantics and any declared diagnostic-log contracts.

## Choose evidence for the change

Use this map to pick a starting flow for UI or interaction changes, then read its
JSON before running it. Non-UI changes need only an incremental build. These are
entry points, not a request to run every linked scenario. The
[complete directory](index.md) lists every scenario and its initial launch
arguments, including fixture and text-size flags.

| Feature | Starting flows | Additional states to consider |
|---|---|---|
| First run | [Onboarding to first workout](onboarding-first-workout.json) | [Early relaunch Continue](onboarding-immediate-start.json) and [Accessibility Large](onboarding-first-workout-accessibility.json); the flow must reach the active workout without an automatic permission interruption |
| iCloud restore on a new device | [Onboarding while restoring](cloud-restore-onboarding.json), [Today after restore](cloud-restore-today-restored.json) | [History while searching](cloud-restore-history.json); `--ui-test-cloud-restore searching\|restoring\|restored` plays a fixed restore and holds that phase, since deterministic launches never mirror. A real first import needs a device signed in to iCloud |
| Today and start/resume | [today-actions](today-actions.json), [today-up-next](today-up-next.json) | Empty, scheduled, active, and restored states in `today-actions`; [journal semantic grouping](today-journal-accessibility.json) |
| Consistency | [Training days and Today jump](consistency-print.json) | [Empty month and streaks](consistency-empty.json) |
| Active sets and rest | [start-complete-rest](start-complete-rest.json), [superset completion](active-superset-completion.json), [add superset partner](active-superset-add-partner.json) | [Restoration](active-completion-restoration.json), [zero-set recovery](active-zero-set-recovery.json), [save-failure alert](active-autosave-failure-alert.json), `active-*` tracking variants in the directory; a finished exercise's set ledger, set chips, and Continue in [a rep exercise](active-finished-ledger.json), [a timed exercise with Add set](active-finished-ledger-timed.json), and [Accessibility XXXL with View summary](active-finished-ledger-accessibility.json) |
| Active exercise replacement | [replacement](replace-active-exercise.json), [substitution sheet](exercise-substitution-sheet.json), [removal](active-remove-exercise.json) | [Blocked replacement](replace-active-exercise-blocked.json) |
| Receipts and archive | [receipt parity](receipt-metric-parity.json), [archive-to-history](archive-to-history.json), [delete from History](history-delete-workout.json), [edit from History](history-edit-workout.json) ([added exercise](history-edit-add-exercise.json)) | Live summary at [default size](receipt-live-summary.json) and [Accessibility XXXL](receipt-live-summary-accessibility.json) |
| Workout load comparison | [History placement](workout-load-comparison.json), [same-process archive refresh](analytics-incremental-archive.json) | Live summary at [default size](workout-load-comparison-live.json) and [Accessibility XXXL](workout-load-comparison-live-accessibility.json) |
| Library, picker, and catalog edits | [Library first visit](library-first-visit-dark.json) ([large text](library-first-visit-accessibility.json)), [Library filters](library-training-role-filters.json), [combined filters and muscle selection](library-combined-filters.json), [favorite an exercise](library-favorite-exercise.json), [search cancellation](library-search-cancellation-dark.json) ([large text](library-search-cancellation-accessibility.json)), [search matching](library-search-matching-dark.json) ([large text](library-search-matching-accessibility.json)), [picker filters](exercise-picker-training-role-filters.json), [custom exercise](custom-exercise-type.json) | [Lunge catalog](catalog-lunge-curation.json), [consolidated exercises](catalog-exercise-consolidation.json) ([single search](catalog-exercise-consolidation-dark.json)), [concise names](catalog-concise-names.json) ([single search](catalog-concise-names-dark.json)), [assistance editor](custom-exercise-assistance.json); choose the relevant `catalog-*` fixture from the directory |
| Exercise detail | [hero](exercise-detail-hero.json), [weekly volume](exercise-detail-weekly-volume.json) | [dormant chart](exercise-detail-dormant-chart.json), [single session](exercise-detail-single-session-point.json); `exercise-execution-*` tracking variants |
| Exercise comparison | [comparison](exercise-comparison.json), [picker](exercise-comparison-picker-filters.json) | [Fresh-install access](exercise-comparison-unrestricted.json), [hidden during workout](exercise-comparison-active-workout-hidden.json), picker [large text](exercise-comparison-picker-filters-accessibility.json) |
| Insights print reports | [Strength trend](insights-strength-trend.json), [Exercise mix](insights-exercise-mix.json) | [Rep mix and back navigation](insights-shape-drillouts.json) |
| Personal records | [Performance to all records](insights-records.json) | [Scrolled records](insights-records-scrolled.json), [Me entry point](me-showcase.json) |
| Insights | [chapter navigation and selection](insights-chapters.json), [showcase](insights-showcase.json), [load drivers](insights-load-rep-drivers.json), [Balance mix details](insights-shape-drillouts.json) | [Body zoom](insights-anatomy-zoom.json), [empty](insights-empty.json), [hard-set fallback](insights-hard-sets.json), [large text](insights-accessibility.json) |
| Insights training dimensions | [Movement coverage](insights-movement-coverage.json), [muscle roles](insights-muscle-directness.json) | Matching `-accessibility` variants; [primary examples](insights-muscle-primary.json), [building](insights-dimensions-building.json); [Exercise Detail](exercise-detail-stamina.json) and its variants, [individual series](exercise-detail-stamina-series.json) |
| Template starting loads | [edit, persist and start](template-starting-loads.json) | [Large text](template-starting-loads-accessibility.json), [load policy in the editor](template-starting-loads-policy.json); [First load](template-first-load.json), [Today](template-starting-loads-today.json), [detail editor](template-starting-loads-detail.json); [Start and Resume on every card](template-start-resume.json) |
| Template exercise order and removal | [Edit mode](template-editor-reorder.json) (delete and reorder) | Drag, the long-press Move up and Move down actions, VoiceOver actions, and Edit mode on Today's workout screen are device checks |
| Routines and guided planning | [build](strength-routine-builder.json), [review](strength-routine-builder-review.json), [regenerate unlocked](strength-routine-regenerate.json) | [Today entry and weekly anatomy](strength-routine-builder-entry.json), [insufficient catalog](strength-routine-builder-insufficient-catalog.json), [unlimited templates](strength-routine-builder-unlimited-templates.json), [picker contract](strength-routine-picker-contract.json), [schedule choices](routine-schedule-options.json), [individual sets](routine-individual-sets.json) |
| Me and settings | [Training print](me-print.json), [Me showcase](me-showcase.json), [log and edit body weight](me-body-weight-log.json), [preferences](settings-preferences.json), [Settings print](settings-print.json) | [Reset local fixtures](settings-reset.json), [blocked during a workout](settings-reset-active.json), [Empty](me-empty.json), [first workout](me-print-first.json), [years of history](me-print-years.json), [large text](me-accessibility.json). Device-only feedback, permissions and system handoffs remain separate checks |
| Manual logging | [Log print](history-log-print.json), [log and reopen](history-manual-log.json) | [Edit timing](history-timing.json) |
| Wide and foldable displays | [Today panes](duo-today-split.json) ([empty](duo-today-split-empty.json)), [History list and receipt](duo-history-split.json) ([empty](duo-history-empty.json), [years of history](duo-history-split-years.json)), [Library list and detail](duo-library-split.json) ([filters](duo-library-split-filters.json), [empty templates](duo-library-templates-empty.json)), [Insights lanes](duo-insights-columns.json) ([Balance](duo-insights-columns-balance.json), [empty](duo-insights-empty.json)), [Me pairs](duo-me-pairs.json), [Settings pairs](duo-settings-pairs.json), [active workout lanes](duo-active-split.json) ([scheduled start, PR, and rest timer](duo-active-split-scheduled.json)) on the iPhone Duo simulator | Matching `-accessibility` variants (Me and Settings have none; the active workout's `-accessibility` variant covers a timed exercise); the compact flows for the same tab (`today-actions`, `archive-to-history`, `library-first-visit-dark`, `insights-showcase`, `me-showcase`, and `active-assistance`, `active-duration`, `active-superset-completion` for the workout) prove the phone layout is unchanged; folding, the tall open pose, an active fold, a fold during a workout or rest, scrub feel, the cover's swipe-down, and VoiceOver order are device checks |
| External actions and widgets | [deep link](deep-link-insights.json), [widget start](widget-start-handoff.json) | Real widget presentation on device when affected |

For changed UI, inspect the relevant accessibility states even when there is
no named variant in this table. Read the launch
arguments and steps: a semantic accessibility test does not automatically test
large text or VoiceOver behavior on a device. Use the `TAB` and `LAUNCH_ARGS`
options of `Scripts/verify.sh` for additional captures. Do not use a default
Today capture as proof of an unrelated feature change.

When adding or changing a scenario, update its row in `index.md`. Update this
curated map when the recommended starting flow or evidence changes.

For one-tap set count changes and the single-set lower bound, run
[active-assistance](active-assistance.json). Use [active-duration](active-duration.json)
and [active-finished-ledger](active-finished-ledger.json) to change time and weight
increments directly and confirm the same values appear in set options.

## Runtime log assertions

Scenarios may also declare `requiredLogs` and `forbiddenLogs` as arrays of
literal substrings. These assertions read the captured unified `runtime.log`
and are reserved for stable privacy-safe `AppDiagnostics` events, not Apple
framework chatter or user-owned values.

## Sideways displays

The iPhone Duo open display draws its interface sideways in a portrait
framebuffer, and taps and swipes take portrait framebuffer points. A scenario
for that display sets the top-level `"interfaceRotation": "counterclockwise"`.
Selectors, visibility, and swipe directions then use landscape interface
points, and the harness converts each gesture to framebuffer points. Run the
scenario with `SIMULATOR_NAME='iPhone Duo'`; the script selects the newest
runtime that supports that device. Without the field, frames and
gestures share one coordinate space, as on every other iPhone.

Baguette reports element frames in interface points on some runtimes and in
framebuffer points on others. The harness tells them apart by the root frame
(portrait in the first case, landscape in the second) and converts
framebuffer frames to interface points, so scenarios are written the same way
for both.

The Duo boots folded on its cover display, so the runner sets the hinge flat
before it launches a scenario that declares `interfaceRotation`.

On that display Baguette does not report the navigation bar's Back button, so
the Duo scenarios return from a pushed detail with a `tapAt` at its position
(`xFraction` 0.948, `yFraction` 0.221). The scenarios never fold the device
during a run, and the simulator reports the fold division as inactive.

## Launch

- `reset`: adds `--ui-test-reset` when true.
- `resetPermissions`: resets this app's simulator permissions before launch so
  first-request flows begin from the system's undetermined state.
- `tab`: adds `--verify-tab <tab>`.
- `arguments`: additional deterministic debug launch arguments. Pass
  `--static-body` on any scenario that lands on a screen with the 3D body
  model: the idle turntable starves the simulator's accessibility bridge
  (polls return skeleton trees) and makes screenshots nondeterministic.

## Steps

- `wait`: poll until at least one visible element matches a selector.
- `waitAbsent`: poll until no visible element matches a selector.
- `tap`: require one visible match and tap its on-screen midpoint.
- `tapIn`: like `tap`, but tap at `xFraction` and `yFraction` of the match's
  visible frame. Use it when the element is wider than its hit target, such as a
  native `Toggle` row whose title does not toggle; the switch sits at the
  trailing edge.
- `pinch`: center a two-finger gesture at `xFraction` and `yFraction` within
  `selector`, moving from `startSpread` to `endSpread` in points.
- `relaunchTap`: resolve its semantic `selector` on the current deterministic
  screen, terminate and relaunch with the scenario's original launch options,
  then tap the calibrated position after `delaySeconds` without querying the
  relaunched UI. Reserve it for launch-responsiveness probes. It avoids a
  hardcoded coordinate but cannot prove the control was visibly drawn by that
  deadline or reproduce physical-device haptic timing.
- `tapAt`: tap a normalized application coordinate. Reserve this for native
  system chrome that the Baguette accessibility snapshot omits; resume semantic
  selectors immediately after the tap.
- `scrollTo`: swipe in the declared direction until its semantic `selector`
  becomes visible; coordinates are derived from the application frame.
- `swipe`: perform `count` blind swipes in the declared `direction` with no
  selector. Use it to nudge content clear of the tab bar before tapping a
  row that `scrollTo` leaves half-covered at the screen edge.
- `scrollTo` and `swipe` accept an optional `lane` selector. The swipe
  then runs down the vertical center line of that element's visible frame
  instead of the application's, over the usual screen-height span. Use it when
  one screen shows several scroll areas side by side, such as a list and its
  detail on a wide display. Baguette reports a flat list of leaf elements, so
  name an element that stays visible in the target area, such as the pane's
  navigation title. The lane must match exactly one visible element on every
  swipe.
- `scrollTo` and `swipe` also take `left` and `right`. A sideways swipe needs a
  `lane` and runs along the lane's horizontal center line, so it scrolls a row
  such as the exercise filter strip instead of the page. `left` reveals what is
  to the right. The lane may match several visible elements in that row, for
  example `{"identifierContains": "libraryExerciseFilter"}`; the first is used.
- `typeText`: type a non-empty US-ASCII string into the currently focused
  field. Tap the field semantically before using it.
- `assert`: poll `required` and `forbidden` selector arrays together.
- `relaunch`: terminate and launch again with a new launch object. State is
  preserved unless `reset` is true.
- `openURL`: open a URL through `simctl` and let the app's real deep-link path
  handle it. When the system asks "Open in “Vivobody”?", the runner taps Open.

## Selectors

Selectors can combine exact `identifier`, `label`, `role`, and `value` fields.
Text fields also accept `identifierContains`, `labelContains`, `valueContains`,
and their `*Regex` counterparts. `visible` defaults to true; visibility requires
the element frame to intersect the application frame. `enabled` is optional.

Tap selectors must resolve to exactly one visible element. Required selectors
may match one or more elements. Ambiguous taps and malformed selectors fail
with candidate paths and semantic values in `actions.log`.

## Today action contract

`today-actions` exercises the direct fresh path plus the pinned chooser and
active states in one deterministic run. Its Today taps are intentional uniqueness
assertions: an accidental second matching action makes the scenario fail before
interaction. The existing `start-complete-rest` flow chooses the featured plan
and proves the scheduled start through set completion.

- Empty, unscheduled Today exposes one `Start fresh workout` action that opens
  the exercise picker directly, with no redundant chooser or scheduled or
  active action. The Routines link opens weekly planning
  and never starts a workout; Consistency shows an empty two-week strip,
  and Today has no Last workout section.
- History without templates restores `Start workout`; its chooser offers both
  `Repeat last workout` and `Start fresh`.
- A due template keeps the same single `Start workout` action. Its chooser
  features `Start today's workout` first, then Fresh, Repeat, and other saved
  templates without duplicating the featured plan.
- An active workout wins over a simultaneously due template and exposes one
  `Resume workout` action, with no start action present;
  the final relaunch also proves that restored state keeps the same hierarchy.

`today-journal-accessibility` scrolls a fixed history seed to the compact
This week strip and checks that all seven days are announced together as one
link to the consistency calendar.

`insights-load-rep-drivers` scrolls the showcase history to Training load and
requires the centered seven-day Workouts, 1–5 reps, and 6–12 reps driver cells.
