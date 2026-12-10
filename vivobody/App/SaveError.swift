//
//  SaveError.swift
//  vivobody
//
//  Shared SwiftData save-failure handling. Two pieces:
//    • ModelContext.saveOrRollback() — wraps save() so a thrown
//      error rolls the context back to its last saved state before
//      rethrowing. Callers do/try/catch and decide how to surface it.
//    • SaveErrorBox + View.saveErrorAlert(_:) — an Identifiable
//      error wrapper and a reusable alert modifier so every editor
//      gets the same "couldn't save, your edits are kept" UX without
//      duplicating copy or alert wiring per screen.
//
//  The contract across the app: on a commit path (Save / Done /
//  dismiss), call saveOrRollback(); on success dismiss (or proceed),
//  on failure set a local `@State saveError: SaveErrorBox?` and stay
//  open so the user can retry or adjust. Non-user-facing best-effort
//  saves (seeders, catalog reset) may use `try? saveOrRollback()`.
//

import SwiftData
import SwiftUI

extension ModelContext {
    /// Save the context, rolling back to the last saved state on
    /// failure before rethrowing. Keeps partial mutations from
    /// poisoning the context for subsequent operations. `nonisolated`
    /// because `ModelContext` is not actor-bound — usable from both
    /// MainActor views and nonisolated model helpers.
    nonisolated func saveOrRollback() throws {
        do {
            try save()
        } catch {
            rollback()
            throw error
        }
    }
}

/// App-authored errors whose description is already written for the
/// person using the app (a missing starting load, a catalog change
/// mid-edit). Their copy is shown as-is; every other error is a
/// storage failure and gets the situation's fixed copy instead.
nonisolated protocol UserFacingSaveError: LocalizedError {}

/// Where a save failed, so the alert can say what happened to the
/// user's work in plain language instead of echoing the raw SwiftData
/// or Cocoa error.
nonisolated enum SaveSituation: String {
    /// A change made during an active workout (a set, the rest timer).
    case workout
    case workoutStart
    case workoutFinish
    case workoutDiscard
    case template
    case exercise
    case bodyWeight
    /// Deleting a template, an exercise, a body weight entry, or a workout.
    case deletion
    case catalogReset
    case setup
    /// Any other single edit.
    case change

    private static let retryAdvice = "Try again; if it keeps failing, free up storage and restart Vivobody."

    var title: String {
        switch self {
        case .workout: "Couldn't save workout"
        case .workoutStart: "Couldn't start workout"
        case .workoutFinish: "Couldn't finish workout"
        case .workoutDiscard: "Couldn't discard workout"
        case .template: "Couldn't save template"
        case .exercise: "Couldn't save exercise"
        case .bodyWeight: "Couldn't save body weight"
        case .deletion: "Couldn't delete"
        case .catalogReset: "Couldn't reset exercises"
        case .setup: "Couldn't finish setup"
        case .change: "Couldn't save"
        }
    }

    var message: String {
        let outcome = switch self {
        case .workout, .workoutDiscard: "Your workout is still open."
        case .workoutStart: "No workout was started."
        case .workoutFinish: "Your workout is still open, and every logged set is kept."
        case .template: "Your last template change wasn't saved."
        case .exercise: "Your last exercise change wasn't saved."
        case .bodyWeight: "Your body weight entry wasn't saved."
        case .deletion: "Nothing was deleted."
        case .catalogReset: "Your exercises weren't changed."
        case .setup: "Your choices are still here."
        case .change: "Your last change wasn't saved."
        }
        return "\(outcome) \(Self.retryAdvice)"
    }
}

/// Identifiable error wrapper for `.alert(item:)` / `.saveErrorAlert`.
/// Carries fixed plain-language copy for the situation; the technical
/// error detail goes to `AppDiagnostics` only.
struct SaveErrorBox: Identifiable {
    let id = UUID()
    let message: String
    let title: String

    init(_ error: Error, situation: SaveSituation = .change, title: String? = nil) {
        AppDiagnostics.saveFailed(situation: situation.rawValue, error: error)
        if let authored = error as? any UserFacingSaveError,
           let description = authored.errorDescription
        {
            message = description
        } else {
            message = situation.message
        }
        self.title = title ?? situation.title
    }
}

extension View {
    /// Standard save-failure alert. Binds to an optional
    /// `SaveErrorBox?`; when non-nil it presents a dismiss-only alert
    /// whose body is the situation's plain-language message, then
    /// clears the binding on dismissal so the editor stays open for a
    /// retry.
    func saveErrorAlert(_ box: Binding<SaveErrorBox?>) -> some View {
        alert(
            box.wrappedValue?.title ?? "Couldn't save",
            isPresented: Binding(
                get: { box.wrappedValue != nil },
                set: {
                    if !$0 {
                        box.wrappedValue = nil
                    }
                }
            ),
            presenting: box.wrappedValue
        ) { _ in
            Button("OK", role: .cancel) { box.wrappedValue = nil }
        } message: { error in
            Text(error.message)
        }
    }
}
