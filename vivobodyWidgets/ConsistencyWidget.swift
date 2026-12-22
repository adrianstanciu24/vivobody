//
//  ConsistencyWidget.swift
//  vivobodyWidgets
//
//  The "Consistency" widget — medium family only. The weekly-volume
//  sparkline sits over the six-month training heatmap, with the matching
//  days-trained total and intensity legend.
//

import SwiftUI
import VivoKit
import WidgetKit

struct ConsistencyWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(
            kind: WidgetShared.consistencyKind,
            provider: SnapshotProvider(
                key: WidgetShared.consistencySnapshotKey,
                galleryPlaceholder: ConsistencySnapshot.placeholder,
                empty: ConsistencySnapshot.empty,
                refreshInterval: 24 * 60 * 60
            )
        ) { entry in
            ConsistencyWidgetView(snapshot: entry.snapshot)
        }
        .configurationDisplayName("Consistency")
        .description("Your six-month training heatmap.")
        .supportedFamilies([.systemMedium])
        .contentMarginsDisabled()
    }
}

struct ConsistencyWidgetView: View {
    let snapshot: ConsistencySnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            WidgetCardHeader(title: "Consistency", timeframe: "Last 6 months")
            HStack(spacing: Space.lg) {
                VStack(spacing: Space.sm) {
                    WeeklyVolumeSparkline(values: snapshot.weeklyVolume)
                    ConsistencyHeatmapGrid(weeks: snapshot.weeks)
                        .accessibilityLabel("Training heatmap, \(daysTrainedAccessibilityLabel) in the last six months")
                }
                VStack(alignment: .trailing, spacing: 0) {
                    Text(snapshot.daysTrained, format: .number)
                        .font(.system(size: 54, weight: .bold))
                        .tracking(-2)
                        .lineLimit(1)
                        .minimumScaleFactor(0.65)
                    Text(daysTrainedLabel).notation()
                    Spacer(minLength: 4)
                    HeatmapLegend()
                }
                .fixedSize(horizontal: true, vertical: false)
            }
        }
        .foregroundStyle(Ink.primary)
        .padding(16)
        .widgetURL(URL(string: "vivobody://insights/consistency"))
        .widgetBackground()
    }

    private var daysTrainedLabel: String {
        snapshot.daysTrained == 1 ? "day trained" : "days trained"
    }

    private var daysTrainedAccessibilityLabel: String {
        "\(snapshot.daysTrained) \(daysTrainedLabel)"
    }
}
