//
//  InsightsAnatomy.swift
//  vivobody
//
import SwiftUI
import VivoKit

struct InsightsAnatomy: View {
    let heatmap: AnatomyHeatmap?
    var lanes: DashboardLanes?
    @Binding var pastMap: Bool

    @State private var period = AnatomyHeatmap.Period.month
    @State private var pick: ThermalFocus.Pick?
    @State private var zoom = AnatomyZoom()
    @State private var showAnalysis = false
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.displayScale) private var displayScale
    @Environment(\.appDisplayLayout) private var layout

    var body: some View {
        let snapshot = heatmap?[period] ?? AnatomyHeatmap.Snapshot()
        let detail = pick.map { snapshot.muscles[$0.muscle] ?? AnatomyHeatmap.Detail() }
        InsightsColumns(lanes: lanes, spacing: Space.sm) {
            stage(snapshot, detail: detail)
                .onGeometryChange(for: Bool.self) {
                    $0.frame(in: .named("insightsViewport")).maxY <= 0
                } action: { pastMap = $0 }
        } trailing: {
            if let pick, let detail, typeSize.isAccessibilitySize {
                MuscleFocusCaption(muscle: pick.muscle, trend: trend(snapshot, detail))
            }
            SegmentedPicker(selection: $period, options: AnatomyHeatmap.Period.allCases,
                            accessibilityLabel: { "Last \($0.label)" })
            { option, selected in
                SegmentedPickerText(text: option.shortLabel, font: .body, isSelected: selected)
            }
            if pick == nil {
                Group {
                    if heatmap == nil {
                        analysisLegend
                    } else {
                        legend(snapshot)
                    }
                }
                .animation(fade, value: heatmap == nil)
            }
            totals(snapshot, detail: detail)
                .accessibilityHidden(heatmap == nil)
                .animation(fade, value: heatmap == nil)
                .padding(.top, Space.sm)
            if let pick, let detail {
                MuscleContributors(muscle: pick.muscle, detail: detail, period: period)
                    .padding(.top, Space.md)
            }
        }
        .task(id: heatmap == nil) {
            guard heatmap == nil else { return }
            try? await Task.sleep(for: .milliseconds(200))
            guard !Task.isCancelled else { return }
            showAnalysis = true
        }
    }

    private var analysisLegend: some View {
        HStack(spacing: Space.sm) {
            Text("Analyzing workouts")
                .instrumentCaption()
                .layoutPriority(1)
            Capsule()
                .fill(LinearGradient(colors: [Tint.primary, Tint.primary.opacity(0.12)],
                                     startPoint: .leading, endPoint: .trailing))
                .frame(height: 2)
                .phaseAnimator(fade == nil ? [true] : [false, true]) { content, bright in
                    content.opacity(bright ? 1 : 0.35)
                } animation: { _ in .easeInOut(duration: 1.4) }
        }
        .opacity(showAnalysis ? 1 : 0)
        .animation(fade, value: showAnalysis)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Analyzing workouts")
        .accessibilityIdentifier("insightsAnalyzing")
    }

    @ViewBuilder
    private func legend(_ snapshot: AnatomyHeatmap.Snapshot) -> some View {
        if snapshot.channels.isEmpty {
            Text("No muscle work logged in the last \(period.label).")
                .font(Typography.caption)
                .foregroundStyle(Ink.secondary)
        } else {
            HStack(spacing: Space.sm) {
                Text("No sets")
                Capsule()
                    .fill(LinearGradient(colors: [Surface.cardTint, Color(red: 0.47, green: 0.14, blue: 0.04), Tint.primary],
                                         startPoint: .leading, endPoint: .trailing))
                    .frame(height: 4)
                Text("Most sets")
            }
            .font(Typography.caption)
            .foregroundStyle(Ink.secondary)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Brighter muscles received more effective sets in the selected period.")
        }
    }

    private func trend(_ snapshot: AnatomyHeatmap.Snapshot, _ detail: AnatomyHeatmap.Detail) -> String {
        guard snapshot.hasPreviousWorkouts else { return "No prior period logged" }
        let delta = detail.sets - detail.previousSets
        let amount = InsightsFormat.setsLabel(abs(delta))
        let change = abs(delta) < 0.05 ? "No change" : "\(delta > 0 ? "+" : "−")\(amount) sets"
        return "\(change) vs prior \(period.label)"
    }

    private func stage(_ snapshot: AnatomyHeatmap.Snapshot, detail: AnatomyHeatmap.Detail?) -> some View {
        let wide = layout.showsDashboardColumns
        let inset = wide ? 0 : Space.gutter
        let bleed: CGFloat = wide ? 0 : 140
        return GeometryReader { proxy in
            let width = proxy.size.width
            let offset = width * 0.036
            ZStack(alignment: .top) {
                if heatmap == nil, showAnalysis {
                    RadialGradient(colors: [Tint.primary.opacity(0.24), .clear], center: .center,
                                   startRadius: 0, endRadius: width * 0.56)
                        .phaseAnimator(fade == nil ? [true] : [false, true]) { content, bright in
                            content.opacity(bright ? 1 : 0.45)
                        } animation: { _ in .easeInOut(duration: 1.4) }
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                        .transition(.opacity.animation(fade))
                }
                masthead(width)
                    .opacity(pick == nil && !zoom.enlarged ? 1 : 0)
                    .animation(fade, value: pick == nil && !zoom.enlarged)
                sculpture(snapshot, detail: detail, height: max(0, proxy.size.height - offset))
                    .accessibilityHidden(heatmap == nil)
                    .padding(.top, offset)
                if let pick, let detail {
                    MuscleFocusOverlay(pick: pick, trend: trend(snapshot, detail), offset: offset, bleed: bleed, close: clearSelection)
                } else if !zoom.enlarged {
                    Text("Training\nheatmap")
                        .instrumentCaption()
                        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                        .frame(maxWidth: .infinity, minHeight: Space.tapMin, alignment: .leading)
                        .padding(.horizontal, Space.gutter)
                        .padding(.top, width * 0.22)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                    Text("Pinch to zoom")
                        .instrumentCaption()
                        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                        .padding(.horizontal, Space.gutter)
                        .padding(.bottom, Space.xs)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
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

    private func sculpture(_ snapshot: AnatomyHeatmap.Snapshot, detail: AnatomyHeatmap.Detail?, height: CGFloat) -> some View {
        let focus = ThermalFocus(pose: zoom.pose, exerciseID: nil, history: true, pick: pick, timeline: true)
        let model = RotatableBodyModel(
            renderHeight: height, channels: snapshot.channels, thermal: focus,
            thermalVisible: !pastMap,
            onPick: handlePick, anatomyZoom: $zoom
        )
        let map = model.frame(height: height)
            .mask { sculptureMask }
            .accessibilityElement(children: .ignore)
            .accessibilityIdentifier("insightsAnatomy")
            .accessibilityLabel(Text("Training heatmap"))
            .accessibilityValue(Text(description(snapshot, detail: detail)))
            .accessibilityHint(Text("Use actions to explore each muscle’s sets, workouts and top exercises."))
        return map
            .accessibilityAction(named: Text("Next muscle")) { inspect(forward: true) }
            .accessibilityAction(named: Text("Previous muscle")) { inspect(forward: false) }
            .accessibilityActions {
                if pick != nil {
                    Button("Clear muscle selection", action: clearSelection)
                }
                if pick == nil, zoom.scale < 4 {
                    Button("Zoom in") { zoom.magnify() }
                }
                if zoom.enlarged, pick == nil {
                    Button("Reset zoom") { zoom = AnatomyZoom() }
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
        guard heatmap != nil else { return }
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
        Haptics.selection()
        pick = next
    }

    private func description(_ snapshot: AnatomyHeatmap.Snapshot, detail: AnatomyHeatmap.Detail?) -> String {
        let subject = pick?.muscle.displayName ?? "Full body"
        let summary = "\(subject), \(InsightsFormat.setsLabel(detail?.sets ?? snapshot.sets)) effective sets in \(period.label)"
        guard zoom.enlarged else { return summary }
        return "\(summary), zoom \(Double(zoom.scale).formatted(.percent.precision(.fractionLength(0))))"
    }

    private func totals(_ snapshot: AnatomyHeatmap.Snapshot, detail: AnatomyHeatmap.Detail?) -> some View {
        let workouts = detail?.workouts ?? snapshot.workouts
        return StatStrip(stats: [
            Stat(value: heatmap == nil ? nil : InsightsFormat.setsLabel(detail?.sets ?? snapshot.sets), label: "Effective sets"),
            Stat(value: heatmap == nil ? nil : workouts.formatted(), label: workouts == 1 ? "Workout" : "Workouts"),
        ], edgeAligned: true)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier("insightsAnatomyTotals")
    }
}
