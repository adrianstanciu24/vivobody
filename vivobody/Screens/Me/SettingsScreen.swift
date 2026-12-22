//
//  SettingsScreen.swift
//  vivobody
//
//  Settings orchestration pushed from Me. This root owns UserDefaults,
//  catalog reset, alerts, the mail sheet, in-app URL presentation, and
//  the footer. Focused sections receive only immutable
//  presentation, bindings, and actions.
//

import SwiftData
import SwiftUI
import UIKit
import VivoKit

struct SettingsScreen: View {
    let appState: AppState
    @Environment(\.modelContext) private var modelContext
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @Environment(CloudSyncMonitor.self) private var cloudSync: CloudSyncMonitor?

    @AppStorage(SettingsKey.hapticsEnabled)
    private var hapticsEnabled: Bool = SettingsDefaults.hapticsEnabled

    @AppStorage(SettingsKey.restTimerSoundEnabled)
    private var restTimerSoundEnabled: Bool = SettingsDefaults.restTimerSoundEnabled

    @AppStorage(SettingsKey.defaultRestSeconds)
    private var defaultRestSeconds: Int = SettingsDefaults.defaultRestSeconds

    @AppStorage(SettingsKey.restNotificationsEnabled)
    private var restNotificationsEnabled: Bool = SettingsDefaults.restNotificationsEnabled

    @AppStorage(SettingsKey.hasSeenRestNotificationPrimer)
    private var hasSeenRestNotificationPrimer: Bool = SettingsDefaults.hasSeenRestNotificationPrimer

    @AppStorage(SettingsKey.weightUnit)
    private var weightUnitRaw: String = SettingsDefaults.weightUnit

    @State private var isConfirmingCatalogReset: Bool = false
    @State private var catalogSaveError: SaveErrorBox?
    @State private var isComposingSupportMail: Bool = false
    @State private var restNotificationAuthorization: RestNotificationAuthorization?

    private var weightUnit: WeightUnit {
        WeightUnit(rawValue: weightUnitRaw) ?? .lb
    }

    private var content: some View {
        DashboardLanesReader { lanes in
            ScrollView {
                SettingsPrintHeader(unit: weightUnit, rest: defaultRestSeconds, fillsWidth: lanes != nil)
                VStack(spacing: Space.section) {
                    if let lanes {
                        HStack(alignment: .top, spacing: lanes.separation) {
                            workoutSection.frame(width: lanes.width(of: .leading))
                            dataAndAbout.frame(width: lanes.width(of: .trailing))
                        }
                    } else {
                        workoutSection
                        dataAndAbout
                    }
                }
                .font(.body)
                .foregroundStyle(Ink.primary)
                .padding(.horizontal, Space.gutter)
                .padding(.top, Space.lg)
                .padding(.bottom, Space.section)
            }
            .scrollBounceBehavior(.basedOnSize, axes: .vertical)
            .scrollEdgeEffectStyle(.soft, for: .bottom)
        }
    }

    private var workoutSection: some View {
        SettingsPreferencesSection(
            weightUnit: weightUnitBinding,
            defaultRestSeconds: defaultRestBinding,
            hapticsEnabled: hapticsBinding,
            restTimerSoundEnabled: restTimerSoundBinding,
            restNotificationsEnabled: restNotificationsBinding,
            restOptions: SettingsInteractionPolicy.restOptions,
            restNotificationsPresentation: restNotificationsPresentation
        )
    }

    private var dataAndAbout: some View {
        VStack(alignment: .leading, spacing: Space.section) {
            SettingsDataSection(unit: WeightUnit(rawValue: weightUnitRaw) ?? .lb)
            SettingsResetSection(appState: appState, onRequestCatalogReset: requestCatalogReset)
            SettingsAboutSection(
                onOpenPrivacyPolicy: { openURL(PublicLinks.privacyPolicy, prefersInApp: true) },
                onComposeSupportMail: composeSupportMail
            )
        }
    }

