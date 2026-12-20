//
//  InsightsCards.swift
//  vivobody
//
//  Chapters share one vertical axis, even when their instruments
//  occupy separate lanes on either side of a fold.
//

import SwiftUI
import VivoKit

enum InsightsChapter: Int, CaseIterable, Identifiable {
    case anatomy = 1, performance, rhythm, balance

    var id: Self {
        self
    }

    var title: String {
        switch self {
        case .anatomy: "Anatomy"
        case .performance: "Performance"
        case .rhythm: "Rhythm"
        case .balance: "Balance"
        }
    }

    var scope: String {
        switch self {
        case .anatomy: "All time"
        case .performance: "12-week load"
        case .rhythm: "6 months"
        case .balance: "All-time pairs"
        }
    }
}

struct InsightsReport: View {
    let reports: SessionAnalytics.InsightsReports?
    let lanes: DashboardLanes?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @AccessibilityFocusState(for: .voiceOver) private var heading: InsightsChapter?
    @State private var destination: InsightsChapter?
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var pastMap = false
    @State private var reached: Set<InsightsChapter> = []
    @State private var atEnd = false

    private var barHeight: CGFloat {
        typeSize.isAccessibilitySize && lanes == nil ? 96 : 50
    }

    private var current: InsightsChapter {
        if atEnd {
            return .balance
        }
        return InsightsChapter.allCases.last(where: reached.contains) ?? .anatomy
    }

    private var showsNavigator: Bool {
        pastMap || !reached.isEmpty
    }

    var body: some View {
        let height = barHeight
        return ScrollViewReader { proxy in
            ScrollView(.vertical) {
                VStack(spacing: 0) {
                    InsightsAnatomy(heatmap: reports?.deep.anatomy, lanes: lanes, pastMap: $pastMap)
                        .padding(.top, lanes == nil ? Space.sm : Space.lg)

                    ForEach(InsightsChapter.allCases) { chapter in
                        InsightsChapterContent(chapter: chapter, reports: reports, lanes: lanes, heading: $heading)
                            .padding(.top, barHeight + Space.sm)
                            .id(chapter)
                            .onGeometryChange(for: Bool.self) {
                                $0.frame(in: .named("insightsViewport")).minY <= height
                            } action: { visible in
                                if visible {
                                    reached.insert(chapter)
                                } else {
                                    reached.remove(chapter)
                                }
                            }
                    }
                }
                .padding(.horizontal, lanes == nil ? Space.gutter : 0)
                .padding(.bottom, Space.xxl)
            }
            .scrollBounceBehavior(.basedOnSize, axes: .vertical)
            .scrollEdgeEffectStyle(.soft, for: .bottom)
            .onScrollGeometryChange(for: Bool.self) { geometry in
                geometry.contentOffset.y + geometry.containerSize.height >= geometry.contentSize.height + geometry.contentInsets.bottom - 1
            } action: { _, end in atEnd = end }
            .coordinateSpace(name: "insightsViewport")
            .accessibilityIdentifier("insightsScroll")
            .onScrollPhaseChange { _, phase in
                if phase != .animating {
                    destination = nil
                }
            }
            .onChange(of: current) {
                if current == destination {
                    destination = nil
                }
            }
            .overlay(alignment: .top) {
                ZStack {
                    if showsNavigator {
                        InsightsNavigator(current: destination ?? current, lanes: lanes, height: barHeight) { chapter in
                            let instant = reduceMotion || voiceOver
                            if chapter != (destination ?? current) {
                                Haptics.selection()
                            }
                            // Skip the intermediate underlines on a multi-chapter jump.
                            destination = instant || chapter == current ? nil : chapter
                            withAnimation(instant ? nil : .timingCurve(0.24, 0.72, 0.20, 1, duration: 0.38)) {
                                proxy.scrollTo(chapter, anchor: .top)
                            }
                            if voiceOver {
                                heading = chapter
                            }
                        }
                        .transition(.opacity)
                    }
                }
                .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: showsNavigator)
            }
        }
    }
}

