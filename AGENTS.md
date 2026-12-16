<coding_guidelines>
# Vivobody

Vivobody is a native SwiftUI and SwiftData workout tracker for iOS. It stores data on the device, syncs it through the user's private iCloud database, and has no third-party runtime libraries.

## Setup (once per clone)
- `brew install pre-commit swiftformat baguette mobai-app/tap/simslim`, then `pre-commit install`. Without this, the commit hooks below do not run.
- Install Xcode in `/Applications`. The scripts select it themselves, so `xcode-select` and `sudo` are never needed.
- `Scripts/sim.sh doctor` checks the whole setup.

## Commands
- Build: `Scripts/build.sh` (incremental; about 2 seconds when nothing changed; prints only errors and warnings)
- UI check: `Scripts/verify.sh <scenario> [<scenario> ...]` (builds, runs the scenarios headless, then shuts the simulator down; scenarios are in `Scripts/verify_scenarios/`)
- Simulators: `Scripts/sim.sh status | down | reset | doctor`
- Run the app by hand: `Scripts/run.sh` (for a person: opens the app in Device Hub and leaves it open)
- Format: `swiftformat vivobody/ vivobodyWidgets/ VivoKit/Sources/`
- Open in Xcode: `open vivobody.xcodeproj` (schemes: `vivobody`, `vivobodyWidgets`)

## Build and simulator rules
A booted simulator runs about 100 processes and holds several GB of memory, so these rules keep the Mac usable:
- Build and run only through the scripts above. Do not call `xcodebuild`, `xcrun simctl boot`, or `open -a Simulator` yourself. A direct `xcodebuild` uses a second build cache, compiles every file for two architectures, and prints about 600 KB of log.
- Never leave a simulator booted. `verify.sh` shuts down the simulator it booted, also when it fails or is interrupted. Agents do not use `run.sh`. If anything else is still booted when you finish, run `Scripts/sim.sh down`.
- Run one build or verify at a time and wait for it to end. A second run waits for the first, so do not start runs in the background or in parallel.
- Pass every scenario you need to one `verify.sh` call. It builds once and boots once for all of them.
- The scripts use their own simulator, `vivobody iPhone 18 Pro`, with the unused system services turned off by `Scripts/simslim-profile.json`. Leave the other simulators alone.
- Keep the one build cache, `.verify/DerivedData`. Use `CLEAN_BUILD=1` only when the cache is broken.
- When a step fails for a reason outside the code (no runtime, a simulator that will not boot, a run that never ends), run `Scripts/sim.sh doctor`, then `Scripts/sim.sh reset`, and retry once. Do not repeat a failing command unchanged.

## Stack and tools
- Swift 6, SwiftUI, SwiftData, WidgetKit, ActivityKit.
- Xcode 27.2 and iOS 27.2 simulators. Use the latest Xcode and simulator version, and update this line when a new version ships.
- SwiftFormat and pre-commit. Baguette for headless UI checks. simslim to keep the simulator light.

## Layout
- `vivobody/` – app: `App/` (state, persistence, session), `Models/`, `Screens/`, `Components/`, `Resources/` (exercise catalog, body model, sounds)
- `vivobodyWidgets/` – widgets, Live Activity, and controls
- `VivoKit/` – Swift package with the contracts shared by the app and widgets
- `Scripts/` – `build.sh`, `verify.sh`, `run.sh`, `sim.sh`, the scenario runner, and the architecture and naming guardrails

## Rules
- Save through `context.saveOrRollback()` and show the user any error. A failed save then leaves the context clean and the user's edits on screen. Best-effort saves in seeders may use `try?`.
- Log through `AppDiagnostics`, without workout values, so logs never hold the user's training data.
- The app has one theme, dark. Do not add light-appearance variants or an appearance setting. Make controls 44pt or larger.
- Route session lifetime through `WorkoutSessionController`, and external actions (widgets, Live Activity, deep links) through `IncomingActionParser`, so the active workout has one owner.
- Keep every SwiftData model CloudKit-compatible: a default value or optional for each property, optional relationship back-pointers, no unique attributes. CloudKit rejects any other model. Release builds always sync, so every store write reaches the user's other devices. Scenario and other fixture launches stay local.
- Widgets only read snapshots and never write SwiftData. They run in a separate process that does not own the store.
- Do not write tests (unit, UI, or snapshot). The project is test-free; changes are checked with scenarios and the guardrails instead.
- Ask before adding a dependency, changing the SwiftData schema, or adding a sixth top-level tab. A schema change needs a new versioned schema and migration that reaches synced devices, and both of the others change the product.

## Verification
Verify once, when the change is complete, not after each edit:
- Logic, model, or persistence change with no visible effect: run `Scripts/build.sh` only.
- UI, navigation, or interaction change: run the relevant scenario with `Scripts/verify.sh <scenario>`. It also builds, so do not build first. It prints `PASS` or `FAIL` for each scenario. Inspect the screenshot and accessibility tree in `.verify/scenarios/<scenario>/`: `final.jpg` and `final-ui.json` after a pass, `failure.jpg`, `failure-ui.json`, and `actions.log` after a failure.
- The commit hooks run formatting and the guardrails.

## Git
- Commit format: imperative subject, for example `Add workout load comparison to workout receipts`.
- PR: explain the problem and the new behavior, list the checks you ran, and add screenshots for UI changes.

## More docs (read when relevant)
- `workout-app-principles.md` – product and UX rules
- `Scripts/verify_scenarios/README.md` – scenario format and which scenario to run
- `.agents/skills/typesafe-ai/SKILL.md` – AI features with TypeSafe
</coding_guidelines>
