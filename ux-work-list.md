# UX work list

Ordered by user impact, from the UX audit of 2026-11-18. Audit evidence (screenshots,
per-screen notes) is in `.verify/audit/` (gitignored). Each item is one reviewable
change with its own commit.

Rules for every item, per AGENTS.md and workout-app-principles.md:
- No new functionality. These items make existing behavior clearer, safer, or reachable.
- Verify once, when the item is complete: UI changes run the listed scenario with
  `SCENARIO=<name> Scripts/verify.sh` (it builds; do not build first) and its screenshot
  and accessibility tree get inspected. Copy- or logic-only changes run an incremental build.
- Check light and dark appearance; run the `-light` / `-accessibility` scenario variant
  where one exists. Controls stay 44pt or larger.
- Save through `context.saveOrRollback()`, log through `AppDiagnostics`, no tests.

Sizes: S = under an hour, M = about half a day, L = a day or more.

## Phase 1 — Protect the user's work

### 1. Keep typed work in editors — M
Cancel and swipe-to-dismiss silently discard the template editor, custom exercise
editor, configure sheet, and muscle involvement sheet.
- Files: `vivobody/Screens/Library/TemplateEditorScreen.swift:59`,
  `CustomExerciseEditorSheet.swift:165`, `ConfigureExerciseSheet.swift:207`,
  `MuscleInvolvementEditorSheet.swift:69`
- Change: track whether the draft differs from its initial value; when it does, disable
  interactive dismiss and show a "Discard changes?" confirmation on Cancel.
- Verify: `SCENARIO=template-editor-reorder` and `SCENARIO=custom-exercise-type`.

### 2. Always offer a way to finish on the summary — M
The summary shows "Done" only when every set is complete; a skipped set dead-ends the
user on a page whose only exit is the X button.
- Files: `vivobody/Screens/ActiveWorkout/WorkoutSummaryCard.swift:387-396`,
  `ActiveWorkoutScreen.swift:394-431`
- Change: always show the finish button — "Finish workout" when complete,
  "Finish early (12 of 15 sets)" otherwise, reusing the existing confirmation only for
  the early case.
- Verify: `SCENARIO=active-zero-set-recovery`.

### 3. Say what Discard does — S
Confirmed on screen: the end-workout dialog says "Save 2 sets to History. You can't
resume it." with a bare "Discard" beside "Finish Workout", and mixes cases
("Finish workout?" vs "Finish Workout").
- Files: `vivobody/Screens/ActiveWorkout/ActiveWorkoutScreen.swift:399-430,511-514`
- Change: title "End workout?"; message "Finish saves 2 sets to History. Discard
  deletes them."; destructive button "Discard 2 sets"; one capitalization style.
- Verify: `SCENARIO=active-zero-set-recovery`.

### 4. Make Skip and +30s real buttons — M
The rest timer's "Skip" and "+30s" labels are hit-testing-disabled; skipping needs two
90pt pulls, and natural expiry behaves differently from a manual skip.
- Files: `vivobody/Components/Displays/BreathingTimer.swift:289,51,408-423,299`,
  `vivobody/Screens/ActiveWorkout/RestTimerOverlay.swift:57-60`
- Change: 44pt buttons for Skip and +30s (keep the pull as a shortcut); one skip action
  returns to the card; raise the resting opacity of the hints.
- Verify: `SCENARIO=start-complete-rest`.

### 5. Undo an accidental set completion — M
The VoiceOver hint says "Double tap to undo", but a second tap re-arms the completion.
Recovery today is: skip rest twice, long-press the pip, delete, re-add.
- Files: `vivobody/Screens/ActiveWorkout/ActiveSetCompletionCoordinator.swift:74-82`,
  `vivobody/Components/Buttons/SetCompleteButton.swift:108,231-232`,
  `vivobody/Screens/ActiveWorkout/ActiveExerciseIdentitySection.swift:111-130`
- Change: a second tap inside the acknowledgement window cancels the completion; add
  "Mark not done" to the completed pip's menu (un-complete, not delete).
- Verify: `SCENARIO=start-complete-rest`.

## Phase 2 — Logging matches what the user did

### 6. Typed entry for weight and reps — L
No TextField exists anywhere in the active flow; values are drag-only, reps cap at 30,
load at 600 lb / 275 kg, time at 10:00. Heavy leg presses and high-rep sets cannot be
logged.
- Files: `vivobody/Screens/ActiveWorkout/ActiveExerciseInstrumentInput.swift`,
  `ActiveRepsInstrument.swift:144,170`, `EditSetSheet.swift:171`,
  `vivobody/Models/Domain/WeightUnit.swift:103-108`,
  `vivobody/Models/Domain/DurationFormatter.swift:55`,
  `vivobody/Components/Inputs/BareScrubber.swift`