private struct InsightsNavigator: View {
    let current: InsightsChapter
    let lanes: DashboardLanes?
    let height: CGFloat
    let select: (InsightsChapter) -> Void

    @Namespace private var underline
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let stacked = typeSize.isAccessibilitySize && lanes == nil
        let layout = stacked ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: lanes?.separation ?? 0))
        layout {
            pair(.anatomy, .performance)
                .frame(width: lanes?.width(of: .leading))
            pair(.rhythm, .balance)
                .frame(width: lanes?.width(of: .trailing))
        }
        .frame(height: height)
        .padding(.horizontal, lanes == nil ? Space.xs : Space.gutter)
        .background(.black, ignoresSafeAreaEdges: .top)
        .overlay(alignment: .bottom) { Divider() }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.17), value: current)
        .accessibilityElement(children: .contain)
        .accessibilitySortPriority(10)
    }

    private func pair(_ first: InsightsChapter, _ second: InsightsChapter) -> some View {
        HStack(spacing: 0) {
            item(first)
            item(second)
        }
        .frame(maxWidth: .infinity)
    }

    private func item(_ chapter: InsightsChapter) -> some View {
        let selected = chapter == current
        return Button { select(chapter) } label: {
            Text(chapter.title)
                .font(.system(.subheadline, design: .rounded, weight: .semibold))
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .lineLimit(1)
                .minimumScaleFactor(0.62)
                .foregroundStyle(selected ? Ink.studio : Ink.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
                .overlay(alignment: .bottom) {
                    if selected {
                        Rectangle().fill(Tint.primary).frame(height: 2)
                            .padding(.horizontal, Space.sm)
                            .matchedGeometryEffect(id: "chapter", in: underline)
                    }
                }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("insightsJump\(chapter.title)")
        .accessibilityHint("Jump to \(chapter.title), \(chapter.scope)")
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityValue(selected ? "Current chapter" : "")
    }
}

private struct InsightsChapterContent: View {
    let chapter: InsightsChapter
    let reports: SessionAnalytics.InsightsReports?
    let lanes: DashboardLanes?
    let heading: AccessibilityFocusState<InsightsChapter?>.Binding

    var body: some View {
        VStack(alignment: .leading, spacing: Space.lg) {
            VStack(alignment: .leading, spacing: Space.md) {
                HStack(spacing: Space.md) {
                    Text("0\(chapter.rawValue)")
                        .font(.system(.caption, design: .monospaced, weight: .semibold))
                        .foregroundStyle(Tint.primary)
                    Rectangle().fill(Ink.primary.opacity(0.23)).frame(height: 1)
                    if chapter == .anatomy {
                        Text(chapter.scope).instrumentCaption()
                    }
                }
                .accessibilityHidden(true)
                Text(chapter.title)
                    .font(.system(size: 47, weight: .semibold, design: .rounded))
                    .tracking(-1.8)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityValue(chapter.scope)
                    .accessibilityFocused(heading, equals: chapter)
                    .accessibilityIdentifier("insightsChapter\(chapter.title)")
            }
            .horizontallyPlaced(in: lanes?.leading)
            .padding(.top, Space.lg)

            if let reports {
                if chapter == .rhythm {
                    ConsistencySection(report: reports.deep.consistency,
                                       allTimeSessionsPerWeek: reports.core.overview.averageWorkoutsPerWeek, lanes: lanes)
                } else {
                    InsightsColumns(lanes: lanes) {
                        leading(reports)
                    } trailing: {
                        trailing(reports)
                    }
                }
            } else {
                chartOutline
                    .horizontallyPlaced(in: lanes?.leading)
                    .accessibilityHidden(true)
            }
        }
        .environment(\.sectionTitleFont, .system(.title, design: .rounded, weight: .bold))
        .background(alignment: .top) {
            LinearGradient(colors: [.white.opacity(0.105), .clear], startPoint: .top, endPoint: .bottom)
                .frame(height: 300)
                .padding(.horizontal, lanes == nil ? -Space.gutter : 0)
                .allowsHitTesting(false)
        }
    }

    private var chartOutline: some View {
        VStack(alignment: .leading, spacing: Space.lg) {
            Text("Training summary").font(Typography.headline).redacted(reason: .placeholder)
            switch chapter {
            case .anatomy:
                HStack(spacing: Space.sm) {
                    ForEach(0 ..< 6, id: \.self) { _ in
                        RoundedRectangle(cornerRadius: Radius.small).strokeBorder()
                    }
                }
                .frame(height: 140)
            case .performance:
                VStack(spacing: Space.xl) {
                    ForEach(0 ..< 5, id: \.self) { _ in
                        Rectangle().frame(height: 1)
                    }
                }
            case .rhythm:
                Canvas { context, size in
                    let step = size.width / 26
                    for week in 0 ..< 26 {
                        for day in 0 ..< 7 {
                            let cell = CGRect(x: CGFloat(week) * step, y: CGFloat(day) * step, width: step, height: step)
                            context.fill(Path(ellipseIn: cell.insetBy(dx: 2, dy: 2)), with: .foreground)
                        }
                    }
                }
                .aspectRatio(26.0 / 7, contentMode: .fit)
            case .balance:
                ForEach(0 ..< 4, id: \.self) { _ in
                    HStack(spacing: Space.xs) {
                        Capsule()
                        Capsule()
                    }
                    .frame(height: 8)
                }
            }
        }
        .foregroundStyle(Ink.primary.opacity(0.14))
    }

    @ViewBuilder private func leading(_ reports: SessionAnalytics.InsightsReports) -> some View {
        switch chapter {
        case .anatomy:
            SignatureSection(signature: TrainingSignature(groupVolume: reports.core.groupVolume,
                                                          cadence: reports.core.overview.averageWorkoutsPerWeek), volume: reports.core.volume)
        case .performance:
            TrainingLoadSection(report: reports.core.load)
        case .balance:
            BalanceInsightsSection(board: reports.deep.symmetry)
        case .rhythm: EmptyView()
        }
    }

    @ViewBuilder private func trailing(_ reports: SessionAnalytics.InsightsReports) -> some View {
        let deep = reports.deep
        switch chapter {
        case .anatomy:
            MuscleDirectnessSection(report: deep.muscleDirectness)
        case .performance:
            InsightsStrength(core: reports.core)
        case .balance:
            MovementCoverageSection(report: deep.movementCoverage)
            ExerciseMixLink(board: deep.dominance, split: deep.composition)
            RepMixLink(mix: IntensityMix(weeks: deep.intensityWeeks), weeks: deep.intensityWeeks, migration: deep.migration)
        case .rhythm: EmptyView()
        }
    }
}

enum InsightsSpacing {
    static let chart: CGFloat = 40
}

struct InsightsColumns<Leading: View, Trailing: View>: View {
    let lanes: DashboardLanes?
    var spacing: CGFloat = InsightsSpacing.chart
    @ViewBuilder let leading: () -> Leading
    @ViewBuilder let trailing: () -> Trailing

    var body: some View {
        let layout = if let lanes {
            AnyLayout(HStackLayout(alignment: .top, spacing: lanes.separation))
        } else {
            AnyLayout(VStackLayout(alignment: .leading, spacing: spacing))
        }
        layout {
            VStack(alignment: .leading, spacing: spacing) { leading() }
                .frame(width: lanes?.width(of: .leading))
            VStack(alignment: .leading, spacing: spacing) { trailing() }
                .frame(width: lanes?.width(of: .trailing))
        }
        .padding(.leading, lanes?.leading.lowerBound ?? 0)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
