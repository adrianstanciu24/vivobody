import SwiftUI
import VivoKit

struct MeBodyWeightSection: View {
    let entries: [BodyWeightEntry]
    let unit: WeightUnit
    let onLogWeight: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())
        VStack(alignment: .leading, spacing: Space.sm) {
            layout {
                MeHeading(title: "Body weight")
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button(action: onLogWeight) {
                    Label("Log", systemImage: "plus")
                        .font(Typography.headline)
                        .foregroundStyle(Tint.primaryText)
                        .frame(minWidth: Space.tapMin, minHeight: Space.tapMin)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Log weight")
            }
            if let latest = entries.first {
                NavigationLink {
                    BodyWeightDetail()
                } label: {
                    layout {
                        VStack(alignment: .leading, spacing: Space.xs) {
                            HStack(alignment: .lastTextBaseline, spacing: Space.xs) {
                                Text(WeightFormatter.string(latest.weight, unit: unit, fractionDigits: 1, includeUnit: false))
                                    .font(.system(.largeTitle, weight: .semibold))
                                    .monospacedDigit()
                                Text(unit.symbol).font(Typography.metricUnit)
                            }
                            if entries.count > 1 {
                                let delta = WeightFormatter.deltaString(latest.weight - entries[1].weight, unit: unit, fractionDigits: 1)
                                Text("\(delta) since last entry")
                                    .font(Typography.caption)
                                    .foregroundStyle(Ink.secondary)
                            }
                            Text("Last logged \(latest.date.formatted(date: .abbreviated, time: .omitted))")
                                .font(.caption.monospaced())
                                .foregroundStyle(Ink.secondary)
                        }
                        .lineLimit(nil)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        if entries.count > 1 {
                            MiniChart(values: entries.reversed().map(\.weight), lineColor: Tint.inProgress,
                                      fillColor: Tint.inProgress, accessibilityLabel: "Body weight trend")
                                .frame(width: 96, height: 40)
                        }
                        if !typeSize.isAccessibilitySize {
                            Image(systemName: "chevron.right").foregroundStyle(Ink.secondary).accessibilityHidden(true)
                        }
                    }
                    .contentShape(Rectangle())
                    .accessibilityElement(children: .combine)
                }
                .buttonStyle(.plain)
                .accessibilityHint("Opens body weight details")
            }
        }
    }
}