- Change: tapping a numeral opens exact entry (decimal pad for weight, number pad for
  reps and time, Done key); keep drag as the primary gesture; raise caps (for example
  100 reps, 1000 lb / 450 kg) or let typed entry exceed them.
- Verify: `SCENARIO=start-complete-rest` and its `-accessibility` variant.

### 7. RIR selector: no fake selection — S
"Reps left in the tank" always shows 2 highlighted; tapping the highlighted 2 plays the
haptic but records nothing, so the set silently misses effort stats.
- Files: `vivobody/Screens/ActiveWorkout/ActiveExerciseCardDerived.swift:125-133`,
  `vivobody/Components/Inputs/SegmentedPicker.swift:72-80`,
  `vivobody/Components/Inputs/RIRSelector.swift:52`
- Change: show no selection until the user picks, or write the value when the selected
  segment is tapped again.
- Verify: `SCENARIO=start-complete-rest`.

### 8. Edit-set sheet: Cancel and Delete — S
The sheet writes live and offers only "Done"; an accidental scrub while dismissing
changes a logged set with no way back. Delete exists only in a long-press menu.
- Files: `vivobody/Screens/ActiveWorkout/EditSetSheet.swift:99-107,258-266`,
  `ActiveExerciseIdentitySection.swift:111-130`
- Change: add "Cancel" (restores the values from when the sheet opened) and "Delete
  set" inside the sheet; add a small edit cue on the newest completed pip.
- Verify: `SCENARIO=start-complete-rest`.

### 9. Configure-exercise sheet: start from a sane load — M
For an exercise with no history, "Add to Template" is dimmed behind a "Required to
continue" card, and the weight starts at 0 instead of the exercise default.
- Files: `vivobody/Screens/Library/ConfigureExerciseSheet.swift:111-113,257-266`,
  `TemplateLoadControls.swift:80-112`
- Change: seed from the catalog default, show the scrubber directly with the button
  enabled, put any remaining requirement next to the disabled button, and turn on the
  scrub hint in this sheet.
- Verify: `SCENARIO=template-starting-loads`.

## Phase 3 — First impression

### 10. Onboarding: units for everyone — S
The unit picker appears only if the user adds a body weight; the default is always lb.
Metric users who skip body weight land in an lb app.
- Files: `vivobody/Screens/Onboarding/OnboardingScreen.swift:91-118`,
  `vivobody/App/SettingsKeys.swift:102`
- Change: always show the unit picker; default from `Locale.current.measurementSystem`.
- Verify: `SCENARIO=onboarding-first-workout` plus its `-light` variant.

### 11. Onboarding and empty-state copy — S
Onboarding is half empty, shows "Not set" as the hero number, and says "Start" with no
line about the app. Empty Today opens on "Training development / No history" with no
orientation.
- Files: `vivobody/Screens/Onboarding/OnboardingScreen.swift:146,196,300,321`,
  `vivobody/Screens/Today/TodayJournalSections.swift`,
  `vivobody/Screens/Today/TodayUpNextSection.swift:135-160`
- Change: one descriptor line under the wordmark; "Remove body weight" / "Continue"
  labels; a one-line welcome on the empty Today; make the "No plan" card open Library.
- Verify: `SCENARIO=onboarding-first-workout` and `SCENARIO=today-actions`.

### 12. Visible Start on every template — M
Starting a non-scheduled template exists only behind swipe or long-press, with no hint.
- Files: `vivobody/Screens/Library/LibraryTemplatesContent.swift:86-123,268-270`
- Change: show the Start action on every template card (the today card keeps its
  brighter treatment) or add it inside the editor; while a workout is active, label it
  "Resume workout" and skip the start sound.
- Verify: `SCENARIO=template-starting-loads`.

## Phase 4 — Plain language and correct numbers

