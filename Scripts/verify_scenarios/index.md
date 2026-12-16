# Scenario directory

- Status: Inventory

Use the [feature map](README.md#choose-evidence-for-the-change) to choose a
flow, then inspect its JSON for assertions and steps. This table records the
initial launch only; later steps may navigate or relaunch with other settings.
An omitted appearance or accessibility option is not evidence of coverage.
Listing a scenario does not mean it has been run or its screenshots reviewed.

Scenario files: 256.

| Scenario | Initial tab | Initial launch arguments |
|---|---|---|
| [active-ab-wheel-no-load](active-ab-wheel-no-load.json) | today | `--ui-test-active-ab-wheel -settings.appearance dark` |
| [active-autosave-failure-alert](active-autosave-failure-alert.json) | today | `--ui-test-scheduled-template --ui-test-fail-workout-autosave` |
| [active-assistance](active-assistance.json) | today | `--ui-test-active-assistance -settings.appearance dark` |
| [active-completion-restoration](active-completion-restoration.json) | today | `--ui-test-completion-restoration -settings.weightUnit lb` |
| [active-duration](active-duration.json) | today | `--ui-test-active-bodyweight-duration -settings.appearance dark` |
| [active-finished-ledger-accessibility](active-finished-ledger-accessibility.json) | today | `--ui-test-active-finished-all --static-body -settings.weightUnit lb -settings.appearance dark -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityXXXL` |
| [active-finished-ledger-light](active-finished-ledger-light.json) | today | `--ui-test-active-finished-hold --static-body -settings.weightUnit lb -settings.appearance light` |
| [active-finished-ledger](active-finished-ledger.json) | today | `--ui-test-active-finished --static-body -settings.weightUnit lb -settings.appearance dark` |
| [active-no-load](active-no-load.json) | today | `--ui-test-active-no-load -settings.appearance dark` |
| [active-remove-exercise](active-remove-exercise.json) | today | `--ui-test-superset --static-body` |
| [active-resistance](active-resistance.json) | today | `--ui-test-active-band -settings.appearance dark` |
| [active-restoration](active-restoration.json) | today | `--ui-test-active-partial` |
| [active-superset-add-partner](active-superset-add-partner.json) | today | `--ui-test-active-replaceable --static-body` |
| [active-superset-completion](active-superset-completion.json) | today | `--ui-test-superset` |
| [active-zero-set-recovery](active-zero-set-recovery.json) | today | `--ui-test-active-zero-set` |
| [analytics-incremental-archive](analytics-incremental-archive.json) | today | `--ui-test-active-complete-summary --ui-test-widget-start-request --seed-history --static-body -settings.weightUnit lb -settings.appearance dark` |
| [archive-to-history](archive-to-history.json) | today | `--ui-test-active-partial --static-body` |
| [catalog-ab-wheel-expansion](catalog-ab-wheel-expansion.json) | library | `--static-body -settings.appearance dark` |
| [catalog-active-dead-hang](catalog-active-dead-hang.json) | library | `--static-body` |
| [catalog-adductor-coverage](catalog-adductor-coverage.json) | library | `--static-body -settings.appearance dark` |
| [catalog-adductor-machine-light](catalog-adductor-machine-light.json) | library | `--static-body -settings.appearance light` |
| [catalog-bodyweight-added-load-accessibility](catalog-bodyweight-added-load-accessibility.json) | library | `--static-body -settings.appearance dark -settings.weightUnit lb -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL` |
| [catalog-bodyweight-added-load-dark](catalog-bodyweight-added-load-dark.json) | library | `--static-body -settings.appearance dark -settings.weightUnit lb` |
| [catalog-bodyweight-added-load-light](catalog-bodyweight-added-load-light.json) | library | `--static-body -settings.appearance light -settings.weightUnit lb` |
| [catalog-boxing-press-batch-accessibility](catalog-boxing-press-batch-accessibility.json) | library | `--static-body -settings.appearance dark -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityXXXL` |
| [catalog-common-machines-light](catalog-common-machines-light.json) | library | `--static-body -settings.appearance light` |
| [catalog-common-machines](catalog-common-machines.json) | library | `--static-body -settings.appearance dark` |
| [catalog-comprehensive-expansion](catalog-comprehensive-expansion.json) | library | `--static-body -settings.appearance dark` |
| [catalog-concise-names-dark](catalog-concise-names-dark.json) | library | `--static-body -settings.appearance dark` |
| [catalog-concise-names-light](catalog-concise-names-light.json) | library | `--static-body -settings.appearance light` |
| [catalog-copy-cleanup-accessibility](catalog-copy-cleanup-accessibility.json) | library | `--static-body -settings.appearance light -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL` |
| [catalog-copy-cleanup-dark](catalog-copy-cleanup-dark.json) | library | `--static-body -settings.appearance dark` |
| [catalog-copy-cleanup-light](catalog-copy-cleanup-light.json) | library | `--static-body -settings.appearance light` |
| [catalog-core-strength-expansion](catalog-core-strength-expansion.json) | library | `--static-body -settings.appearance dark` |
| [catalog-essential-hold](catalog-essential-hold.json) | library | None declared |
| [catalog-everyday-good-morning](catalog-everyday-good-morning.json) | library | `--static-body -settings.appearance dark` |
| [catalog-everyday-landmine-press-accessibility](catalog-everyday-landmine-press-accessibility.json) | library | `--static-body -settings.appearance dark -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityXXXL` |
| [catalog-everyday-landmine-press-light](catalog-everyday-landmine-press-light.json) | library | `--static-body -settings.appearance light` |
| [catalog-exercise-consolidation-dark](catalog-exercise-consolidation-dark.json) | library | `--static-body -settings.appearance dark` |
| [catalog-exercise-consolidation-light](catalog-exercise-consolidation-light.json) | library | `--static-body -settings.appearance light` |
| [catalog-forearm-development](catalog-forearm-development.json) | today | `--ui-test-forearm-development --static-body -settings.appearance dark` |
| [catalog-forearm-stabilizers](catalog-forearm-stabilizers.json) | library | `--static-body -settings.appearance dark` |
| [catalog-goblet-squat-to-press-light](catalog-goblet-squat-to-press-light.json) | library | `--static-body -settings.appearance light` |
| [catalog-high-plank-dark-accessibility](catalog-high-plank-dark-accessibility.json) | library | `--static-body -settings.appearance dark -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL` |
| [catalog-high-plank-light](catalog-high-plank-light.json) | library | `--static-body -settings.appearance light -UIPreferredContentSizeCategoryName UICTContentSizeCategoryL` |
| [catalog-horizontal-leg-press](catalog-horizontal-leg-press.json) | library | `--static-body -settings.appearance dark` |
| [catalog-jump-rope-dark-accessibility](catalog-jump-rope-dark-accessibility.json) | library | `--static-body -settings.appearance dark -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL` |
| [catalog-jump-rope-light](catalog-jump-rope-light.json) | library | `--static-body -settings.appearance light -UIPreferredContentSizeCategoryName UICTContentSizeCategoryL` |
| [catalog-landmine-rotation-light](catalog-landmine-rotation-light.json) | library | `--static-body -settings.appearance light` |
| [catalog-landmine-squat-light](catalog-landmine-squat-light.json) | library | `--static-body -settings.appearance light` |
| [catalog-landmine-squat-to-press-accessibility-dark](catalog-landmine-squat-to-press-accessibility-dark.json) | library | `--static-body -settings.appearance dark -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL` |
| [catalog-lateral-plank-walk-light](catalog-lateral-plank-walk-light.json) | library | `--static-body -settings.appearance light` |
| [catalog-lunge-curation-light](catalog-lunge-curation-light.json) | library | `--static-body -settings.appearance light` |
| [catalog-machine-expansion](catalog-machine-expansion.json) | library | `--static-body -settings.appearance dark` |
| [catalog-machine-first-wave-assisted-dip](catalog-machine-first-wave-assisted-dip.json) | library | `--static-body -settings.appearance dark` |
| [catalog-machine-preacher-curl](catalog-machine-preacher-curl.json) | library | `--static-body -settings.appearance dark` |
| [catalog-machine-second-wave](catalog-machine-second-wave.json) | library | `--static-body -settings.appearance dark` |
| [catalog-magnus-extension](catalog-magnus-extension.json) | library | `--static-body -settings.appearance dark` |
| [catalog-medicine-ball-power](catalog-medicine-ball-power.json) | library | `--static-body -settings.appearance dark` |
| [catalog-mobility-fire-hydrant](catalog-mobility-fire-hydrant.json) | library | `--static-body -settings.appearance dark` |
| [catalog-mobility-glute-hip-accessibility-light](catalog-mobility-glute-hip-accessibility-light.json) | library | `--static-body -settings.appearance light -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL` |
| [catalog-mobility-glute-hip](catalog-mobility-glute-hip.json) | library | `--static-body -settings.appearance dark` |
| [catalog-mobility-prisoner-reach](catalog-mobility-prisoner-reach.json) | library | `--static-body -settings.appearance dark` |
| [catalog-must-have-expansion](catalog-must-have-expansion.json) | library | `--static-body -settings.appearance dark` |
| [catalog-nordic-curl](catalog-nordic-curl.json) | library | `--static-body` |
| [catalog-plank-alias-search-accessibility](catalog-plank-alias-search-accessibility.json) | library | `--static-body -settings.appearance light -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL` |
| [catalog-plank-drag-active-weight](catalog-plank-drag-active-weight.json) | today | `--static-body -settings.appearance dark -settings.weightUnit kg` |
| [catalog-plank-drag-dark-accessibility](catalog-plank-drag-dark-accessibility.json) | library | `--static-body -settings.appearance dark -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL` |
| [catalog-plank-drag-light](catalog-plank-drag-light.json) | library | `--static-body -settings.appearance light -UIPreferredContentSizeCategoryName UICTContentSizeCategoryL` |
| [catalog-plank-knee-touch-dark](catalog-plank-knee-touch-dark.json) | library | `--static-body -settings.appearance dark` |
| [catalog-plank-row-accessibility](catalog-plank-row-accessibility.json) | library | `--static-body -settings.appearance light -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL` |
| [catalog-plank-row-dark](catalog-plank-row-dark.json) | library | `--static-body -settings.appearance dark` |
| [catalog-plank-row-light](catalog-plank-row-light.json) | library | `--static-body -settings.appearance light` |
| [catalog-plank-shoulder-tap-light](catalog-plank-shoulder-tap-light.json) | library | `--static-body -settings.appearance light` |
| [catalog-plyometric-box-jump-dark](catalog-plyometric-box-jump-dark.json) | library | `--static-body -settings.appearance dark` |
| [catalog-plyometric-skater-jump-light-accessibility](catalog-plyometric-skater-jump-light-accessibility.json) | library | `--static-body -settings.appearance light -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityXXXL` |
| [catalog-pull-kettlebell-row-rotate-dark](catalog-pull-kettlebell-row-rotate-dark.json) | library | `--static-body -settings.appearance dark` |
| [catalog-pull-prone-tyws-accessibility](catalog-pull-prone-tyws-accessibility.json) | library | `--static-body -settings.appearance light -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL` |
| [catalog-pull-single-arm-bent-over-row-light](catalog-pull-single-arm-bent-over-row-light.json) | library | `--static-body -settings.appearance light` |
| [catalog-pull-speed-pull-up-dark](catalog-pull-speed-pull-up-dark.json) | library | `--static-body -settings.appearance dark` |
| [catalog-requested-gaps-accessibility](catalog-requested-gaps-accessibility.json) | library | `--static-body -settings.appearance dark -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityXXXL` |
| [catalog-requested-gaps-light](catalog-requested-gaps-light.json) | library | `--static-body -settings.appearance light` |
| [catalog-requested-gaps](catalog-requested-gaps.json) | library | `--static-body -settings.appearance dark` |
| [catalog-russian-twist-accessibility](catalog-russian-twist-accessibility.json) | library | `--static-body -settings.appearance dark -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL` |
| [catalog-russian-twist](catalog-russian-twist.json) | library | `--static-body -settings.appearance dark` |
| [catalog-second-wave-bicycle-crunch](catalog-second-wave-bicycle-crunch.json) | library | `--static-body -settings.appearance dark` |
| [catalog-second-wave-front-raise-accessibility](catalog-second-wave-front-raise-accessibility.json) | library | `--static-body -settings.appearance dark -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityXXXL` |
| [catalog-second-wave-glute-bridge-light](catalog-second-wave-glute-bridge-light.json) | library | `--static-body -settings.appearance light` |
| [catalog-single-leg-landmine-accessibility-dark](catalog-single-leg-landmine-accessibility-dark.json) | library | `--static-body -settings.appearance dark -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL` |
| [catalog-single-leg-six-light](catalog-single-leg-six-light.json) | library | `--static-body -settings.appearance light` |
| [catalog-six-bird-dog](catalog-six-bird-dog.json) | library | `--static-body -settings.appearance dark` |
| [catalog-six-cable-pallof-press](catalog-six-cable-pallof-press.json) | library | `--static-body -settings.appearance light` |
| [catalog-six-dead-bug](catalog-six-dead-bug.json) | library | `--static-body -settings.appearance light` |
| [catalog-six-landmine-t-bar-row](catalog-six-landmine-t-bar-row.json) | library | `--static-body -settings.appearance dark` |
| [catalog-six-leg-press-calf-raise](catalog-six-leg-press-calf-raise.json) | library | `--static-body -settings.appearance dark` |
| [catalog-six-standing-dumbbell-calf-raise](catalog-six-standing-dumbbell-calf-raise.json) | library | `--static-body -settings.appearance light` |
| [catalog-swiss-ball-stir-the-pot-light](catalog-swiss-ball-stir-the-pot-light.json) | library | `--static-body -settings.appearance light` |
| [catalog-tfl-compound-development](catalog-tfl-compound-development.json) | today | `--ui-test-tfl-development --static-body -settings.appearance light -UIPreferredContentSizeCategoryName UICTContentSizeCategoryL` |
| [catalog-tfl-coverage](catalog-tfl-coverage.json) | library | `--static-body -settings.appearance dark` |
| [catalog-trap-bar-squat-light](catalog-trap-bar-squat-light.json) | library | `--static-body -settings.appearance light` |
| [catalog-triceps-consolidation-accessibility](catalog-triceps-consolidation-accessibility.json) | library | `--static-body -settings.appearance light -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL` |
| [catalog-triceps-consolidation-dark](catalog-triceps-consolidation-dark.json) | library | `--static-body -settings.appearance dark` |
| [catalog-triceps-consolidation-light](catalog-triceps-consolidation-light.json) | library | `--static-body -settings.appearance light` |
| [catalog-trx-chest-press-accessibility](catalog-trx-chest-press-accessibility.json) | library | `--static-body -settings.appearance light -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL` |
| [catalog-trx-suspended-plank-dark](catalog-trx-suspended-plank-dark.json) | library | `--static-body -settings.appearance dark` |
| [catalog-trx-suspended-push-up-light](catalog-trx-suspended-push-up-light.json) | library | `--static-body -settings.appearance light` |
| [catalog-trx-triceps-press-accessibility](catalog-trx-triceps-press-accessibility.json) | library | `--static-body -settings.appearance light -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL` |
| [catalog-upper-body-curls](catalog-upper-body-curls.json) | library | `--static-body -settings.appearance light -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL` |
| [catalog-upper-body-flyes](catalog-upper-body-flyes.json) | library | `--static-body -settings.appearance dark` |
| [catalog-upper-body-triceps](catalog-upper-body-triceps.json) | library | `--static-body -settings.appearance light` |
| [cloud-restore-history-light](cloud-restore-history-light.json) | history | `--ui-test-cloud-restore searching -settings.appearance light` |
| [cloud-restore-onboarding-light](cloud-restore-onboarding-light.json) | today | `--ui-test-onboarding --ui-test-cloud-restore restoring -settings.appearance light` |
| [cloud-restore-onboarding](cloud-restore-onboarding.json) | today | `--ui-test-onboarding --ui-test-cloud-restore restoring -settings.appearance dark` |
| [cloud-restore-today-restored](cloud-restore-today-restored.json) | today | `--static-body --ui-test-cloud-restore restored -settings.appearance dark` |
| [custom-exercise-assistance](custom-exercise-assistance.json) | library | `--ui-test-custom-exercise-editor -settings.appearance dark` |
| [custom-exercise-type](custom-exercise-type.json) | library | `--ui-test-custom-exercise-editor -settings.appearance dark` |
| [deep-link-insights](deep-link-insights.json) | today | None declared |
| [duo-active-split-accessibility](duo-active-split-accessibility.json) | today | `--ui-test-active-bodyweight-duration --static-body -settings.appearance dark -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL` |
| [duo-active-split-light](duo-active-split-light.json) | today | `--ui-test-scheduled-template --static-body -settings.weightUnit lb -settings.appearance light` |
| [duo-active-split](duo-active-split.json) | today | `--ui-test-active-partial --static-body -settings.weightUnit lb -settings.appearance dark` |
| [duo-history-empty](duo-history-empty.json) | history | `--static-body -settings.weightUnit lb -settings.appearance dark` |
| [duo-history-split-accessibility](duo-history-split-accessibility.json) | history | `--seed-history --static-body -settings.weightUnit lb -settings.appearance dark -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL` |
| [duo-history-split-light](duo-history-split-light.json) | history | `--static-body -settings.weightUnit lb -settings.appearance light` |
| [duo-history-split](duo-history-split.json) | history | `--seed-history --static-body -settings.weightUnit lb -settings.appearance dark` |
| [duo-insights-columns-accessibility](duo-insights-columns-accessibility.json) | insights | `--ui-test-insights-showcase -settings.appearance dark -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL` |
| [duo-insights-columns-light](duo-insights-columns-light.json) | insights | `--ui-test-insights-showcase -settings.appearance light` |
| [duo-insights-columns](duo-insights-columns.json) | insights | `--ui-test-insights-showcase -settings.appearance dark` |
| [duo-insights-empty](duo-insights-empty.json) | history | `--static-body -settings.appearance dark` |
| [duo-insights-stamina-series](duo-insights-stamina-series.json) | insights | `--ui-test-insights-dimensions --static-body -settings.appearance dark` |
| [duo-library-split-accessibility](duo-library-split-accessibility.json) | library | `--ui-test-template-starting-loads --static-body -settings.weightUnit lb -settings.appearance dark -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL` |
| [duo-library-split-light](duo-library-split-light.json) | library | `--ui-test-template-starting-loads --static-body -settings.weightUnit lb -settings.appearance light` |
| [duo-library-split](duo-library-split.json) | library | `--ui-test-template-starting-loads --static-body -settings.weightUnit lb -settings.appearance dark` |
| [duo-library-templates-empty-light](duo-library-templates-empty-light.json) | today | `--static-body -settings.weightUnit lb -settings.appearance light` |
| [duo-library-templates-empty](duo-library-templates-empty.json) | today | `--static-body -settings.weightUnit lb -settings.appearance dark` |
| [duo-me-pairs-light](duo-me-pairs-light.json) | me | `--ui-test-me-showcase --static-body -settings.weightUnit lb -settings.appearance light` |
| [duo-me-pairs](duo-me-pairs.json) | me | `--ui-test-me-showcase --static-body -settings.weightUnit lb -settings.appearance dark` |
| [duo-settings-pairs-light](duo-settings-pairs-light.json) | me | `--static-body -settings.weightUnit lb -settings.appearance light` |
| [duo-settings-pairs](duo-settings-pairs.json) | me | `--static-body -settings.weightUnit lb -settings.appearance dark` |
| [duo-today-split-accessibility](duo-today-split-accessibility.json) | today | `--ui-test-scheduled-template --seed-history --static-body -settings.weightUnit lb -settings.appearance dark -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL` |
| [duo-today-split-light](duo-today-split-light.json) | today | `--static-body -settings.weightUnit lb -settings.appearance light` |
| [duo-today-split](duo-today-split.json) | today | `--ui-test-scheduled-template --seed-history --static-body -settings.weightUnit lb -settings.appearance dark` |
| [exercise-comparison-active-workout-hidden](exercise-comparison-active-workout-hidden.json) | today | `--ui-test-active-partial --static-body` |
| [exercise-comparison-picker-filters-accessibility](exercise-comparison-picker-filters-accessibility.json) | library | `-UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL` |
| [exercise-comparison-picker-filters-light](exercise-comparison-picker-filters-light.json) | library | `-settings.appearance light` |
| [exercise-comparison-picker-filters](exercise-comparison-picker-filters.json) | library | None declared |
| [exercise-comparison-unrestricted](exercise-comparison-unrestricted.json) | library | `--static-body` |
| [exercise-comparison](exercise-comparison.json) | library | `--static-body` |
| [exercise-detail-dormant-chart](exercise-detail-dormant-chart.json) | library | None declared |
| [exercise-detail-effort](exercise-detail-effort.json) | library | `--ui-test-insights-dimensions --static-body` |
| [exercise-detail-hero](exercise-detail-hero.json) | library | None declared |
| [exercise-detail-isolation-role](exercise-detail-isolation-role.json) | library | None declared |
| [exercise-detail-movement](exercise-detail-movement.json) | library | None declared |
| [exercise-detail-single-session-point](exercise-detail-single-session-point.json) | library | `--ui-test-single-exercise-history` |
| [exercise-detail-stamina-accessibility](exercise-detail-stamina-accessibility.json) | library | `--ui-test-insights-dimensions --static-body -settings.appearance light -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityXXXL` |
| [exercise-detail-stamina-light](exercise-detail-stamina-light.json) | library | `--ui-test-insights-dimensions --static-body -settings.appearance light` |
| [exercise-detail-stamina-locked](exercise-detail-stamina-locked.json) | library | `--ui-test-insights-dimensions --static-body` |
| [exercise-detail-stamina-series](exercise-detail-stamina-series.json) | library | `--ui-test-insights-dimensions --static-body` |
| [exercise-detail-stamina](exercise-detail-stamina.json) | library | `--ui-test-insights-dimensions --static-body` |
| [exercise-detail-strength-building](exercise-detail-strength-building.json) | library | None declared |
| [exercise-detail-strength-slots-partial](exercise-detail-strength-slots-partial.json) | library | `--ui-test-single-exercise-history` |
| [exercise-detail-locked](exercise-detail-locked.json) | library | `--ui-test-weekly-volume --static-body` (free) |
| [exercise-detail-weekly-volume](exercise-detail-weekly-volume.json) | library | `--ui-test-weekly-volume --static-body` |
| [exercise-execution-bilateral-reps](exercise-execution-bilateral-reps.json) | library | None declared |
| [exercise-execution-conventional-deadlift](exercise-execution-conventional-deadlift.json) | library | `--static-body -settings.appearance dark` |
| [exercise-execution-floor-touch-rdl](exercise-execution-floor-touch-rdl.json) | library | `--static-body` |
| [exercise-execution-isometric](exercise-execution-isometric.json) | library | None declared |
| [exercise-execution-single-leg-deadlift](exercise-execution-single-leg-deadlift.json) | library | `--static-body -settings.appearance dark` |
| [exercise-execution-sumo-deadlift](exercise-execution-sumo-deadlift.json) | library | `--static-body -settings.appearance dark` |
| [exercise-execution-trap-bar-deadlift](exercise-execution-trap-bar-deadlift.json) | library | `--static-body -settings.appearance dark` |
| [exercise-execution-unilateral-reps](exercise-execution-unilateral-reps.json) | library | None declared |
| [exercise-picker-training-role-filters](exercise-picker-training-role-filters.json) | today | `--static-body` |
| [exercise-substitution-sheet](exercise-substitution-sheet.json) | today | `--ui-test-active-replaceable` |
| [history-delete-workout](history-delete-workout.json) | history | `--seed-history --static-body -settings.weightUnit lb -settings.appearance dark` |
| [history-edit-workout](history-edit-workout.json) | history | `--seed-history --static-body -settings.weightUnit lb -settings.appearance dark` |
| [history-edit-workout-light](history-edit-workout-light.json) | history | `--seed-history --static-body -settings.weightUnit lb -settings.appearance light` |
| [history-edit-add-exercise](history-edit-add-exercise.json) | history | `--seed-history --static-body -settings.weightUnit lb -settings.appearance dark` |
| [insights-accessibility](insights-accessibility.json) | insights | `--ui-test-insights-showcase -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL` |
| [insights-anatomy](insights-anatomy.json) | insights | `--ui-test-insights-showcase` |
| [insights-anatomy-zoom](insights-anatomy-zoom.json) | insights | `--ui-test-insights-showcase --static-body` |
| [insights-balance-shares](insights-balance-shares.json) | insights | `--ui-test-insights-showcase --static-body` |
| [insights-chapters](insights-chapters.json) | insights | `--ui-test-insights-showcase` |
| [insights-dimensions-building](insights-dimensions-building.json) | insights | `--ui-test-insights-empty-instruments` |
| [insights-empty](insights-empty.json) | history | None declared |
| [insights-hard-sets](insights-hard-sets.json) | insights | `--ui-test-insights-hard-sets` |
| [insights-load-rep-drivers](insights-load-rep-drivers.json) | insights | `--ui-test-insights-showcase` |
| [insights-locked](insights-locked.json) | insights | `--ui-test-insights-showcase --ui-test-lock-insights` (free) |
| [insights-movement-coverage-accessibility](insights-movement-coverage-accessibility.json) | insights | `--ui-test-insights-dimensions --static-body -settings.appearance light -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityXXXL` |
| [insights-movement-coverage-light](insights-movement-coverage-light.json) | insights | `--ui-test-insights-dimensions --static-body -settings.appearance light` |
| [insights-movement-coverage](insights-movement-coverage.json) | insights | `--ui-test-insights-dimensions --static-body` |
| [insights-muscle-directness-accessibility](insights-muscle-directness-accessibility.json) | insights | `--ui-test-insights-dimensions --static-body -settings.appearance light -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityXXXL` |
| [insights-muscle-directness-light](insights-muscle-directness-light.json) | insights | `--ui-test-insights-dimensions --static-body -settings.appearance light` |
| [insights-muscle-directness](insights-muscle-directness.json) | insights | `--ui-test-insights-dimensions --static-body` |
| [insights-muscle-focus](insights-muscle-focus.json) | insights | `--ui-test-insights-showcase` (free) |
| [insights-muscle-primary](insights-muscle-primary.json) | insights | `--ui-test-insights-dimensions --static-body` |
| [insights-push-pull](insights-push-pull.json) | insights | `--ui-test-insights-showcase` |
| [insights-rhythm-cadence](insights-rhythm-cadence.json) | insights | `--ui-test-insights-dimensions --static-body` |
| [insights-shape-drillouts](insights-shape-drillouts.json) | insights | `--ui-test-insights-showcase` |
| [insights-showcase](insights-showcase.json) | insights | `--ui-test-insights-showcase` |
| [insights-stamina-accessibility](insights-stamina-accessibility.json) | insights | `--ui-test-insights-dimensions --static-body -settings.appearance light -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityXXXL` |
| [insights-stamina-held-back](insights-stamina-held-back.json) | insights | `--ui-test-insights-dimensions --static-body` |
| [insights-stamina-light](insights-stamina-light.json) | insights | `--ui-test-insights-dimensions --static-body -settings.appearance light` |
| [insights-stamina-series-accessibility](insights-stamina-series-accessibility.json) | insights | `--ui-test-insights-dimensions --static-body -settings.appearance light -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityXXXL` |
| [insights-stamina-series-light](insights-stamina-series-light.json) | insights | `--ui-test-insights-dimensions --static-body -settings.appearance light` |
| [insights-stamina-series](insights-stamina-series.json) | insights | `--ui-test-insights-dimensions --static-body` |
| [insights-stamina](insights-stamina.json) | insights | `--ui-test-insights-dimensions --static-body` |
| [library-favorite-exercise](library-favorite-exercise.json) | library | `--static-body` |
| [library-first-visit-accessibility-light](library-first-visit-accessibility-light.json) | today | `--static-body -settings.appearance light -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL` |
| [library-first-visit-dark](library-first-visit-dark.json) | today | `--static-body -settings.appearance dark -UIPreferredContentSizeCategoryName UICTContentSizeCategoryL` |
| [library-machine-chest-fly-dark](library-machine-chest-fly-dark.json) | library | `--static-body -settings.appearance dark` |
| [library-rear-delt-search-light](library-rear-delt-search-light.json) | library | `--static-body -settings.appearance light -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL` |
| [library-search-cancellation-accessibility-light](library-search-cancellation-accessibility-light.json) | library | `--static-body -settings.appearance light -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL` |
| [library-search-cancellation-dark](library-search-cancellation-dark.json) | library | `--static-body -settings.appearance dark --ui-test-template-starting-loads` |
| [library-search-matching-accessibility-light](library-search-matching-accessibility-light.json) | library | `--static-body -settings.appearance light -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL` |
| [library-search-matching-dark](library-search-matching-dark.json) | library | `--static-body -settings.appearance dark` |
| [library-combined-filters](library-combined-filters.json) | library | `--static-body` |
| [library-training-role-filters](library-training-role-filters.json) | library | `--static-body` |
| [me-body-weight-log](me-body-weight-log.json) | me | `--ui-test-me-showcase --static-body -settings.weightUnit lb` |
| [me-showcase](me-showcase.json) | me | `--ui-test-me-showcase --static-body -settings.weightUnit lb` |
| [onboarding-first-workout-accessibility](onboarding-first-workout-accessibility.json) | today | `--ui-test-onboarding -settings.appearance dark -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL` |
| [onboarding-first-workout-light](onboarding-first-workout-light.json) | today | `--ui-test-onboarding -settings.appearance light` |
| [onboarding-first-workout](onboarding-first-workout.json) | today | `--ui-test-onboarding -settings.appearance dark` |
| [onboarding-immediate-start](onboarding-immediate-start.json) | today | `--ui-test-onboarding --static-body -settings.appearance dark` |
| [receipt-live-summary-accessibility](receipt-live-summary-accessibility.json) | today | `--ui-test-active-partial --ui-test-receipt-summary --ui-test-widget-start-request --static-body -settings.weightUnit lb -settings.appearance dark -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityXXXL` |
| [receipt-live-summary-light](receipt-live-summary-light.json) | today | `--ui-test-active-partial --ui-test-receipt-summary --ui-test-widget-start-request --static-body -settings.weightUnit lb -settings.appearance light` |
| [receipt-live-summary](receipt-live-summary.json) | today | `--ui-test-active-partial --ui-test-receipt-summary --ui-test-widget-start-request --static-body -settings.weightUnit lb -settings.appearance dark` |
| [receipt-metric-parity](receipt-metric-parity.json) | today | `--ui-test-active-partial --ui-test-receipt-summary --ui-test-widget-start-request --static-body -settings.weightUnit lb -settings.appearance dark` |
| [replace-active-exercise-blocked](replace-active-exercise-blocked.json) | today | `--ui-test-active-partial` |
| [replace-active-exercise](replace-active-exercise.json) | today | `--ui-test-active-replaceable` |
| [settings-preferences](settings-preferences.json) | me | `--static-body -settings.hapticsEnabled YES -settings.soundsEnabled YES` |
| [settings-restore-purchases-light](settings-restore-purchases-light.json) | me | `--static-body --no-iap -settings.appearance light` (free) |
| [settings-restore-purchases](settings-restore-purchases.json) | me | `--static-body --no-iap -settings.appearance dark` (free) |
| [start-complete-rest](start-complete-rest.json) | today | `--ui-test-scheduled-template` |
| [strength-routine-builder-hidden](strength-routine-builder-hidden.json) | today | `--static-body --static-body` |
| [strength-routine-builder-insufficient-catalog](strength-routine-builder-insufficient-catalog.json) | library | `--ui-test-strength-routine-builder` |
| [strength-routine-builder-review](strength-routine-builder-review.json) | library | `--ui-test-strength-routine-builder` |
| [strength-routine-builder-unlimited-templates](strength-routine-builder-unlimited-templates.json) | library | `--seed-templates --ui-test-strength-routine-builder --static-body` |
| [strength-routine-builder](strength-routine-builder.json) | library | `--ui-test-strength-routine-builder` |
| [strength-routine-picker-contract](strength-routine-picker-contract.json) | library | `--ui-test-strength-routine-builder` |
| [template-editor-reorder](template-editor-reorder.json) | today | `--static-body --seed-templates -settings.appearance dark -settings.weightUnit lb` |
| [template-first-load](template-first-load.json) | today | `--static-body --ui-test-template-starting-loads -settings.appearance dark -settings.weightUnit lb` |
| [template-start-resume-light](template-start-resume-light.json) | today | `--static-body --seed-templates -settings.appearance light -settings.weightUnit lb` |
| [template-start-resume](template-start-resume.json) | today | `--static-body --seed-templates -settings.appearance dark -settings.weightUnit lb` |
| [template-starting-loads-accessibility](template-starting-loads-accessibility.json) | today | `--static-body --ui-test-template-starting-loads -settings.appearance dark -settings.weightUnit lb -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityL` |
| [template-starting-loads-detail](template-starting-loads-detail.json) | today | `--ui-test-template-starting-loads --ui-test-remembered-template-load --static-body -settings.appearance dark -settings.weightUnit lb` |
| [template-starting-loads-light](template-starting-loads-light.json) | today | `--static-body --ui-test-template-starting-loads -settings.appearance light -settings.weightUnit lb` |
| [template-starting-loads-today](template-starting-loads-today.json) | today | `--ui-test-template-starting-loads --ui-test-remembered-template-load --static-body -settings.appearance dark -settings.weightUnit lb` |
| [template-starting-loads](template-starting-loads.json) | today | `--static-body --ui-test-template-starting-loads -settings.appearance dark -settings.weightUnit lb` |
| [today-actions](today-actions.json) | today | `--static-body` |
| [today-journal-accessibility](today-journal-accessibility.json) | today | `--seed-history --static-body` |
| [today-up-next](today-up-next.json) | today | `--ui-test-scheduled-template --static-body` |
| [widget-start-handoff](widget-start-handoff.json) | today | `--ui-test-scheduled-template --ui-test-widget-start-request` |
| [workout-load-comparison-live-accessibility](workout-load-comparison-live-accessibility.json) | today | `--ui-test-active-complete-summary --ui-test-widget-start-request --seed-history --static-body -settings.weightUnit lb -settings.appearance dark -UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityXXXL` |
| [workout-load-comparison-live-light](workout-load-comparison-live-light.json) | today | `--ui-test-active-complete-summary --ui-test-widget-start-request --seed-history --static-body -settings.weightUnit lb -settings.appearance light` |
| [workout-load-comparison-live](workout-load-comparison-live.json) | today | `--ui-test-active-complete-summary --ui-test-widget-start-request --seed-history --static-body -settings.weightUnit lb -settings.appearance dark` |
| [workout-load-comparison](workout-load-comparison.json) | today | `--ui-test-active-complete-summary --ui-test-widget-start-request --seed-history --static-body -settings.weightUnit lb -settings.appearance dark` |
| [years-templates](years-templates.json) | today | `-years --static-body -settings.appearance light` |
