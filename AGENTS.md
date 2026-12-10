<coding_guidelines>
# Vivobody

Vivobody is a native SwiftUI and SwiftData workout tracker for iOS. It stores data on the device, syncs it through the user's private iCloud database, and has no third-party runtime libraries.

## Setup (once per clone)
- `brew install pre-commit swiftformat baguette`, then `pre-commit install`. Without this, the commit hooks below do not run.
- `xcode-select -p` must point at Xcode, not the Command Line Tools, or `xcodebuild` fails.

## Commands
- Open: `open vivobody.xcodeproj` (schemes: `vivobody`, `vivobodyWidgets`)
- Build: `xcodebuild -scheme vivobody -destination 'generic/platform=iOS Simulator' build`
- Format: `swiftformat vivobody/ vivobodyWidgets/ VivoKit/Sources/`
- UI check: `SCENARIO=<name> Scripts/verify.sh` (scenarios are in `Scripts/verify_scenarios/`)

## Stack and tools
- Swift 6, SwiftUI, SwiftData, WidgetKit, ActivityKit.
- Xcode 27.2 and iOS 27.2 simulators. Use the latest Xcode and simulator version, and update this line when a new version ships.
- SwiftFormat and pre-commit. Baguette for headless UI checks.

## Layout
- `vivobody/` – app: `App/` (state, persistence, session), `Models/`, `Screens/`, `Components/`, `Store/` (paywall and `ProStore`), `Resources/` (exercise catalog, body model, sounds)
- `vivobodyWidgets/` – widgets, Live Activity, and controls
- `VivoKit/` – Swift package with the contracts shared by the app and widgets
- `Scripts/` – `verify.sh`, the scenario runner, and the architecture and naming guardrails

## Rules
- Save through `context.saveOrRollback()` and show the user any error. A failed save then leaves the context clean and the user's edits on screen. Best-effort saves in seeders may use `try?`.
- Log through `AppDiagnostics`, without workout values, so logs never hold the user's training data.
- Support light and dark appearance, and make controls 44pt or larger.
- Route session lifetime through `WorkoutSessionController`, and external actions (widgets, Live Activity, deep links) through `IncomingActionParser`, so the active workout has one owner.
- Keep every SwiftData model CloudKit-compatible: a default value or optional for each property, optional relationship back-pointers, no unique attributes. CloudKit rejects any other model. Release builds always sync, so every store write reaches the user's other devices. Scenario and other fixture launches stay local.
- Widgets only read snapshots and never write SwiftData. They run in a separate process that does not own the store.
- Do not write tests (unit, UI, or snapshot). The project is test-free; changes are checked with scenarios and the guardrails instead.
- Ask before adding a dependency, changing the SwiftData schema, or adding a sixth top-level tab. A schema change needs a new versioned schema and migration that reaches synced devices, and both of the others change the product.

## Verification
Verify once, when the change is complete, not after each edit:
- Logic, model, or persistence change with no visible effect: run an incremental build only.
- UI, navigation, or interaction change: run one relevant scenario with `SCENARIO=<name> Scripts/verify.sh`. It also builds, so do not build first. Inspect its screenshot and accessibility tree.
- Use `CLEAN_BUILD=1` only when the build cache is broken.
- The commit hooks run formatting and the guardrails.

## Git
- Commit format: imperative subject, for example `Add workout load comparison to workout receipts`.
- PR: explain the problem and the new behavior, list the checks you ran, and add screenshots for UI changes.

## More docs (read when relevant)
- `workout-app-principles.md` – product and UX rules
- `Scripts/verify_scenarios/README.md` – scenario format and which scenario to run
- `.agents/skills/typesafe-ai/SKILL.md` – AI features with TypeSafe
</coding_guidelines>
