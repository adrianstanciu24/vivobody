//
//  SettingsSyncSection.swift
//  vivobody
//
//  Account availability is distinct from confirmation that changes reached iCloud.
//

import SwiftData
import SwiftUI
import UniformTypeIdentifiers
import VivoKit

struct SettingsDataSection: View {
    let unit: WeightUnit
    @Environment(CloudSyncMonitor.self) private var sync: CloudSyncMonitor?
    private var state: CloudSyncState {
        sync?.state ?? .localOnly
    }

    private var status: String {
        switch state {
        case .checking: "Checking…"
        case .on: sync?.failedTransfers.isEmpty == false ? "Interrupted" : "Enabled"
        case .signedOut: "Signed out"
        case .storageFull: "Storage full"
        case .restricted: "Restricted"
        case .unavailable: "Unavailable"
        case .localOnly: "Off"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            SettingsHeading(title: "Your Data")
            LabeledContent("iCloud sync", value: status)
                .frame(minHeight: Space.tapMin)
                .accessibilityIdentifier("settingsCloudStatus")
            Group {
                if let warning {
                    Label(warning, systemImage: "exclamationmark.triangle")
                } else if state == .on, let sync {
                    if let upload = sync.lastUpload {
                        LabeledContent("Last upload", value: upload.formatted(date: .abbreviated, time: .shortened))
                    }
                    if let download = sync.lastDownload {
                        LabeledContent("Last download", value: download.formatted(date: .abbreviated, time: .shortened))
                    }
                    Text("Only transfers confirmed since opening Vivobody are shown.")
                } else if state == .localOnly {
                    Text("This session isn’t syncing changes to iCloud.")
                }
            }
            .font(.subheadline)
            .foregroundStyle(Ink.secondary, Tint.primaryText)
            .fixedSize(horizontal: false, vertical: true)
            Divider()
            WorkoutExportButton(unit: unit)
            Text("Save completed sets as a CSV file in \(unit.rawValue). Active workouts and body weight entries aren’t included.")
                .font(.footnote)
                .foregroundStyle(Ink.secondary)
        }
    }

    private var warning: String? {
        switch state {
        case .signedOut:
            "Sign in to iCloud in iOS Settings to sync your data."
        case .storageFull:
            "iCloud storage is full. Free up space to resume syncing."
        case .restricted:
            "iCloud is restricted on this device. Check your device restrictions to enable sync."
        case .unavailable:
            "Couldn’t check your iCloud account. Check your connection and reopen Settings."
        case .on where sync?.failedTransfers.isEmpty == false:
            "A transfer failed. Changes may not appear on your other devices yet."
        case .checking, .on, .localOnly:
            nil
        }
    }
}

private struct WorkoutExportButton: View {
    let unit: WeightUnit
    @Environment(\.modelContext) private var context
    @State private var document: WorkoutCSVDocument?
    @State private var exporting = false
    @State private var preparing = false
    @State private var errorMessage: String?

    var body: some View {
        Button {
            preparing = true
        } label: {
            HStack {
                Text(preparing ? "Preparing CSV…" : "Export workout history")
                Spacer()
                if preparing {
                    ProgressView()
                } else {
                    Image(systemName: "square.and.arrow.up")
                }
            }
            .frame(minHeight: Space.tapMin)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(preparing)
        .accessibilityIdentifier("exportWorkoutHistory")
        .task(id: preparing) {
            guard preparing else { return }
            defer { preparing = false }
            do {
                let data = try await WorkoutCSV.export(container: context.container, unit: unit)
                try Task.checkCancellation()
                guard let data else {
                    errorMessage = "Finish or log a workout with at least one completed set first."
                    return
                }
                document = WorkoutCSVDocument(data: data)
                exporting = true
            } catch is CancellationError {
                return
            } catch {
                errorMessage = "Couldn’t read your workout history. Try again."
            }
        }
        .fileExporter(isPresented: $exporting, document: document, contentType: .commaSeparatedText,
                      defaultFilename: "Vivobody Workouts")
        { result in
            document = nil
            if case .failure = result {
                errorMessage = "Couldn’t save your CSV. Check the destination and try again."
            }
        }
        .onChange(of: exporting) { _, presented in
            if !presented {
                document = nil
            }
        }
        .alert("Couldn’t export workouts", isPresented: Binding(
            get: { errorMessage != nil }, set: {
                if !$0 {
                    errorMessage = nil
                }
            }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }
}
