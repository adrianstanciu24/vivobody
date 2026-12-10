//
//  DebugSeedCoordinator.swift
//  vivobody
//
//  Executes already-parsed DEBUG fixture steps in their original global order.
//  Individual seed families retain ownership of construction and idempotence.
//

import Foundation
import SwiftData

#if DEBUG

    @MainActor
    enum DebugSeedCoordinator {
        /// Returns the App Intent actions the steps request, in step order.
        /// AppRoot sends them through AppIntentRouter so they take the same
        /// queued path as a real intent.
        @discardableResult
        static func seedLaunchFixtures(
            _ steps: [DebugLaunchStep],
            in context: ModelContext
        ) -> [IncomingAction] {
            var intentActions: [IncomingAction] = []
            for step in steps {
                if seedSpecialFixture(step, in: context) {
                    continue
                }
                if DebugActiveWorkoutSeeder.handleCore(step, in: context) {
                    continue
                }
                if DebugActiveWorkoutSeeder.handleInstrument(step, in: context) {
                    continue
                }
                if DebugArchivedHistorySeeder.handle(step, in: context) {
                    continue
                }
                if DebugInsightsSeeder.handle(step, in: context) {
                    continue
                }
                if DebugTemplateSeeder.handle(step, in: context) {
                    continue
                }
                if let action = intentAction(for: step) {
                    intentActions.append(action)
                    continue
                }
                assertionFailure("Unhandled debug launch step: \(step)")
            }
            return intentActions
        }

        private static func seedSpecialFixture(
            _ step: DebugLaunchStep,
            in context: ModelContext
        ) -> Bool {
            if step == .appStoreWorkout || step == .appStoreRest {
                DebugAppStoreSeeder.seedWorkout(resting: step == .appStoreRest, in: context)
            } else if step == .templateStartingLoads {
                DebugTemplateLoadsSeeder.seed(in: context)
            } else if step == .forearmDevelopment {
                DebugForearmDevelopmentSeeder.seed(in: context)
            } else if step == .tflDevelopment {
                DebugYearsSeeder.seedTFLVerification(in: context)
            } else {
                return false
            }
            return true
        }

        static func seedManualFixture(
            _ fixture: DebugManualFixture?,
            in context: ModelContext
        ) {
            switch fixture {
            case .years, .yearsForAppStore:
                DebugTrainingSeeder.seedTemplates(in: context)
                DebugYearsSeeder.seed(in: context)
                if fixture == .yearsForAppStore {
                    DebugAppStoreSeeder.prepareHistory(in: context)
                }
            case .training:
                DebugTrainingSeeder.seed(in: context)
            case .history:
                DebugArchivedHistorySeeder.seedGeneral(in: context)
            case .templates:
                DebugTemplateSeeder.seedLibrary(in: context)
            case nil:
                break
            }
        }

        private static func intentAction(for step: DebugLaunchStep) -> IncomingAction? {
            step == .widgetStartRequest ? .startTodaysWorkout : nil
        }
    }

#endif
