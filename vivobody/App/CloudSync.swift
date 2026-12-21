//
//  CloudSync.swift
//  vivobody
//
//  The app's iCloud boundary. Names the CloudKit container the SwiftData
//  store mirrors into, reports the account state Settings shows, and turns
//  finished CloudKit imports into a revision the shell uses to refresh data
//  derived from the store: the catalog merge, widgets, Spotlight, and
//  Insights. On a device with no workouts yet, it also follows the first
//  import as a restore the launch surfaces show while history arrives.
//

import CloudKit
import CoreData
import Foundation
import Observation

nonisolated enum CloudSyncContainer {
    static let identifier = "iCloud.astanciu.vivobody"
}

enum CloudSyncState: Equatable {
    case checking
    case on
    case signedOut
    case restricted
    case unavailable
    case storageFull
    /// The store was opened without mirroring: the in-memory fallback or a
    /// deterministic DEBUG launch.
    case localOnly
}

/// The first-import restore on a device that has no workouts yet. CloudKit
/// reports no progress, so the count is the archive as it grows.
enum CloudRestorePhase: Equatable {
    case inactive
    /// Waiting for the first import to start or to bring a workout.
    case searching
    case restoring(workouts: Int)
    /// Shown briefly after the import finishes, then the phase clears.
    case restored(workouts: Int)

    var isVisible: Bool {
        self != .inactive
    }
}

@MainActor
@Observable
final class CloudSyncMonitor {
    private(set) var state: CloudSyncState = .checking
    private(set) var lastUpload: Date?
    private(set) var lastDownload: Date?
    private(set) var failedTransfers: Set<String> = []

    /// Advances after another device's changes land in this store or in the
    /// synced preferences. Observers re-derive their data on each change.
    private(set) var remoteChangeRevision = 0

    private(set) var restore: CloudRestorePhase = .inactive

    @ObservationIgnored private var isMirroring = false
    @ObservationIgnored private var accountStatus: CKAccountStatus?
    @ObservationIgnored private var isQuotaExceeded = false
    @ObservationIgnored private var observers: [any NSObjectProtocol] = []
    @ObservationIgnored private var archivedWorkoutCount: (@MainActor () -> Int)?
    @ObservationIgnored private var isAwaitingRestore = false
    @ObservationIgnored private var restoreTask: Task<Void, Never>?

    /// How long the restore waits for an import before it steps aside. An
    /// offline device keeps listening, so a later import still shows.
    private static let searchGrace: Duration = .seconds(20)
    private static let restoredDisplay: Duration = .seconds(6)

