# Exercise demo roadmap

**Next: 20 variants, starting with Hammer Curl, Front Raise and Chin-Up.** Reuse the existing movements, changing grip or path only where the catalog permits. Keep the shared Thermal figure and procedural playback.

## Coverage

The [coverage map](exercise-demo-coverage.md) assigns each of the 284 [catalog](vivobody/Resources/catalog.json) IDs to one wave. **13/284 (4.58%)** match [Demonstration](vivobody/Screens/Library/MovementJoints.swift), including all ten Core movements below. The other 271 retain text instructions.

| Wave | IDs | Cumulative if all pass | Work |
| --- | ---: | ---: | --- |
| Live | 13 | 13 | Preserve the three original demos and ten Core movements as references. |
| Variants | 20 | 33 | Prove reuse with Hammer Curl, Front Raise and Chin-Up before changing bench angles, support heights and cable attachments. |
| Bilateral | 114 | 147 | Remaining two-sided strength reps. Batch by support: free weights, floor, benches, then constrained equipment. |
| Independent | 90 | 237 | Remaining one-sided strength reps. Solve the working side, support side and any alternation separately. |
| Timed | 14 | 251 | Eleven sustained holds, two walking carries and one T-Y-W sequence. |
| Power | 29 | 280 | Separate takeoff, flight, landing, catch or release as applicable. Include partner timing for the supine chest pass. |
| Special | 4 | 284 | Individually review partner Copenhagen and Nordic support, flywheel restraints and wall handstand contacts. |

These are proposed work batches, not delivery estimates. Timed and Power take precedence over laterality. Special isolates four unusual strength setups. The 100 proposed motion groups are starting points for reuse, not 100 finished animations or a required solver count.

The catalog has 241 dynamic strength, 14 isometric strength and 29 power entries, including 107 unilateral entries overall. Do not filter to strength analytics. Of 284 entries, 100 lack a `pattern`. The 140 `familyID` values also cannot select a demo: `horizontal-press` mixes a moving body over fixed hands with a supported body moving weights. Even closely related deadlifts have different start and reversal rules.

## Core order and acceptance cues

The rig mirrors the arms and supports independent leg paths. Most demos repeat two phases over four seconds. Walking Lunge uses two alternating four-second steps with a pelvis-following camera. The bench press loop starts after unracking. Keep static holds and non-reversing motion out of the standard loop.

| Order | Exercise | What must be visible |
| ---: | --- | --- |
| 1 | Push-Up | Rotate the whole figure into a plank. Open palms stay planted slightly wider than shoulders, toes stay fixed and chest approaches the floor without hip sag. |
| 2 | Pull-Up | Fix both pronated hands to a shoulder-width bar. Move the body from straight elbows to chin above the bar, without swinging. |
| 3 | Romanian Deadlift | Use a straight barbell, not the reference recipe's dumbbells. Start standing, hinge with soft knees and reverse near mid-shin without floor contact. |
| 4 | Dumbbell Bent-Over Row | Hold the hinge still while inward-facing grips move to the lower torso. |
| 5 | Lateral Raise | Keep elbows nearly straight and stop both upper arms at shoulder height. |
| 6 | Standing Dumbbell Overhead Press | Start palms forward at shoulders. Finish with straight elbows and weights balanced overhead. |
| 7 | Barbell Bench Press | Align eyes under the racked bar on a flat bench. Plant feet and lower the shared bar to the lower chest. |
| 8 | Barbell Hip Thrust | Anchor upper back on a 35.5 cm bench. Keep the padded bar against the pelvis; finish at neutral hips and knees near 90°. |
| 9 | Straight-Bar Cable Triceps Pushdown | Maintain a taut line to a high pulley. Keep upper arms close and finish with elbows straight and bar clear of the torso. |
| 10 | Walking Lunge | Give each foot its own plant and swing timing. Carry two dumbbells through alternating steps without a feet-together pause or backward reset. |

## Reuse boundaries

- **Supports:** The 13 primary equipment tags omit secondary props. Elevated push-ups need a 30.48 cm platform under different contacts. The two step-ups use 21 cm and roughly 38 cm respectively. Plank Drag needs a movable load.
- **Grip and equipment:** The rig supports paired dumbbells, a seated chest press, a fixed pull-up bar, a moving barbell, a bench and rack, a hip thrust pad and bench, and a high cable with a straight handle. A goblet grip cups one vertical dumbbell. Smith rails, landmine pivots, trap-bar handle heights, sleds and machine pads each constrain different paths. Keep cable, band and suspension anchors separate from the moving grips or foot cradles.
- **Timing:** Distinguish active from passive hangs. Keep gait running for both carries. Hold T, Y and W for five seconds each. For power, author a reset instead of reversing a throw or landing.

## Gate for each catalog ID

1. Check setup, movement, endpoint, return, side and listed compensations against `execution`. Review both sides where applicable. Never enable a family by association.
2. Inspect contacts, joint paths and prop clearance at both endpoints, in between and across the loop seam. Match coaching and illustrative heat to the actual phases.
3. Run the relevant Library scenarios with `Scripts/verify.sh`. Check front, side, free rotation, pause, half speed, technique sheet, Reduce Motion and text fallback. Keep unverified IDs text-only.
4. For new rig or equipment costs, compare on the same device under matched playback. Suggested isolated-demo targets: 60 fps, under 150 MiB active, 220 MiB peak and 25% GPU. These are not whole-app budgets.
5. Move only verified IDs to Live. Reconcile the map against the raw catalog and exact runtime IDs after additions, renames or removals.
