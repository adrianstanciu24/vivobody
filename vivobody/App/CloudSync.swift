//
//  CloudSync.swift
//  vivobody
//
//  The app's iCloud boundary. Names the CloudKit container the SwiftData
//  store mirrors into, reports the account state Settings shows, and turns
//  finished CloudKit imports into a revision the shell uses to refresh data
//  derived from the store: the catalog merge, widgets, Spotlight, and
//  Insights.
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

@MainActor
@Observable
final class CloudSyncMonitor {
    private(set) var state: CloudSyncState = .checking

    /// Advances after another device's changes land in this store or in the
    /// synced preferences. Observers re-derive their data on each change.
    private(set) var remoteChangeRevision = 0

    @ObservationIgnored private var isMirroring = false
    @ObservationIgnored private var accountStatus: CKAccountStatus?
    @ObservationIgnored private var isQuotaExceeded = false
    @ObservationIgnored private var observers: [any NSObjectProtocol] = []

    func start(isMirroring: Bool) {
        guard observers.isEmpty else { return }
        self.isMirroring = isMirroring
        guard isMirroring else {
            state = .localOnly
            return
        }

        let center = NotificationCenter.default
        observers.append(center.addObserver(
            forName: NSPersistentCloudKitContainer.eventChangedNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let event = notification.userInfo?[
                NSPersistentCloudKitContainer.eventNotificationUserInfoKey
            ] as? NSPersistentCloudKitContainer.Event,
                event.endDate != nil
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
                Task { await self.refreshAccountStatus() }
            }
        })
        Task { await refreshAccountStatus() }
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
        AppDiagnostics.cloudSyncEvent(
            kind: outcome.kind,
            succeeded: outcome.succeeded,
            errorCode: outcome.errorCode
        )
        if outcome.isQuotaExceeded {
            isQuotaExceeded = true
        } else if outcome.kind == "export", outcome.succeeded {
            isQuotaExceeded = false
        }
        if outcome.kind == "import", outcome.succeeded {
            remoteChangeRevision &+= 1
        }
        updateState()
    }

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
    }
}

/// The Sendable facts the monitor needs from a CloudKit mirroring event,
/// read on the posting queue because the event itself is not Sendable.
private nonisolated struct CloudSyncEventOutcome: Sendable {
    let kind: String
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