    var body: some View {
        content
            .screenBackground()
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
            .task {
                await refreshRestNotificationAuthorization()
                await cloudSync?.refreshAccountStatus()
            }
            .onChange(of: scenePhase) { _, phase in
                guard phase == .active else { return }
                Task {
                    await refreshRestNotificationAuthorization()
                    await cloudSync?.refreshAccountStatus()
                }
            }
            .alert("Reset Exercise Catalog?", isPresented: $isConfirmingCatalogReset) {
                Button("Reset", role: .destructive) {
                    do {
                        try CatalogMutationBoundary(context: modelContext).resetToDefaults()
                    } catch {
                        catalogSaveError = SaveErrorBox(error, situation: .catalogReset)
                        return
                    }
                    Haptics.thunk()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Restores the \(CatalogData.records.count) bundled exercises. Any custom exercises and edits will be removed. Templates and workout history are not affected.")
            }
            .saveErrorAlert($catalogSaveError)
            .sheet(isPresented: $isComposingSupportMail) {
                MailComposeView(
                    recipient: SupportMail.recipient,
                    subject: SupportMail.subject,
                    body: SupportMail.body
                )
                .ignoresSafeArea()
            }
    }

    private var weightUnitBinding: Binding<WeightUnit> {
        Binding(
            get: { weightUnit },
            set: { perform(SettingsInteractionPolicy.selectWeightUnit($0)) }
        )
    }

    private var defaultRestBinding: Binding<Int> {
        Binding(
            get: { defaultRestSeconds },
            set: { perform(SettingsInteractionPolicy.selectDefaultRest($0)) }
        )
    }

    private var hapticsBinding: Binding<Bool> {
        Binding(
            get: { hapticsEnabled },
            set: { perform(SettingsInteractionPolicy.setHaptics($0)) }
        )
    }

    private var restTimerSoundBinding: Binding<Bool> {
        Binding(
            get: { restTimerSoundEnabled },
            set: { perform(SettingsInteractionPolicy.setRestTimerSound($0)) }
        )
    }

    private var restNotificationsBinding: Binding<Bool> {
        Binding(
            get: { restNotificationsEnabled },
            set: { isEnabled in
                guard isEnabled else {
                    restNotificationsEnabled = false
                    RestNotificationController.cancelPending()
                    return
                }
                enableRestNotificationsFromSettings()
            }
        )
    }

    private var restNotificationsPresentation: SettingsRestNotificationsPresentation {
        restNotificationAuthorization == .denied ? .denied : .available
    }

    private func enableRestNotificationsFromSettings() {
        hasSeenRestNotificationPrimer = true
        switch restNotificationAuthorization {
        case .authorized:
            restNotificationsEnabled = true
        case .denied:
            openSystemSettings()
        case .notDetermined, nil:
            Task { @MainActor in
                restNotificationsEnabled = await RestNotificationController.requestAuthorization()
                await refreshRestNotificationAuthorization()
                if restNotificationsEnabled {
                    Haptics.soft()
                }
            }
        }
    }

    private func refreshRestNotificationAuthorization() async {
        let status = await RestNotificationController.authorizationStatus()
        let hasStoredPreference = UserDefaults.standard.restNotificationsPreference != nil
        restNotificationAuthorization = status
        if status == .authorized, !hasStoredPreference {
            // Preserve alerts for users who accepted the former automatic
            // request before the app preference existed.
            restNotificationsEnabled = true
        } else if status != .authorized {
            restNotificationsEnabled = false
        }
    }

    private func openSystemSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        openURL(url)
    }

    private func requestCatalogReset() {
        perform(SettingsInteractionPolicy.requestCatalogReset())
    }

    private func perform(_ commands: [SettingsInteractionCommand]) {
        for command in commands {
            if applyFeedback(command) {
                continue
            }
            if applyPreference(command) {
                continue
            }
            applyOrchestration(command)
        }
    }

    private func applyFeedback(_ command: SettingsInteractionCommand) -> Bool {
        switch command {
        case .playSelectionHaptic:
            Haptics.selection()
        case .playSoftHaptic:
            Haptics.soft()
        default:
            return false
        }
        return true
    }

    private func applyPreference(_ command: SettingsInteractionCommand) -> Bool {
        switch command {
        case let .setWeightUnit(value):
            weightUnitRaw = value.rawValue
        case let .setDefaultRestSeconds(value):
            defaultRestSeconds = value
        case let .setHapticsEnabled(value):
            hapticsEnabled = value
        case let .setRestTimerSoundEnabled(value):
            restTimerSoundEnabled = value
        default:
            return false
        }
        return true
    }

    private func applyOrchestration(_ command: SettingsInteractionCommand) {
        switch command {
        case .showCatalogResetConfirmation:
            isConfirmingCatalogReset = true
        default:
            assertionFailure("Unhandled Settings interaction command")
        }
    }

    private func composeSupportMail() {
        if MailComposeView.canSend {
            isComposingSupportMail = true
        } else if let url = SupportMail.mailtoURL {
            openURL(url)
        }
    }
}

#Preview {
    NavigationStack {
        SettingsScreen(appState: AppState())
    }
    .preferredColorScheme(.dark)
}
