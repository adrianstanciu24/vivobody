//
//  InsightsAnatomy.swift
//  vivobody
//
//  The date cursor belongs to this instrument alone. The archive's
//  lifetime split and the other reports keep their own time windows.
//

import SwiftUI
import VivoKit

struct InsightsAnatomy: View {
    let timeline: AnatomyTimeline
    var lanes: DashboardLanes?
    @Binding var pastMap: Bool

    @State private var selectedDate: Date?
    @State private var pick: ThermalFocus.Pick?
    @State private var zoom = AnatomyZoom()
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.displayScale) private var displayScale
    @Environment(\.appDisplayLayout) private var layout

    var body: some View {
        let days = timeline.days
        if let index = days.firstIndex(where: { $0.date == selectedDate }) ?? days.indices.last {
            let day = days[index]
            let detail = pick.map { day.muscles[$0.muscle] ?? AnatomyTimeline.Detail() }
            InsightsColumns(lanes: lanes, spacing: Space.sm) {
                stage(day, detail: detail)
                    .onGeometryChange(for: Bool.self) {
                        $0.frame(in: .named("insightsViewport")).maxY <= 0
                    } action: { pastMap = $0 }
            } trailing: {
                if let pick, let detail, typeSize.isAccessibilitySize {
                    MuscleFocusCaption(muscle: pick.muscle, band: detail.band)
                }
                AnatomyScrubber(days: days, index: index, muscle: pick?.muscle) { position in
                    selectedDate = position == days.count - 1 ? nil : days[position].date
                }
                totals(day.fortnight, detail: detail)
                    .padding(.top, Space.sm)
                if let pick, let detail {
                    MuscleContributors(muscle: pick.muscle, detail: detail)
                        .padding(.top, Space.md)
                } else {
                    Text("Brighter fibers reflect sustained training. Pinch to zoom, drag with two fingers to move, or tap a muscle for its history.")
                        .font(Typography.caption)
                        .foregroundStyle(Ink.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, Space.xs)
                }
            }
            .onChange(of: days.last?.date) {
                if !days.contains(where: { $0.date == selectedDate }) {
                    selectedDate = nil
                }
            }
        }
    }

    private func stage(_ day: AnatomyTimeline.Day, detail: AnatomyTimeline.Detail?) -> some View {
        let wide = layout.showsDashboardColumns
        let inset = wide ? 0 : Space.gutter
        let bleed: CGFloat = wide ? 0 : 140
        return GeometryReader { proxy in
            let width = proxy.size.width
            let offset = width * 0.036
            ZStack(alignment: .top) {
                masthead(width)
                    .opacity(pick == nil && !zoom.enlarged ? 1 : 0)
                    .animation(fade, value: pick == nil && !zoom.enlarged)
                sculpture(day, detail: detail, height: max(0, proxy.size.height - offset))
                    .padding(.top, offset)
                if let pick, let detail {
                    MuscleFocusOverlay(pick: pick, band: detail.band, offset: offset, bleed: bleed, close: clearSelection)
                } else {
                    cameraControls(width: width)
                }
            }
        }
        .aspectRatio(wide ? 0.90 : 0.70, contentMode: .fit)
        .frame(maxHeight: wide ? 510 : 630)
        .background {
            GeometryReader { proxy in
                Rectangle().fill(.white)
                    .colorEffect(ShaderLibrary.graphite(.float2(proxy.size), .float(displayScale)))
            }
            .padding(.top, -bleed)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
        .padding(.horizontal, -inset)
    }

    private func cameraControls(width: CGFloat) -> some View {
        HStack {
            if zoom.enlarged {
                Button {
                    Haptics.selection(playsSound: false)
                    zoom = AnatomyZoom()
                } label: {
                    Text("Full body")
                        .frame(minHeight: Space.tapMin)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Reset zoom")
                .accessibilityIdentifier("insightsResetZoom")
            } else {
                Text("Training\nmap")
                    .instrumentCaption()
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            Spacer()
            Button {
                Haptics.selection(playsSound: false)
                zoom.magnify()
            } label: {
                Text("Zoom in")
                    .frame(minWidth: Space.tapMin, minHeight: Space.tapMin)
                    .contentShape(Rectangle())
            }
            .disabled(zoom.scale >= 4)
            .accessibilityValue(Text(Double(zoom.scale).formatted(.percent.precision(.fractionLength(0)))))
            .accessibilityIdentifier("insightsZoomIn")
        }
        .buttonStyle(.plain)
        .font(.system(.subheadline, design: .rounded, weight: .semibold))
        .foregroundStyle(Ink.studio)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .padding(.horizontal, Space.gutter)
        .padding(.top, zoom.enlarged ? 0 : width * 0.22)
    }

    private func masthead(_ width: CGFloat) -> some View {
        var title = AttributedString("INSIGHTS")
        title[..<title.characters.index(before: title.endIndex)].tracking = -width * 0.011
        return Text(title)
            .font(.system(size: width * 0.218, weight: .semibold, design: .rounded))
            .foregroundStyle(Ink.studio)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .frame(maxWidth: .infinity)
            .fixedSize(horizontal: false, vertical: true)
            .frame(height: width * 0.17)
            .padding(.horizontal, Space.gutter)
            .accessibilityLabel("Insights")
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("insightsShapeInstrument")
    }

    private var fade: Animation? {
        reduceMotion || RotatableBodyModel.isStaticBodyForced || ProcessInfo.processInfo.isLowPowerModeEnabled ? nil : .easeOut(duration: 0.18)
    }

    private func sculpture(_ day: AnatomyTimeline.Day, detail: AnatomyTimeline.Detail?, height: CGFloat) -> some View {
        let focus = ThermalFocus(pose: zoom.pose, exerciseID: nil, history: true, pick: pick, timeline: true)
        let model = RotatableBodyModel(
            renderHeight: height, channels: day.channels, thermal: focus,
            thermalVisible: !pastMap,
            onPick: handlePick, anatomyZoom: $zoom
        )
        let map = model.frame(height: height)
            .mask { sculptureMask }
            .accessibilityElement(children: .ignore)
            .accessibilityIdentifier("insightsAnatomy")
            .accessibilityLabel(Text("Training map"))
            .accessibilityValue(Text(description(day, detail: detail)))
            .accessibilityHint(Text("Use actions to explore muscles. The timeline follows the selection."))
        return map
            .accessibilityAction(named: Text("Next muscle")) { inspect(forward: true) }
            .accessibilityAction(named: Text("Previous muscle")) { inspect(forward: false) }
            .accessibilityActions {
                if pick != nil {
                    Button("Clear muscle selection", action: clearSelection)
                }
                if zoom.enlarged, pick == nil {
                    Button("Pan up") { zoom.move(x: 0, y: 0.25) }
                    Button("Pan down") { zoom.move(x: 0, y: -0.25) }
                    Button("Pan left") { zoom.move(x: -0.25, y: 0) }
                    Button("Pan right") { zoom.move(x: 0.25, y: 0) }
                }
            }
    }

    private var sculptureMask: some View {
        let edge: Color = pick == nil && !zoom.enlarged ? .white : .clear
        return LinearGradient(stops: [
            .init(color: edge, location: 0),
            .init(color: .white, location: 0.13),
            .init(color: .white, location: pick == nil ? 0.91 : 0.59),
            .init(color: edge, location: pick == nil ? 1 : 0.94)
        ], startPoint: .top, endPoint: .bottom)
            .animation(fade, value: pick == nil)
    }

    private func handlePick(_ hit: ThermalFocus.Pick?) {
        select(hit?.muscle == pick?.muscle ? nil : hit)
    }

    private func clearSelection() {
        select(nil)
    }

    private func inspect(forward: Bool) {
        let muscles = Muscle.allCases
        let current = pick.flatMap { muscles.firstIndex(of: $0.muscle) }
        let next = forward ? (current ?? -1) + 1 : (current ?? muscles.count) - 1
        select(muscles.indices.contains(next) ? .init(muscle: muscles[next], point: nil) : nil)
    }

    private func select(_ next: ThermalFocus.Pick?) {
        guard pick != next else { return }
        Haptics.selection(playsSound: false)
        pick = next
    }

    private func description(_ day: AnatomyTimeline.Day, detail: AnatomyTimeline.Detail?) -> String {
        guard let pick, let detail else {
            return day.channels.isEmpty ? "No muscle history yet" : "Training attention through \(day.date.formatted(date: .long, time: .omitted))"
        }
        return "\(pick.muscle.displayName), \(detail.band.displayName), \(InsightsFormat.setsLabel(detail.fortnightSets)) effective sets in 14 days"
    }

    private func stats(_ work: AnatomyTimeline.Work, detail: AnatomyTimeline.Detail?) -> [Stat] {
        let sets = Stat(value: InsightsFormat.setsLabel(detail?.fortnightSets ?? work.sets), label: "Effective sets")
        guard let detail else {
            return [sets, Stat(value: work.workouts.formatted(), label: work.workouts == 1 ? "Workout" : "Workouts")]
        }
        let elapsed = detail.daysSinceTraining
        let spoken = switch elapsed {
        case nil: "No training through this date"
        case 0: "Trained on the selected date"
        case 1: "Last trained 1 day earlier"
        case let days?: "Last trained \(days) days earlier"
        }
        return [sets, Stat(value: elapsed?.formatted(), label: "Days since training", accessibilityLabel: spoken)]
    }

    private func totals(_ work: AnatomyTimeline.Work, detail: AnatomyTimeline.Detail?) -> some View {
        let header = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Space.xs))
            : AnyLayout(HStackLayout())
        return VStack(alignment: .leading, spacing: Space.md) {
            header {
                Text("14 days")
                    .instrumentCaption()
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text("Through selected date")
                    .font(Typography.caption)
                    .foregroundStyle(Ink.secondary)
            }
            StatStrip(stats: stats(work, detail: detail), edgeAligned: true)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("insightsAnatomyTotals")
        }
    }
}
