//
//  CloudRestoreStatus.swift
//  vivobody
//
//  The iCloud restore readout shown while a new device pulls its history:
//  an indicator lamp that breathes while the import runs and lights once it
//  lands, a silkscreen legend, and a workout count that rolls as batches
//  arrive. CloudKit reports no progress, so the count is the archive itself.
//

import SwiftUI
import VivoKit

struct CloudRestoreStatus: View {
    let phase: CloudRestorePhase

    var body: some View {
        HStack(spacing: Space.sm) {
            LEDLamp(state: lampState, size: 10)

            Text("iCloud")
                .panelLegendType()
                .foregroundStyle(Tint.primaryText)

            Rectangle()
                .fill(Surface.edgeBright)
                .frame(width: 1, height: 14)

            message
                .font(Typography.sectionLabel)
                .foregroundStyle(Ink.secondary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.leading, Space.sm)
        .padding(.trailing, Space.lg)
        .padding(.vertical, Space.xs)
        .frame(minHeight: 36)
        .contentChip(cornerRadius: Radius.pill)
        .animation(.spring(response: 0.4, dampingFraction: 0.86), value: phase)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("iCloud restore")
        .accessibilityValue(spokenStatus)
        .accessibilityAddTraits(lampState == .lit ? [] : .updatesFrequently)
        .accessibilityIdentifier("cloudRestoreStatus")
    }

    private var lampState: LEDLampState {
        if case .restored = phase {
            return .lit
        }
        return .armed
    }

    private var workoutCount: Int {
        switch phase {
        case let .restoring(workouts), let .restored(workouts): workouts
        case .inactive, .searching: 0
        }
    }

    @ViewBuilder
    private var message: some View {
        switch phase {
        case .inactive, .searching:
            Text("Looking for your workouts")
        case let .restoring(workouts):
            HStack(spacing: Space.xs) {
                Text("Restoring")
                count(workouts)
                Text(Self.noun(workouts))
            }
        case let .restored(workouts):
            HStack(spacing: Space.xs) {
                count(workouts)
                Text("\(Self.noun(workouts)) restored")
            }
            .foregroundStyle(Ink.primary)
        }
    }

    private func count(_ workouts: Int) -> some View {
        DigitTicker(
            value: Double(workouts),
            font: Typography.metricInline,
            color: Ink.primary
        )
        .fixedSize()
    }

    private var spokenStatus: String {
        switch phase {
        case .inactive, .searching:
            "Looking for your workouts"
        case let .restoring(workouts):
            "Restoring, \(workouts) \(Self.noun(workouts)) so far"
        case let .restored(workouts):
            "\(workouts) \(Self.noun(workouts)) restored"
        }
    }

    static func noun(_ workouts: Int) -> String {
        workouts == 1 ? "workout" : "workouts"
    }
}

extension CloudRestorePhase {
    /// The VoiceOver announcement for a finished restore, if any.
    var completionAnnouncement: String? {
        guard case let .restored(workouts) = self else { return nil }
        return "\(workouts) \(CloudRestoreStatus.noun(workouts)) restored from iCloud"
    }
}

#Preview("Restore phases") {
    VStack(spacing: Space.lg) {
        CloudRestoreStatus(phase: .searching)
        CloudRestoreStatus(phase: .restoring(workouts: 12))
        CloudRestoreStatus(phase: .restored(workouts: 37))
    }
    .padding()
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .screenBackground()
    .preferredColorScheme(.dark)
}