### 13. Human save-error messages — S
The alert body is the raw SwiftData/Cocoa error with one "OK" button.
- Files: `vivobody/App/SaveError.swift:47-72`
- Change: fixed plain-language copy per situation ("Your workout is still open. Try
  again; if it keeps failing, free up storage and restart Vivobody."); technical detail
  stays in `AppDiagnostics`.
- Verify: incremental build.

### 14. Plain-language pass — M
Users read internal vocabulary: "Avg RIR" (never spelled out), "Training development"
vs "Current development", "7.5 SETS · 14D", "Not on 3D model", "e1RM HIGH",
"Canonical mechanics, modality, load semantics…", "storage stays canonical",
"bring the first signals into view".
- Files: `vivobody/Screens/History/HistoryComponents.swift:44`,
  `vivobody/Screens/Today/MuscleMapDetailsSheet.swift`,
  `vivobody/Screens/Library/ExerciseStrengthTrendCard.swift:109,241`,
  `ExerciseDetailAnatomySection.swift:58-62`,
  `vivobody/Screens/Me/SettingsPreferencesSection.swift:129,143`,
  `vivobody/Screens/Insights/InsightsScreen.swift:118,126,145`,
  plus the Insights sections listed in the audit.
- Change: spell out "reps in reserve (RIR)" on first use; one caption per Insights card
  (several already exist as VoiceOver-only text, e.g.
  `vivobody/Screens/Insights/TrainingLoadSection.swift:159-163` — show them on
  screen); one name for the muscle map on both surfaces; rewrite the flagged strings.
- Verify: `SCENARIO=insights-showcase` and `SCENARIO=me-showcase`.

### 15. Fix the mid-week History delta — S
The hero shows "↘ 70% vs last week" on a Wednesday (partial week vs full week), and
"Avg RIR" is unexplained.
- Files: `vivobody/Screens/History/HistoryComponents.swift:44,104-123`,
  `vivobody/Models/Insights/WeeklyStats.swift:78-103`
- Change: hide the delta until the week ends or word it as progress ("62% of last
  week's volume so far"); label effort as "Avg reps in reserve".
- Verify: `SCENARIO=archive-to-history`.

### 16. Locale-correct number formatting — M
Confirmed on a decimal-comma device: "61,2 kg" beside "12.1k kg"; "7,104 kg" beside
"20,6" on one card; "2,245 kg" (thousands comma) reads as ~2 kg; set pips use the
letter "x" instead of "×".
- Files: `vivobody/Models/Domain/WeightFormatter.swift:95-150`,
  `vivobody/Models/Domain/SetSpecFormatter.swift:39`,
  `vivobodyWidgets/WidgetChrome.swift:388-394`,
  `vivobody/Models/Insights/RelativeDate.swift`
- Change: route formatting through `.formatted()` / `Date.FormatStyle` instead of
  hard-coded separators and `%.1fk`; use "×" everywhere.
- Verify: `SCENARIO=receipt-metric-parity` plus its `-light` variant.
- Note: `Scripts/verify_scenarios/me-showcase.json` asserts the literal label "177.6"
  and fails on decimal-comma locales; make the assertion locale-independent when
  touching that area.

### 17. Purchase and restore feedback — S
"Restore Purchases" returns silently when nothing is found or the store is
unreachable; a pending (Ask to Buy) purchase clears the spinner with no message.
- Files: `vivobody/Store/ProStore.swift:233-236,253-259`,
  `vivobody/Store/PaywallSheet.swift:188-202`
- Change: "No previous purchase found for this Apple Account" / offline line after an
  empty restore; "Waiting for approval. Pro unlocks automatically once approved." for
  pending; keep cancelled silent.
- Verify: `SCENARIO=insights-locked`.

### 18. Body weight range chips must not strand the user — S
Picking a range with under two entries removes the chart and the chips, with no way
back except leaving the screen.
- Files: `vivobody/Screens/Me/BodyWeightDetail.swift:83-91`
- Change: keep the range strip whenever the user has two or more entries overall; show
  "No entries in the last month" for an empty range.
- Verify: `SCENARIO=me-showcase`.

## Phase 5 — Fit and finish

### 19. Light-mode contrast sweep — M
Small orange text on light backgrounds measures around 2.4:1; the `Tint.primaryText`
token exists for this. One hard-coded `Color.black` and pure `.white` also bypass
tokens.
- Files: `vivobody/Screens/ActiveWorkout/ActiveExerciseIdentitySection.swift:37`,
  `WorkoutSummaryCard.swift:196,319-324`,
  `vivobody/Components/Displays/BreathingTimer.swift:168,235,246`,
  `vivobody/Screens/Library/TemplateEditorScreen.swift:261`,
  `vivobodyWidgets/ActiveWorkoutLiveActivity.swift:180-184`,
  and the other sites listed in the audits (grep for `Tint.primary` on `Text`).
- Change: text uses `Tint.primaryText`; fills keep `Tint.primary`; on-accent content
  uses `Tint.onAccent`.
- Verify: `SCENARIO=receipt-live-summary-light`.

### 20. Library search field readability — S
When scrolled, the floating search field is translucent and row text shows through the
placeholder, confirmed in screenshots.
- Files: `vivobody/Screens/Library/LibraryScreen.swift:180-184` and the browser chrome
  in `ExerciseCatalogBrowser.swift`
- Change: give the search chrome an opaque/material background when content is behind
  it.
- Verify: `SCENARIO=library-search-matching-dark` plus its `-light` variant.

### 21. Pinned Start button scroll edge — S
Confirmed in screenshots: scrolled content smears visibly under the pinned Start
Workout button and the collapsed tab pill.
- Files: `vivobody/Screens/Today/TodayStartControls.swift`,
  `vivobody/Screens/Today/TodayScreen.swift`
- Change: give the pinned bar a material background or scroll-edge fade.
- Verify: `SCENARIO=today-actions`.

### 22. Terminology, case, plurals, dates — M
Workout vs session, template vs plan, shape vs signature, rhythm vs consistency,
Time vs Duration; "Finish workout?" vs "Finish Workout"; "1 ex · 1 sets"; "Push Day ·
1 exercises. This can't be undone."; three date formats for one workout; en dash vs em
dash for empty values; straight vs curly apostrophes; "colour" in a VoiceOver string.
- Files: the exact sites are listed in the audits; key ones are
  `vivobody/Screens/Today/StartWorkoutSheet.swift:265`,
  `vivobody/Screens/Library/LibraryTemplatesContent.swift:63`,
  `vivobody/Screens/History/HistoryDateGroupSection.swift`,
  `vivobody/Screens/Insights/SignatureSection.swift`,
  `vivobody/Screens/Insights/ConsistencySection.swift`.
- Change: pick one noun per concept, one button case (sentence case), one date helper,
  one empty-value dash; pluralize the flagged strings.
- Verify: incremental build, plus `SCENARIO=today-actions` for the start sheet.

### 23. Insights visual consistency — M
Three card-header styles in one scroll; timeframe slot holds "11-WEEK STREAK";
timeframes disagree between cards and drill-ins ("last 4 weeks" vs "last 12 weeks");
grey remainder bars are nearly as loud as the orange data; "All comparisons 10" has no
unit; "Building" states show bare fractions like "9/28 days".
- Files: `vivobody/Screens/Insights/InsightsModeSections.swift`,
  `MovementCoverageSection.swift`, `MuscleDirectnessSection.swift`,
  `StaminaSection.swift`, `ConsistencySection.swift:58-61`,
  `TrainingLoadSection.swift:153-157`, `SymmetrySection.swift:112-117`
- Change: one `SectionHeader` pattern (title + trailing timeframe) on every card;
  streak moves into the metrics row; card and drill-in timeframes agree; quiet the
  remainder bars; write fractions in words ("9 of 28 days logged"); label the
  comparisons count.
- Verify: `SCENARIO=insights-showcase`.

### 24. Small polish batch — S
- Live Activity "Complete" button to 44pt (`vivobodyWidgets/ActiveWorkoutLiveActivity.swift:238-243`).
- Honest hide-from-library copy: restore currently requires a catalog reset that also
  removes custom exercises (`vivobody/Screens/Library/ExerciseCatalogBrowser.swift:244`).
- "0 min DURATION" on the summary for sub-minute workouts — hide or show "< 1 min"
  (`vivobody/Screens/ActiveWorkout/WorkoutSummaryCard.swift`).
- Tab icons: one symbol weight family (`vivobody/App/AppState.swift:32-39`).
- Widget cards: add name + timeframe to the Consistency and Signature widgets to match
  the Training Load widget's existing header (`vivobodyWidgets/ConsistencyWidget.swift`,
  `SignatureWidget.swift`).
- Verify: incremental build for copy; `SCENARIO=me-showcase` if widget chrome code is
  shared with in-app cards.

## Out of scope unless you say otherwise

These came up in the audit but are decisions, not defects:
- A "Legs" chip in the Library filter row (the training role exists; the chip is new UI).
- Reordering exercises during an active workout (does not exist today).
- Editing or deleting a past workout from History (does not exist today).
- Merging the two template editors (Today vs Library) into one — larger piece of work,
  worth doing after Phase 5.