    func start(
        isMirroring: Bool,
        archivedWorkoutCount: (@MainActor () -> Int)? = nil
    ) {
        guard observers.isEmpty else { return }
        self.isMirroring = isMirroring
        #if DEBUG
            if let simulation = UITestSupport.cloudRestoreSimulation() {
                simulateRestore(holding: simulation)
            }
        #endif
        guard isMirroring else {
            state = .localOnly
            return
        }
        self.archivedWorkoutCount = archivedWorkoutCount
        beginRestoreIfNeeded()

        let center = NotificationCenter.default
        observers.append(center.addObserver(
            forName: NSPersistentCloudKitContainer.eventChangedNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let event = notification.userInfo?[
                NSPersistentCloudKitContainer.eventNotificationUserInfoKey
            ] as? NSPersistentCloudKitContainer.Event
            else { return }
            let outcome = CloudSyncEventOutcome(event)
            MainActor.assumeIsolated { self?.handle(outcome) }
        })
        observers.append(center.addObserver(
            forName: .CKAccountChanged,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.resetTransferStatus()
                Task { await self.refreshAccountStatus() }
            }
        })
        Task { await refreshAccountStatus() }
    }

    private func resetTransferStatus() {
        lastUpload = nil
        lastDownload = nil
        failedTransfers.removeAll()
        isQuotaExceeded = false
        accountStatus = nil
        state = .checking
    }

    func refreshAccountStatus() async {
        guard isMirroring else { return }
        do {
            accountStatus = try await CKContainer(
                identifier: CloudSyncContainer.identifier
            ).accountStatus()
        } catch {
            accountStatus = .couldNotDetermine
            AppDiagnostics.cloudSyncAccountStatusFailed(error: error)
        }
        updateState()
    }

    /// Synced preferences arrive outside SwiftData, so they report here.
    func noteRemoteChange() {
        remoteChangeRevision &+= 1
    }

    private func handle(_ outcome: CloudSyncEventOutcome) {
        guard outcome.isFinished else {
            if outcome.kind == "import" {
                importDidBegin()
            }
            return
        }
        AppDiagnostics.cloudSyncEvent(
            kind: outcome.kind,
            succeeded: outcome.succeeded,
            errorCode: outcome.errorCode
        )
        if outcome.kind == "import" || outcome.kind == "export" {
            if outcome.succeeded {
                failedTransfers.remove(outcome.kind)
                if outcome.kind == "export" {
                    lastUpload = outcome.endDate
                } else {
                    lastDownload = outcome.endDate
                }
            } else {
                failedTransfers.insert(outcome.kind)
            }
        }
        if outcome.isQuotaExceeded {
            isQuotaExceeded = true
        } else if outcome.kind == "export", outcome.succeeded {
            isQuotaExceeded = false
        }
        if outcome.kind == "import" {
            if outcome.succeeded {
                remoteChangeRevision &+= 1
                importDidFinish()
            } else {
                importDidFail()
            }
        }
        updateState()
    }

    // MARK: - First-import restore

    private func beginRestoreIfNeeded() {
        guard !UserDefaults.standard.cloudRestoreChecked,
              let archivedWorkoutCount, archivedWorkoutCount() == 0
        else { return }
        isAwaitingRestore = true
        restore = .searching
        restoreTask = Task { [weak self] in
            try? await Task.sleep(for: Self.searchGrace)
            guard !Task.isCancelled, let self, self.restore == .searching else { return }
            self.restore = .inactive
        }
    }

    /// Imports write in batches, so the archive is recounted while one runs.
    private func importDidBegin() {
        guard isAwaitingRestore, let archivedWorkoutCount else { return }
        if restore == .inactive {
            restore = .searching
        }
        restoreTask?.cancel()
        restoreTask = Task { [weak self] in
            while !Task.isCancelled {
                let count = archivedWorkoutCount()
                guard let self else { return }
                if count > 0 {
                    self.restore = .restoring(workouts: count)
                }
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    private func importDidFinish() {
        guard isAwaitingRestore, let archivedWorkoutCount else { return }
        isAwaitingRestore = false
        restoreTask?.cancel()
        UserDefaults.standard.cloudRestoreChecked = true
        let count = archivedWorkoutCount()
        AppDiagnostics.cloudRestoreFinished(restoredAny: count > 0)
        guard count > 0 else {
            restore = .inactive
            return
        }
        restore = .restored(workouts: count)
        restoreTask = Task { [weak self] in
            try? await Task.sleep(for: Self.restoredDisplay)
            guard !Task.isCancelled else { return }
            self?.restore = .inactive
        }
    }

    /// CloudKit retries a failed import on its own. Whatever already arrived
    /// stays on screen; the count resumes with the next attempt.
    private func importDidFail() {
        guard isAwaitingRestore else { return }
        restoreTask?.cancel()
    }

    /// No import can arrive without an account, so the restore stops waiting.
    /// The next launch checks again.
    private func endRestoreWithoutAccount() {
        guard isAwaitingRestore else { return }
        isAwaitingRestore = false
        restoreTask?.cancel()
        restore = .inactive
    }

    #if DEBUG
        /// Plays a restore of a fixed archive and holds the requested phase,
        /// since deterministic launches never mirror.
        private func simulateRestore(holding phase: CloudRestoreSimulation) {
            restore = .searching
            guard phase != .searching else { return }
            restoreTask = Task { [weak self] in
                try? await Task.sleep(for: .seconds(1.5))
                for count in Array(stride(from: 3, through: 36, by: 3)) + [37] {
                    guard !Task.isCancelled else { return }
                    self?.restore = .restoring(workouts: count)
                    try? await Task.sleep(for: .milliseconds(350))
                }
                if phase == .restored {
                    self?.restore = .restored(workouts: 37)
                }
            }
        }
    #endif

    private func updateState() {
        guard isMirroring else {
            state = .localOnly
            return
        }
        switch accountStatus {
        case nil:
            state = .checking
        case .available:
            state = isQuotaExceeded ? .storageFull : .on
        case .noAccount:
            state = .signedOut
        case .restricted:
            state = .restricted
        default:
            state = .unavailable
        }
        if state == .signedOut || state == .restricted {
            endRestoreWithoutAccount()
        }
    }
}

/// The Sendable facts the monitor needs from a CloudKit mirroring event,
/// read on the posting queue because the event itself is not Sendable.
private nonisolated struct CloudSyncEventOutcome: Sendable {
    let kind: String
    let endDate: Date?
    var isFinished: Bool {
        endDate != nil
    }

    let succeeded: Bool
    let errorCode: Int?
    let isQuotaExceeded: Bool

    init(_ event: NSPersistentCloudKitContainer.Event) {
        switch event.type {
        case .setup: kind = "setup"
        case .import: kind = "import"
        case .export: kind = "export"
        @unknown default: kind = "unknown"
        }
        endDate = event.endDate
        succeeded = event.succeeded
        let error = event.error as NSError?
        errorCode = error?.code
        isQuotaExceeded = Self.containsQuotaExceeded(event.error)
    }

    private static func containsQuotaExceeded(_ error: (any Error)?) -> Bool {
        guard let error = error as? CKError else { return false }
        if error.code == .quotaExceeded {
            return true
        }
        return error.partialErrorsByItemID?.values.contains {
            ($0 as? CKError)?.code == .quotaExceeded
        } ?? false
    }
}
