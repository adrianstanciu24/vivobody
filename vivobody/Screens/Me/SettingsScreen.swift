//
//  SettingsScreen.swift
//  vivobody
//
//  Settings orchestration pushed from Me. This root owns UserDefaults,
//  the Pro unlock request, catalog reset, alerts, the mail sheet, in-app URL presentation, and
//  the footer. Focused sections receive only immutable
//  presentation, bindings, and actions.
//

import SwiftData
import SwiftUI
import UIKit
import VivoKit

struct SettingsScreen: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.appDisplayLayout) private var displayLayout
    @Environment(ProStore.self) private var pro: ProStore?
    @Environment(CloudSyncMonitor.self) private var cloudSync: CloudSyncMonitor?

    @AppStorage(SettingsKey.hapticsEnabled)
    private var hapticsEnabled: Bool = SettingsDefaults.hapticsEnabled

    @AppStorage(SettingsKey.soundsEnabled)
    private var soundsEnabled: Bool = SettingsDefaults.soundsEnabled

    @AppStorage(SettingsKey.defaultRestSeconds)
    private var defaultRestSeconds: Int = SettingsDefaults.defaultRestSeconds

    @AppStorage(SettingsKey.restNotificationsEnabled)
    private var restNotificationsEnabled: Bool = SettingsDefaults.restNotificationsEnabled

    @AppStorage(SettingsKey.hasSeenRestNotificationPrimer)
    private var hasSeenRestNotificationPrimer: Bool = SettingsDefaults.hasSeenRestNotificationPrimer

    @AppStorage(SettingsKey.weightUnit)
    private var weightUnitRaw: String = SettingsDefaults.weightUnit

    @AppStorage(SettingsKey.appearance)
    private var appearanceRaw: String = SettingsDefaults.appearance

    @AppStorage(SettingsKey.bodyDriftSpeed)
    private var bodyDriftSpeedRaw: String = SettingsDefaults.bodyDriftSpeed

    @State private var isConfirmingCatalogReset: Bool = false
    @State private var catalogSaveError: SaveErrorBox?
    @State private var isComposingSupportMail: Bool = false
    @State private var restNotificationAuthorization: RestNotificationAuthorization?
    @State private var isRestoringPurchases: Bool = false

    /// The paywall shows its own notice and error alert for the same
    /// shared ProStore state, so Settings stays quiet while it is up.
    private var isPaywallShowing: Bool {
        pro?.isPaywallPresented == true
    }

    private var appearance: AppAppearance {
        AppAppearance(rawValue: appearanceRaw) ?? .system
    }

    private var bodyDriftSpeed: BodyDriftSpeed {
        BodyDriftSpeed(rawValue: bodyDriftSpeedRaw) ?? .low
    }

    private var weightUnit: WeightUnit {
        WeightUnit(rawValue: weightUnitRaw) ?? .lb
    }

    @ViewBuilder
    private var content: some View {
        if displayLayout.showsDashboardColumns, #available(iOS 27.1, *) {
            // Read outside the scroll: the fold stays put while the cards move.
            GeometryReader { viewport in
                scroll(lanes: DashboardLanes(
                    width: viewport.size.width,
                    divisions: viewport.reservedRegions(kind: .division).map(\.frame)
                ))
            }
        } else {
            scroll(lanes: nil)
        }
    }

    /// The content margins equal the lanes' outer gutters, so a paired row
    /// starts at the leading lane.
    private func scroll(lanes: DashboardLanes?) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                SettingsProSection(
                    presentation: SettingsInteractionPolicy.proPresentation(
                        isUnlocked: pro?.isUnlocked == true
                    ),
                    isRestoring: isRestoringPurchases,
                    restoreNotice: isPaywallShowing ? nil : pro?.purchaseNotice,
                    onUnlock: { perform(SettingsInteractionPolicy.requestProUnlock()) },
                    onRestore: { perform(SettingsInteractionPolicy.restorePurchases()) }
                )
                .settleIn(0)

                SettingsPreferencesSection(
                    appearance: appearanceBinding,
                    bodyDriftSpeed: bodyDriftSpeedBinding,
                    weightUnit: weightUnitBinding,
                    defaultRestSeconds: defaultRestBinding,
                    hapticsEnabled: hapticsBinding,
                    soundsEnabled: soundsBinding,
                    restNotificationsEnabled: restNotificationsBinding,
                    restOptions: SettingsInteractionPolicy.restOptions,
                    restNotificationsPresentation: restNotificationsPresentation,
                    bundledExerciseCount: CatalogData.records.count,
                    lanes: lanes,
                    onRequestCatalogReset: requestCatalogReset
                )
                .padding(.top, Space.section)
                .settleIn(1)

                SettingsSyncSection(state: cloudSync?.state ?? .localOnly)
                    .padding(.top, Space.section)
                    .settleIn(2)

                SettingsAboutSection(
                    lanes: lanes,
                    onOpenPrivacyPolicy: { openURL(PublicLinks.privacyPolicy, prefersInApp: true) },
                    onComposeSupportMail: composeSupportMail
                )
                .padding(.top, Space.section)
                .settleIn(3)
            }
            .padding(.top, Space.sm)
            .padding(.bottom, Space.section + Space.md)
        }
        .contentMargins(.horizontal, Space.gutter, for: .scrollContent)
        .scrollBounceBehavior(.basedOnSize, axes: .vertical)
        .scrollEdgeEffectStyle(.soft, for: .bottom)
    }

    var body: some View {
        content
            .screenBackground()
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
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
            .alert("Restore didn't go through", isPresented: restoreErrorBinding) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(pro?.purchaseError ?? "")
            }
            .onChange(of: pro?.purchaseNotice) { _, notice in
                if let notice, !isPaywallShowing {
                    AccessibilityNotification.Announcement(notice).post()
                }
            }
            .onChange(of: pro?.isUnlocked) { _, isUnlocked in
                if isUnlocked == true, isRestoringPurchases {
                    Haptics.rigid()
                }
            }
            .onDisappear { pro?.purchaseNotice = nil }
            .sheet(isPresented: $isComposingSupportMail) {
                MailComposeView(
                    recipient: SupportMail.recipient,
                    subject: SupportMail.subject,
                    body: SupportMail.body
                )
                .ignoresSafeArea()
            }
    }

    private var appearanceBinding: Binding<AppAppearance> {
        Binding(
            get: { appearance },
            set: { perform(SettingsInteractionPolicy.selectAppearance($0)) }
        )
    }

    private var bodyDriftSpeedBinding: Binding<BodyDriftSpeed> {
        Binding(
            get: { bodyDriftSpeed },
            set: { perform(SettingsInteractionPolicy.selectBodyDriftSpeed($0)) }
        )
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

    private var soundsBinding: Binding<Bool> {
        Binding(
            get: { soundsEnabled },
            set: { perform(SettingsInteractionPolicy.setSounds($0)) }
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

    private var restoreErrorBinding: Binding<Bool> {
        Binding(
            get: { !isPaywallShowing && pro?.purchaseError != nil },
            set: {
                if !$0 {
                    pro?.purchaseError = nil
                }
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
                    Haptics.soft(playsSound: false)
                }
            }
        }
    }

    private func refreshRestNotificationAuthorization() async {
        let status = await RestNotificationController.authorizationStatus()
        let hasStoredPreference = UserDefaults.standard.object(
            forKey: SettingsKey.restNotificationsEnabled
        ) != nil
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
            if applyFeedback(command) { continue }
            if applyPreference(command) { continue }
            applyOrchestration(command)
        }
    }

    private func applyFeedback(_ command: SettingsInteractionCommand) -> Bool {
        switch command {
        case .playSelectionHaptic:
            Haptics.selection()
        case let .playSoftHaptic(playsSound):
            Haptics.soft(playsSound: playsSound)
        case .playButtonSound:
            Sounds.playButton()
        default:
            return false
        }
        return true
    }

    private func applyPreference(_ command: SettingsInteractionCommand) -> Bool {
        switch command {
        case let .setAppearance(value):
            appearanceRaw = value.rawValue
            AppearanceSideEffects.sync(value)
        case let .setBodyDriftSpeed(value):
            bodyDriftSpeedRaw = value.rawValue
        case let .setWeightUnit(value):
            weightUnitRaw = value.rawValue
        case let .setDefaultRestSeconds(value):
            defaultRestSeconds = value
        case let .setHapticsEnabled(value):
            hapticsEnabled = value
        case let .setSoundsEnabled(value):
            soundsEnabled = value
        default:
            return false
        }
        return true
    }

    private func applyOrchestration(_ command: SettingsInteractionCommand) {
        switch command {
        case .showCatalogResetConfirmation:
            isConfirmingCatalogReset = true
        case .requestProUnlock:
            pro?.requestUnlock()
        case .restorePurchases:
            restorePurchases()
        default:
            assertionFailure("Unhandled Settings interaction command")
        }
    }

    private func restorePurchases() {
        guard let pro, !isRestoringPurchases else { return }
        isRestoringPurchases = true
        Task {
            await pro.restore()
            isRestoringPurchases = false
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
        SettingsScreen()
    }
    .preferredColorScheme(.dark)
}
