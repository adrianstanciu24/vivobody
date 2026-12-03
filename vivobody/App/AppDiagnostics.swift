//
//  AppDiagnostics.swift
//  vivobody
//
//  Privacy-safe unified logging for load-bearing app boundaries. Events use
//  stable machine-readable kinds and outcomes so Baguette scenarios can assert
//  behavior without exposing user-owned workout data.
//

import Foundation
import OSLog

nonisolated enum AppDiagnostics {
    private static let subsystem = "astanciu.vivobody.app"

    private static let storage = Logger(subsystem: subsystem, category: "storage")
    private static let incomingAction = Logger(subsystem: subsystem, category: "incoming-action")
    private static let session = Logger(subsystem: subsystem, category: "session")
    private static let snapshot = Logger(subsystem: subsystem, category: "snapshot")
    private static let audio = Logger(subsystem: subsystem, category: "audio")
    private static let catalog = Logger(subsystem: subsystem, category: "catalog")
    private static let spotlight = Logger(subsystem: subsystem, category: "spotlight")
    private static let cloudSync = Logger(subsystem: subsystem, category: "cloud-sync")

    static func audioFailed(event: String, error: any Error) {
        let error = error as NSError
        audio.error(
            "event=audio.\(event, privacy: .public) outcome=failure error_domain=\(error.domain, privacy: .private) error_code=\(error.code, privacy: .public)"
        )
    }

    static func catalogReconciliationFailed(error: any Error) {
        let error = error as NSError
        catalog.error(
            "event=catalog.reconciliation outcome=failure error_domain=\(error.domain, privacy: .private) error_code=\(error.code, privacy: .public)"
        )
    }

    static func spotlightReindexFailed(error: any Error) {
        let error = error as NSError
        spotlight.error(
            "event=spotlight.reindex outcome=failure error_domain=\(error.domain, privacy: .private) error_code=\(error.code, privacy: .public)"
        )
    }

    static func storageFallbackAttempt(error: any Error) {
        let error = error as NSError
        storage.error(
            "event=storage.open outcome=fallback_attempt error_domain=\(error.domain, privacy: .private) error_code=\(error.code, privacy: .public)"
        )
    }

    static func storageOpenedWithoutICloud() {
        storage.fault("event=storage.open outcome=local_without_icloud")
    }

    static func storageFallbackSucceeded() {
        storage.fault("event=storage.open outcome=fallback_memory")
    }

    static func storageUnavailable(error: any Error) {
        let error = error as NSError
        storage.fault(
            "event=storage.open outcome=unavailable error_domain=\(error.domain, privacy: .private) error_code=\(error.code, privacy: .public)"
        )
    }

    static func saveFailed(situation: String, error: any Error) {
        let error = error as NSError
        storage.error(
            "event=storage.save situation=\(situation, privacy: .public) outcome=failure error_domain=\(error.domain, privacy: .private) error_code=\(error.code, privacy: .public)"
        )
    }

    static func incomingActionReceived(kind: String) {
        incomingAction.notice(
            "event=incoming_action.received kind=\(kind, privacy: .public)"
        )
    }

    static func sessionTransition(kind: String, outcome: String) {
        session.notice(
            "event=session.transition kind=\(kind, privacy: .public) outcome=\(outcome, privacy: .public)"
        )
    }

    static func sessionTransitionFailed(kind: String, error: any Error) {
        let error = error as NSError
        session.error(
            "event=session.transition kind=\(kind, privacy: .public) outcome=failure error_domain=\(error.domain, privacy: .private) error_code=\(error.code, privacy: .public)"
        )
    }

    static func snapshotWrite(kind: String, outcome: String) {
        if outcome == "success" || outcome == "unchanged" {
            snapshot.notice(
                "event=snapshot.write kind=\(kind, privacy: .public) outcome=\(outcome, privacy: .public)"
            )
        } else {
            snapshot.error(
                "event=snapshot.write kind=\(kind, privacy: .public) outcome=\(outcome, privacy: .public)"
            )
        }
    }

    static func analyticsSnapshotRefresh(
        usedFullReload: Bool,
        didChangeArchive: Bool,
        rebuiltSessionCount: Int
    ) {
        let mode = usedFullReload ? "full" : "delta"
        let outcome = didChangeArchive ? "changed" : "unchanged"
        snapshot.notice(
            "event=analytics.snapshot_refresh rebuilt_sessions=\(rebuiltSessionCount, privacy: .public) mode=\(mode, privacy: .public) outcome=\(outcome, privacy: .public)"
        )
    }

    static func cloudSyncEvent(kind: String, succeeded: Bool, errorCode: Int?) {
        if succeeded {
            cloudSync.notice(
                "event=cloud_sync.\(kind, privacy: .public) outcome=success"
            )
        } else {
            cloudSync.error(
                "event=cloud_sync.\(kind, privacy: .public) outcome=failure error_code=\(errorCode ?? 0, privacy: .public)"
            )
        }
    }

    static func cloudRestoreFinished(restoredAny: Bool) {
        cloudSync.notice(
            "event=cloud_sync.restore outcome=\(restoredAny ? "restored" : "empty", privacy: .public)"
        )
    }

    static func cloudSyncAccountStatusFailed(error: any Error) {
        let error = error as NSError
        cloudSync.error(
            "event=cloud_sync.account_status outcome=failure error_domain=\(error.domain, privacy: .private) error_code=\(error.code, privacy: .public)"
        )
    }

    static func catalogSyncMergeFailed(error: any Error) {
        let error = error as NSError
        catalog.error(
            "event=catalog.sync_merge outcome=failure error_domain=\(error.domain, privacy: .private) error_code=\(error.code, privacy: .public)"
        )
    }

    static func catalogSyncMerged(removedCount: Int) {
        catalog.notice(
            "event=catalog.sync_merge removed=\(removedCount, privacy: .public) outcome=success"
        )
    }

    static func analyticsSnapshotRefreshFailed(error: any Error) {
        let error = error as NSError
        snapshot.error(
            "event=analytics.snapshot_refresh outcome=failure error_domain=\(error.domain, privacy: .private) error_code=\(error.code, privacy: .public)"
        )
    }
}
