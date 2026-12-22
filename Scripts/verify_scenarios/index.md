# Scenario directory

- Status: Inventory

Use the [feature map](README.md#choose-evidence-for-the-change) to choose a
flow, then inspect its JSON for assertions and steps. This table records the
initial launch only; later steps may navigate or relaunch with other settings.
An omitted accessibility option is not evidence of coverage.
Listing a scenario does not mean it has been run or its screenshots reviewed.

Scenario files: 548.

| Scenario | Initial tab | Initial launch arguments |
|---|---|---|
| [active-ab-wheel-no-load](active-ab-wheel-no-load.json) | today | `--ui-test-active-ab-wheel` |
| [active-autosave-failure-alert](active-autosave-failure-alert.json) | today | `--ui-test-scheduled-template --ui-test-fail-workout-autosave` |
| [active-assistance](active-assistance.json) (assisted reps, optional effort and one-tap set count) | today | `--ui-test-active-assistance` |
| [active-completion-restoration](active-completion-restoration.json) | today | `--ui-test-completion-restoration -settings.weightUnit lb` |
| [active-duration](active-duration.json) (inline time increment) | today | `--ui-test-active-bodyweight-duration` |
| [active-finished-ledger-accessibility](active-finished-ledger-accessibility.json) | today | `--ui-test-active-finished-all --static-body -settings.weightUnit lb -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityXXXL` |
| [active-finished-ledger-timed](active-finished-ledger-timed.json) | today | `--ui-test-active-finished-hold --static-body -settings.weightUnit lb` |
| [active-finished-ledger](active-finished-ledger.json) (ledger and inline weight increment) | today | `--ui-test-active-finished --static-body -settings.weightUnit lb` |
| [active-no-load](active-no-load.json) | today | `--ui-test-active-no-load` |
| [active-remove-exercise](active-remove-exercise.json) | today | `--ui-test-superset --static-body` |
| [active-resistance](active-resistance.json) | today | `--ui-test-active-band` |
| [active-restoration](active-restoration.json) | today | `--ui-test-active-partial` |
| [active-superset-add-partner](active-superset-add-partner.json) | today | `--ui-test-active-replaceable --static-body` |
| [active-superset-completion](active-superset-completion.json) | today | `--ui-test-superset` |
| [active-zero-set-recovery](active-zero-set-recovery.json) | today | `--ui-test-active-zero-set` |
| [analytics-incremental-archive](analytics-incremental-archive.json) | today | `--ui-test-active-complete-summary --ui-test-widget-start-request --seed-history --static-body -settings.weightUnit lb` |
| [archive-to-history](archive-to-history.json) | today | `--ui-test-active-partial --static-body` |
| [catalog-ab-wheel-expansion](catalog-ab-wheel-expansion.json) | library | `--static-body` |
| [catalog-active-dead-hang](catalog-active-dead-hang.json) | library | `--static-body` |
| [catalog-adductor-coverage](catalog-adductor-coverage.json) | library | `--static-body` |
| [catalog-adductor-machine](catalog-adductor-machine.json) | library | `--static-body` |
| [catalog-bodyweight-added-load-accessibility](catalog-bodyweight-added-load-accessibility.json) | library | `--static-body -settings.weightUnit lb -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL` |
| [catalog-bodyweight-added-load-dark](catalog-bodyweight-added-load-dark.json) | library | `--static-body -settings.weightUnit lb` |
| [catalog-boxing-press-batch-accessibility](catalog-boxing-press-batch-accessibility.json) | library | `--static-body -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityXXXL` |
| [catalog-common-machines](catalog-common-machines.json) | library | `--static-body` |
| [catalog-comprehensive-expansion](catalog-comprehensive-expansion.json) | library | `--static-body` |
| [catalog-concise-names-dark](catalog-concise-names-dark.json) | library | `--static-body` |
| [catalog-concise-names](catalog-concise-names.json) | library | `--static-body` |
| [catalog-copy-cleanup-accessibility](catalog-copy-cleanup-accessibility.json) | library | `--static-body -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL` |
| [catalog-copy-cleanup-dark](catalog-copy-cleanup-dark.json) | library | `--static-body` |
| [catalog-copy-cleanup](catalog-copy-cleanup.json) | library | `--static-body` |
| [catalog-core-strength-expansion](catalog-core-strength-expansion.json) | library | `--static-body` |
| [catalog-essential-hold](catalog-essential-hold.json) | library | None declared |
| [catalog-everyday-good-morning](catalog-everyday-good-morning.json) | library | `--static-body` |
| [catalog-everyday-landmine-press-accessibility](catalog-everyday-landmine-press-accessibility.json) | library | `--static-body -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityXXXL` |
| [catalog-everyday-landmine-press](catalog-everyday-landmine-press.json) | library | `--static-body` |
| [catalog-exercise-consolidation-dark](catalog-exercise-consolidation-dark.json) | library | `--static-body` |
| [catalog-exercise-consolidation](catalog-exercise-consolidation.json) | library | `--static-body` |
| [catalog-forearm-development](catalog-forearm-development.json) | insights | `--ui-test-forearm-development --static-body` |
| [catalog-forearm-stabilizers](catalog-forearm-stabilizers.json) | library | `--static-body` |
| [catalog-goblet-squat-to-press](catalog-goblet-squat-to-press.json) | library | `--static-body` |
| [catalog-high-plank-dark-accessibility](catalog-high-plank-dark-accessibility.json) | library | `--static-body -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL` |
| [catalog-high-plank](catalog-high-plank.json) | library | `--static-body -UIPreferredContentSizeCategoryName UICTContentSizeCategoryL` |
| [catalog-horizontal-leg-press](catalog-horizontal-leg-press.json) | library | `--static-body` |
| [catalog-jump-rope-dark-accessibility](catalog-jump-rope-dark-accessibility.json) | library | `--static-body -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL` |
| [catalog-jump-rope](catalog-jump-rope.json) | library | `--static-body -UIPreferredContentSizeCategoryName UICTContentSizeCategoryL` |
| [catalog-landmine-rotation](catalog-landmine-rotation.json) | library | `--static-body` |
| [catalog-landmine-squat](catalog-landmine-squat.json) | library | `--static-body` |
| [catalog-landmine-squat-to-press-accessibility-dark](catalog-landmine-squat-to-press-accessibility-dark.json) | library | `--static-body -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL` |
| [catalog-lateral-plank-walk](catalog-lateral-plank-walk.json) | library | `--static-body` |
| [catalog-lunge-curation](catalog-lunge-curation.json) | library | `--static-body` |
| [catalog-machine-expansion](catalog-machine-expansion.json) | library | `--static-body` |
| [catalog-machine-first-wave-assisted-dip](catalog-machine-first-wave-assisted-dip.json) | library | `--static-body` |
| [catalog-machine-preacher-curl](catalog-machine-preacher-curl.json) | library | `--static-body` |
| [catalog-machine-second-wave](catalog-machine-second-wave.json) | library | `--static-body` |
| [catalog-magnus-extension](catalog-magnus-extension.json) | library | `--static-body` |
| [catalog-medicine-ball-power](catalog-medicine-ball-power.json) | library | `--static-body` |
| [catalog-mobility-fire-hydrant](catalog-mobility-fire-hydrant.json) | library | `--static-body` |
| [catalog-mobility-glute-hip-accessibility](catalog-mobility-glute-hip-accessibility.json) | library | `--static-body -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL` |
| [catalog-mobility-glute-hip](catalog-mobility-glute-hip.json) | library | `--static-body` |
| [catalog-mobility-prisoner-reach](catalog-mobility-prisoner-reach.json) | library | `--static-body` |
| [catalog-must-have-expansion](catalog-must-have-expansion.json) | library | `--static-body` |
| [catalog-nordic-curl](catalog-nordic-curl.json) | library | `--static-body` |
| [catalog-plank-alias-search-accessibility](catalog-plank-alias-search-accessibility.json) | library | `--static-body -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL` |
| [catalog-plank-drag-active-weight](catalog-plank-drag-active-weight.json) | today | `--static-body -settings.weightUnit kg` |
| [catalog-plank-drag-dark-accessibility](catalog-plank-drag-dark-accessibility.json) | library | `--static-body -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL` |
| [catalog-plank-drag](catalog-plank-drag.json) | library | `--static-body -UIPreferredContentSizeCategoryName UICTContentSizeCategoryL` |
| [catalog-plank-knee-touch-dark](catalog-plank-knee-touch-dark.json) | library | `--static-body` |
| [catalog-plank-row-accessibility](catalog-plank-row-accessibility.json) | library | `--static-body -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL` |
| [catalog-plank-row-dark](catalog-plank-row-dark.json) | library | `--static-body` |
| [catalog-plank-row](catalog-plank-row.json) | library | `--static-body` |
| [catalog-plank-shoulder-tap](catalog-plank-shoulder-tap.json) | library | `--static-body` |
| [catalog-plyometric-box-jump-dark](catalog-plyometric-box-jump-dark.json) | library | `--static-body` |
| [catalog-plyometric-skater-jump-accessibility](catalog-plyometric-skater-jump-accessibility.json) | library | `--static-body -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityXXXL` |
| [catalog-pull-kettlebell-row-rotate-dark](catalog-pull-kettlebell-row-rotate-dark.json) | library | `--static-body` |
| [catalog-pull-prone-tyws-accessibility](catalog-pull-prone-tyws-accessibility.json) | library | `--static-body -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL` |
| [catalog-pull-single-arm-bent-over-row](catalog-pull-single-arm-bent-over-row.json) | library | `--static-body` |
| [catalog-pull-speed-pull-up-dark](catalog-pull-speed-pull-up-dark.json) | library | `--static-body` |
| [catalog-requested-gaps-accessibility](catalog-requested-gaps-accessibility.json) | library | `--static-body -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityXXXL` |
| [catalog-requested-gaps](catalog-requested-gaps.json) | library | `--static-body` |
| [catalog-russian-twist-accessibility](catalog-russian-twist-accessibility.json) | library | `--static-body -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL` |
| [catalog-russian-twist](catalog-russian-twist.json) | library | `--static-body` |
| [catalog-second-wave-bicycle-crunch](catalog-second-wave-bicycle-crunch.json) | library | `--static-body` |
| [catalog-second-wave-front-raise-accessibility](catalog-second-wave-front-raise-accessibility.json) | library | `--static-body -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityXXXL` |
| [catalog-second-wave-glute-bridge](catalog-second-wave-glute-bridge.json) | library | `--static-body` |
| [catalog-single-leg-landmine-accessibility-dark](catalog-single-leg-landmine-accessibility-dark.json) | library | `--static-body -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL` |
| [catalog-single-leg-six](catalog-single-leg-six.json) | library | `--static-body` |
| [catalog-six-bird-dog](catalog-six-bird-dog.json) | library | `--static-body` |
| [catalog-six-cable-pallof-press](catalog-six-cable-pallof-press.json) | library | `--static-body` |
| [catalog-six-dead-bug](catalog-six-dead-bug.json) | library | `--static-body` |
| [catalog-six-landmine-t-bar-row](catalog-six-landmine-t-bar-row.json) | library | `--static-body` |
| [catalog-six-leg-press-calf-raise](catalog-six-leg-press-calf-raise.json) | library | `--static-body` |
| [catalog-six-standing-dumbbell-calf-raise](catalog-six-standing-dumbbell-calf-raise.json) | library | `--static-body` |
| [catalog-swiss-ball-stir-the-pot](catalog-swiss-ball-stir-the-pot.json) | library | `--static-body` |
| [catalog-tfl-compound-development](catalog-tfl-compound-development.json) | insights | `--ui-test-tfl-development --static-body -UIPreferredContentSizeCategoryName UICTContentSizeCategoryL` |
| [catalog-tfl-coverage](catalog-tfl-coverage.json) | library | `--static-body` |
| [catalog-trap-bar-squat](catalog-trap-bar-squat.json) | library | `--static-body` |
| [catalog-triceps-consolidation-accessibility](catalog-triceps-consolidation-accessibility.json) | library | `--static-body -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL` |
| [catalog-triceps-consolidation-dark](catalog-triceps-consolidation-dark.json) | library | `--static-body` |
| [catalog-triceps-consolidation](catalog-triceps-consolidation.json) | library | `--static-body` |
| [catalog-trx-chest-press-accessibility](catalog-trx-chest-press-accessibility.json) | library | `--static-body -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL` |
| [catalog-trx-suspended-plank-dark](catalog-trx-suspended-plank-dark.json) | library | `--static-body` |
| [catalog-trx-suspended-push-up](catalog-trx-suspended-push-up.json) | library | `--static-body` |
| [catalog-trx-triceps-press-accessibility](catalog-trx-triceps-press-accessibility.json) | library | `--static-body -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL` |
| [catalog-upper-body-curls](catalog-upper-body-curls.json) | library | `--static-body -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL` |
| [catalog-upper-body-flyes](catalog-upper-body-flyes.json) | library | `--static-body` |
| [catalog-upper-body-triceps](catalog-upper-body-triceps.json) | library | `--static-body` |
| [cloud-restore-history](cloud-restore-history.json) | history | `--ui-test-cloud-restore searching` |
| [cloud-restore-onboarding](cloud-restore-onboarding.json) | today | `--ui-test-onboarding --ui-test-cloud-restore restoring` |
| [cloud-restore-today-restored](cloud-restore-today-restored.json) | today | `--static-body --ui-test-cloud-restore restored` |
| [consistency-empty](consistency-empty.json) | today | `--static-body` |
| [consistency-print](consistency-print.json) | today | `-years --static-body` |
| [custom-exercise-assistance](custom-exercise-assistance.json) | library | `--ui-test-custom-exercise-editor` |
| [custom-exercise-type](custom-exercise-type.json) | library | `--ui-test-custom-exercise-editor` |
| [deep-link-insights](deep-link-insights.json) | today | None declared |
| [duo-active-split-accessibility](duo-active-split-accessibility.json) | today | `--ui-test-active-bodyweight-duration --static-body -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL` |
| [duo-active-split-scheduled](duo-active-split-scheduled.json) | today | `--ui-test-scheduled-template --static-body -settings.weightUnit lb` |
| [duo-active-split](duo-active-split.json) | today | `--ui-test-active-partial --static-body -settings.weightUnit lb` |
| [duo-history-empty](duo-history-empty.json) | history | `--static-body -settings.weightUnit lb` |
| [duo-history-split-accessibility](duo-history-split-accessibility.json) | history | `--seed-history --static-body -settings.weightUnit lb -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL` |
| [duo-history-split-years](duo-history-split-years.json) | history | `--static-body -settings.weightUnit lb`, then `-years` and scroll to an older archive month |
| [duo-history-split](duo-history-split.json) | history | `--seed-history --static-body -settings.weightUnit lb` |
| [duo-insights-columns-accessibility](duo-insights-columns-accessibility.json) | insights | `--ui-test-insights-showcase -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL` |
| [duo-insights-columns-balance](duo-insights-columns-balance.json) | insights | `--ui-test-insights-showcase` |
| [duo-insights-columns](duo-insights-columns.json) | insights | `--ui-test-insights-showcase` |
| [duo-insights-empty](duo-insights-empty.json) | history | `--static-body` |
| [duo-library-split-accessibility](duo-library-split-accessibility.json) | library | `--ui-test-template-starting-loads --static-body -settings.weightUnit lb -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL` |
| [duo-library-split-filters](duo-library-split-filters.json) | library | `--ui-test-template-starting-loads --static-body -settings.weightUnit lb` |
| [duo-library-split](duo-library-split.json) | library | `--ui-test-template-starting-loads --static-body -settings.weightUnit lb` |
| [duo-library-templates-empty](duo-library-templates-empty.json) | today | `--static-body -settings.weightUnit lb` |
| [duo-me-pairs](duo-me-pairs.json) | me | `--ui-test-me-showcase --static-body -settings.weightUnit lb` |
| [duo-settings-pairs](duo-settings-pairs.json) | me | `--static-body -settings.weightUnit lb` |
| [duo-today-split-accessibility](duo-today-split-accessibility.json) | today | `--ui-test-scheduled-template --seed-history --static-body -settings.weightUnit lb -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL` |
| [duo-today-split-empty](duo-today-split-empty.json) | today | `--static-body -settings.weightUnit lb` |
| [duo-today-split](duo-today-split.json) | today | `--ui-test-scheduled-template --seed-history --static-body -settings.weightUnit lb` |
| [exercise-comparison-active-workout-hidden](exercise-comparison-active-workout-hidden.json) | today | `--ui-test-active-partial --static-body` |
| [exercise-comparison-picker-filters-accessibility](exercise-comparison-picker-filters-accessibility.json) | library | `-UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL` |
| [exercise-comparison-picker-filters](exercise-comparison-picker-filters.json) | library | None declared |
| [exercise-comparison-unrestricted](exercise-comparison-unrestricted.json) | library | `--static-body` |
| [exercise-comparison](exercise-comparison.json) | library | `--static-body` |
| [exercise-demo-clean-high-pull](exercise-demo-clean-high-pull.json) | library | `--static-body` |
| [exercise-demo-clean-jerk](exercise-demo-clean-jerk.json) | library | `--static-body` |
| [exercise-demo-floor-clean-pull](exercise-demo-floor-clean-pull.json) | library | `--static-body` |
| [exercise-demo-hang-squat-clean](exercise-demo-hang-squat-clean.json) | library | `--static-body` |
| [exercise-demo-hang-squat-snatch](exercise-demo-hang-squat-snatch.json) | library | `--static-body` |
| [exercise-demo-overhead-squat](exercise-demo-overhead-squat.json) | library | `--static-body` |
| [exercise-demo-power-clean-and-jerk](exercise-demo-power-clean-and-jerk.json) | library | `--static-body` |
| [exercise-demo-power-snatch](exercise-demo-power-snatch.json) | library | `--static-body` |
| [exercise-demo-snatch-balance](exercise-demo-snatch-balance.json) | library | `--static-body` |
| [exercise-demo-snatch-high-pull](exercise-demo-snatch-high-pull.json) | library | `--static-body` |
| [exercise-demo-snatch-pull](exercise-demo-snatch-pull.json) | library | `--static-body` |
| [exercise-demo-split-jerk](exercise-demo-split-jerk.json) | library | `--static-body` |
| [exercise-demo-squat-clean](exercise-demo-squat-clean.json) | library | `--static-body` |
| [exercise-demo-squat-snatch](exercise-demo-squat-snatch.json) | library | `--static-body` |
| [exercise-detail-dormant-chart](exercise-detail-dormant-chart.json) | library | None declared |
| [exercise-detail-effort](exercise-detail-effort.json) | library | `--ui-test-insights-dimensions --static-body` |
| [exercise-detail-hero](exercise-detail-hero.json) | library | None declared |
| [exercise-detail-isolation-role](exercise-detail-isolation-role.json) | library | None declared |
| [exercise-detail-movement](exercise-detail-movement.json) | library | None declared |
| [exercise-detail-single-session-point](exercise-detail-single-session-point.json) | library | `--ui-test-single-exercise-history` |
| [exercise-detail-stamina-accessibility](exercise-detail-stamina-accessibility.json) | library | `--ui-test-insights-dimensions --static-body -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityXXXL` |
| [exercise-detail-stamina-series](exercise-detail-stamina-series.json) | library | `--ui-test-insights-dimensions --static-body` |
| [exercise-detail-stamina](exercise-detail-stamina.json) | library | `--ui-test-insights-dimensions --static-body` |
| [exercise-detail-strength-building](exercise-detail-strength-building.json) | library | None declared |
| [exercise-detail-strength-slots-partial](exercise-detail-strength-slots-partial.json) | library | `--ui-test-single-exercise-history` |
| [exercise-detail-weekly-volume](exercise-detail-weekly-volume.json) | library | `--ui-test-weekly-volume --static-body` |
| [exercise-execution-bilateral-reps](exercise-execution-bilateral-reps.json) | library | None declared |
| [exercise-execution-conventional-deadlift](exercise-execution-conventional-deadlift.json) | library | `--static-body` |
| [exercise-execution-floor-touch-rdl](exercise-execution-floor-touch-rdl.json) | library | `--static-body` |
| [exercise-execution-isometric](exercise-execution-isometric.json) | library | None declared |
| [exercise-execution-single-leg-deadlift](exercise-execution-single-leg-deadlift.json) | library | `--static-body` |
| [exercise-execution-sumo-deadlift](exercise-execution-sumo-deadlift.json) | library | `--static-body` |
| [exercise-execution-trap-bar-deadlift](exercise-execution-trap-bar-deadlift.json) | library | `--static-body` |
| [exercise-execution-unilateral-reps](exercise-execution-unilateral-reps.json) | library | None declared |
| [exercise-picker-training-role-filters](exercise-picker-training-role-filters.json) | today | `--static-body` |
| [exercise-substitution-sheet](exercise-substitution-sheet.json) | today | `--ui-test-active-replaceable` |
| [history-calendar](history-calendar.json) | history | `-years --static-body` |
| [history-delete-workout](history-delete-workout.json) | history | `--seed-history --static-body -settings.weightUnit lb` |
| [history-edit-workout](history-edit-workout.json) | history | `--seed-history --static-body -settings.weightUnit lb` |
| [history-manual-log](history-manual-log.json) | history | `--static-body` |
| [history-log-print](history-log-print.json) | history | `--static-body` |
| [history-timing](history-timing.json) | history | `--seed-history --static-body -settings.weightUnit lb` |
| [history-edit-add-exercise](history-edit-add-exercise.json) | history | `--seed-history --static-body -settings.weightUnit lb` |
| [insights-accessibility](insights-accessibility.json) | insights | `--ui-test-insights-showcase -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL` |
| [insights-anatomy](insights-anatomy.json) | insights | `--ui-test-insights-showcase` |
| [insights-anatomy-zoom](insights-anatomy-zoom.json) (pinch in and out) | insights | `--ui-test-insights-showcase --static-body` |
| [insights-balance-shares](insights-balance-shares.json) | insights | `--ui-test-insights-showcase --static-body` |
| [insights-chapters](insights-chapters.json) | insights | `--ui-test-insights-showcase` |
| [insights-dimensions-building](insights-dimensions-building.json) | insights | `--ui-test-insights-empty-instruments` |
| [insights-empty](insights-empty.json) | history | None declared |
| [insights-exercise-mix](insights-exercise-mix.json) | insights | `--ui-test-insights-showcase` |
| [insights-hard-sets](insights-hard-sets.json) | insights | `--ui-test-insights-hard-sets` |
| [insights-load-rep-drivers](insights-load-rep-drivers.json) | insights | `--ui-test-insights-showcase` |
| [insights-movement-coverage-accessibility](insights-movement-coverage-accessibility.json) | insights | `--ui-test-insights-dimensions --static-body -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityXXXL` |
| [insights-movement-coverage](insights-movement-coverage.json) | insights | `--ui-test-insights-dimensions --static-body` |
| [insights-muscle-directness-accessibility](insights-muscle-directness-accessibility.json) | insights | `--ui-test-insights-dimensions --static-body -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityXXXL` |
| [insights-muscle-directness](insights-muscle-directness.json) | insights | `--ui-test-insights-dimensions --static-body` |
| [insights-muscle-focus](insights-muscle-focus.json) | insights | `--ui-test-insights-showcase` |
| [insights-muscle-primary](insights-muscle-primary.json) | insights | `--ui-test-insights-dimensions --static-body` |
| [insights-push-pull](insights-push-pull.json) | insights | `--ui-test-insights-showcase` |
| [insights-records](insights-records.json) | insights | `-years --static-body -settings.weightUnit kg` |
| [insights-records-scrolled](insights-records-scrolled.json) | insights | `-years --static-body -settings.weightUnit kg` |
| [insights-rhythm-cadence](insights-rhythm-cadence.json) | insights | `--ui-test-insights-dimensions --static-body` |
| [insights-shape-drillouts](insights-shape-drillouts.json) | insights | `--ui-test-insights-showcase` |
| [insights-showcase](insights-showcase.json) | insights | `--ui-test-insights-showcase` |
| [insights-strength-trend](insights-strength-trend.json) | insights | `--ui-test-insights-showcase --static-body` |
| [library-favorite-exercise](library-favorite-exercise.json) | library | `--static-body` |
| [library-first-visit-accessibility](library-first-visit-accessibility.json) | today | `--static-body -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL` |
| [library-first-visit-dark](library-first-visit-dark.json) | today | `--static-body -UIPreferredContentSizeCategoryName UICTContentSizeCategoryL` |
| [library-machine-chest-fly-dark](library-machine-chest-fly-dark.json) | library | `--static-body` |
| [library-rear-delt-search](library-rear-delt-search.json) | library | `--static-body -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL` |
| [library-search-cancellation-accessibility](library-search-cancellation-accessibility.json) | library | `--static-body -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL` |
| [library-search-cancellation-dark](library-search-cancellation-dark.json) | library | `--static-body --ui-test-template-starting-loads` |
| [library-search-matching-accessibility](library-search-matching-accessibility.json) | library | `--static-body -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL` |
| [library-search-matching-dark](library-search-matching-dark.json) | library | `--static-body` |
| [library-combined-filters](library-combined-filters.json) | library | `--static-body` |
| [library-training-role-filters](library-training-role-filters.json) | library | `--static-body` |
| [me-body-weight-log](me-body-weight-log.json) | me | `--ui-test-me-showcase --static-body -settings.weightUnit lb` |
| [me-accessibility](me-accessibility.json) | me | `--ui-test-me-showcase --static-body -settings.weightUnit lb -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL` |
| [me-empty](me-empty.json) | me | |
| [me-print](me-print.json) | me | `--ui-test-me-showcase --static-body -settings.weightUnit lb` |
| [me-print-first](me-print-first.json) | me | `--ui-test-single-exercise-history --static-body` |
| [me-print-return](me-print-return.json) | me | `--static-body` (preserves data; run immediately after me-print to compare impressions) |
| [me-print-years](me-print-years.json) | me | `-years --static-body` |
| [me-showcase](me-showcase.json) | me | `--ui-test-me-showcase --static-body -settings.weightUnit lb` |
| [onboarding-first-workout-accessibility](onboarding-first-workout-accessibility.json) | today | `--ui-test-onboarding -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL` |
| [onboarding-first-workout](onboarding-first-workout.json) | today | `--ui-test-onboarding` |
| [onboarding-immediate-start](onboarding-immediate-start.json) | today | `--ui-test-onboarding --static-body` |
| [receipt-live-summary-accessibility](receipt-live-summary-accessibility.json) | today | `--ui-test-active-partial --ui-test-receipt-summary --ui-test-widget-start-request --static-body -settings.weightUnit lb -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityXXXL` |
| [receipt-live-summary](receipt-live-summary.json) | today | `--ui-test-active-partial --ui-test-receipt-summary --ui-test-widget-start-request --static-body -settings.weightUnit lb` |
| [receipt-metric-parity](receipt-metric-parity.json) | today | `--ui-test-active-partial --ui-test-receipt-summary --ui-test-widget-start-request --static-body -settings.weightUnit lb` |
| [replace-active-exercise-blocked](replace-active-exercise-blocked.json) | today | `--ui-test-active-partial` |
| [replace-active-exercise](replace-active-exercise.json) | today | `--ui-test-active-replaceable` |
| [routine-individual-sets](routine-individual-sets.json) | today | `--static-body --ui-test-template-starting-loads -settings.weightUnit lb` |
| [routine-schedule-options](routine-schedule-options.json) | library | `--seed-templates --ui-test-strength-routine-builder --static-body` |
| [settings-preferences](settings-preferences.json) (rest timer sound persistence and reset menu) | me | `--static-body -settings.hapticsEnabled YES -settings.soundsEnabled YES` |
| [settings-export](settings-export.json) | me | `--seed-history --static-body` |
| [settings-export-empty](settings-export-empty.json) | me | `--static-body` |
| [settings-print](settings-print.json) | me | `--static-body` |
| [settings-reset](settings-reset.json) | me | `--seed-history --seed-templates --static-body` |
| [settings-reset-active](settings-reset-active.json) | me | `--ui-test-active-assistance --static-body` |
| [start-complete-rest](start-complete-rest.json) | today | `--ui-test-scheduled-template` |
| [strength-routine-builder-entry](strength-routine-builder-entry.json) | today | `--static-body` |
| [strength-routine-builder-insufficient-catalog](strength-routine-builder-insufficient-catalog.json) | library | `--ui-test-strength-routine-builder` |
| [strength-routine-builder-review](strength-routine-builder-review.json) | library | `--ui-test-strength-routine-builder` |
| [strength-routine-builder-unlimited-templates](strength-routine-builder-unlimited-templates.json) | library | `--seed-templates --ui-test-strength-routine-builder --static-body` |
| [strength-routine-builder](strength-routine-builder.json) | today | `--static-body` |
| [strength-routine-picker-contract](strength-routine-picker-contract.json) | library | `--ui-test-strength-routine-builder` |
| [template-editor-reorder](template-editor-reorder.json) | today | `--static-body --seed-templates -settings.weightUnit lb` |
| [template-first-load](template-first-load.json) | today | `--static-body --ui-test-template-starting-loads -settings.weightUnit lb` |
| [template-start-resume](template-start-resume.json) | today | `--static-body --seed-templates -settings.weightUnit lb` |
| [template-starting-loads-accessibility](template-starting-loads-accessibility.json) | today | `--static-body --ui-test-template-starting-loads -settings.weightUnit lb -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL` |
| [template-starting-loads-detail](template-starting-loads-detail.json) | today | `--ui-test-template-starting-loads --ui-test-remembered-template-load --static-body -settings.weightUnit lb` |
| [template-starting-loads-policy](template-starting-loads-policy.json) | today | `--static-body --ui-test-template-starting-loads -settings.weightUnit lb` |
| [template-starting-loads-today](template-starting-loads-today.json) | today | `--ui-test-template-starting-loads --ui-test-remembered-template-load --static-body -settings.weightUnit lb` |
| [template-starting-loads](template-starting-loads.json) | today | `--static-body --ui-test-template-starting-loads -settings.weightUnit lb` |
| [today-actions](today-actions.json) | today | `--static-body` |
| [today-hero-completed](today-hero-completed.json) | today | `--ui-test-scheduled-template --seed-history --static-body` |
| [today-hero-exercise-pager](today-hero-exercise-pager.json) | today | `--ui-test-scheduled-template --static-body` |
| [today-journal-accessibility](today-journal-accessibility.json) | today | `--seed-history --static-body` |
| [today-up-next](today-up-next.json) | today | `--ui-test-scheduled-template --static-body` |
| [widget-start-handoff](widget-start-handoff.json) | today | `--ui-test-scheduled-template --ui-test-widget-start-request` |
| [workout-load-comparison-live-accessibility](workout-load-comparison-live-accessibility.json) | today | `--ui-test-active-complete-summary --ui-test-widget-start-request --seed-history --static-body -settings.weightUnit lb -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityXXXL` |
| [workout-load-comparison-live](workout-load-comparison-live.json) | today | `--ui-test-active-complete-summary --ui-test-widget-start-request --seed-history --static-body -settings.weightUnit lb` |
| [workout-load-comparison](workout-load-comparison.json) | today | `--ui-test-active-complete-summary --ui-test-widget-start-request --seed-history --static-body -settings.weightUnit lb` |
| [years-templates](years-templates.json) | today | `-years --static-body` |
