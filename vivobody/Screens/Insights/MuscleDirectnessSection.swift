//
//  MuscleDirectnessSection.swift
//  vivobody
//
//  Targeted/supporting shares explain how each muscle was trained. The preview
//  leads with intentional work; full rosters, sources, and
//  authored primary-target examples are one navigation level away.
//

import SwiftData
import SwiftUI
import VivoKit

struct MuscleDirectnessSection: View {
    let report: MuscleDirectness
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        NavigationLink {
            MuscleDirectnessList(report: report)
        } label: {
            VStack(alignment: .leading, spacing: Space.lg) {
                SectionHeader(title: "How muscles are trained", trailing: "all time", showsDisclosure: true)
                card
            }
            .contentShape(Rectangle())
            .multilineTextAlignment(.leading)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("insightsMuscleDirectnessLink")
        .accessibilityLabel(accessibilityLabel)
        .accessibilityHint("Opens every muscle, contributing exercises, and targeted exercise examples")
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: Space.lg) {
            let rows = Array(report.ranked.prefix(dynamicTypeSize.isAccessibilitySize ? 1 : 3))
            if !rows.isEmpty {
                VStack(alignment: .leading, spacing: Space.lg) {
                    ForEach(rows) { row in
                        MuscleRoleBeam(row: row)
                    }
                }
            } else {
                Text("No muscle work recorded")
                    .font(Typography.body).foregroundStyle(Ink.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var accessibilityLabel: String {
        let rows = report.ranked.prefix(dynamicTypeSize.isAccessibilitySize ? 1 : 3).map { row in
            "\(row.muscle.displayName): \(roleSummary(row))."
        }.joined(separator: " ")
        return "How muscles are trained. All time. \(muscleDirectnessCaption) \(rows.isEmpty ? "No muscle work recorded." : rows)"
    }
}

private struct MuscleDirectnessList: View {
    let report: MuscleDirectness

    var body: some View {
        ReportPrintScroll { topInset in
            LazyVStack(alignment: .leading, spacing: 0) {
                ReportPrintHeader(
                    topInset: topInset,
                    title: "Muscle work",
                    countLabel: CountLabel.string(report.trained.count, "muscle"),
                    headingID: "muscleDirectnessRoster"
                )
                group("Targeted work", rows: report.targeted)
                group("Supporting work only", rows: report.supportingOnly)
                if report.trained.isEmpty {
                    Text("No muscle work recorded")
                        .foregroundStyle(Ink.secondary)
                        .padding(Space.gutter)
                }
            }
            .padding(.bottom, Space.section)
        }
    }

    @ViewBuilder
    private func group(_ title: String, rows: [MuscleDirectness.Row]) -> some View {
        if !rows.isEmpty {
            HStack(alignment: .firstTextBaseline) {
                Text(title.uppercased())
                    .font(.headline.bold())
                    .accessibilityLabel(title)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Text(rows.count.formatted())
                    .font(.subheadline.monospaced())
                    .foregroundStyle(Ink.secondary)
            }
            .foregroundStyle(Ink.studio)
            .padding(.horizontal, Space.gutter)
            .padding(.top, Space.xl)
            .padding(.bottom, Space.md)
            ForEach(rows) { row in
                rowLink(row)
            }
        }
    }

    private func rowLink(_ row: MuscleDirectness.Row) -> some View {
        NavigationLink {
            MuscleDirectnessDetail(row: row)
        } label: {
            VStack(spacing: 0) {
                Divider()
                MuscleRoleBeam(row: row, roster: true)
                    .padding(.vertical, Space.lg)
            }
            .padding(.horizontal, Space.gutter)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("muscleDirectness-\(row.muscle.rawValue)")
    }
}

private struct MuscleDirectnessDetail: View {
    let row: MuscleDirectness.Row

    var body: some View {
        InsightsDrilloutScreen(title: row.muscle.displayName) {
            VStack(alignment: .leading, spacing: Space.xxl) {
                VStack(alignment: .leading, spacing: Space.lg) {
                    Text("All time").panelLegend()
                    MuscleRoleBeam(row: row)
                }
                .padding(Space.xl).contentCard()
                if !row.targetedSources.isEmpty {
                    ExerciseSourceBreakdown(
                        title: "Targeted exercises",
                        caption: "Breakdown of \(targetedPercentage)% targeted work",
                        sources: row.targetedSources,
                        total: row.direct,
                        tint: Tint.primary,
                        textTint: Tint.primaryText,
                        roleLabel: "targeted work"
                    )
                }
                if !row.supportingSources.isEmpty {
                    ExerciseSourceBreakdown(
                        title: "Supporting exercises",
                        caption: "Breakdown of \(supportingPercentage)% supporting work",
                        sources: row.supportingSources,
                        total: row.indirect,
                        tint: Ink.secondary,
                        textTint: Ink.secondary,
                        roleLabel: "supporting work"
                    )
                }
                examplesSection
            }
        }
    }

    private var examplesSection: some View {
        VStack(alignment: .leading, spacing: Space.md) {
            Text("Targeted exercise examples").font(Typography.title)
                .accessibilityIdentifier("musclePrimaryExamples").accessibilityAddTraits(.isHeader)
            if row.examples.isEmpty {
                Text("No primary-target example in the catalog.")
                    .font(Typography.body).foregroundStyle(Ink.secondary)
            }
            ForEach(row.examples) { example in
                exampleLink(example)
            }
        }
    }

    private func exampleLink(_ example: MuscleDirectness.Example) -> some View {
        NavigationLink {
            InsightsCatalogExerciseDestination(catalogID: example.id)
        } label: {
            HStack(spacing: Space.md) {
                VStack(alignment: .leading, spacing: Space.xs) {
                    Text(example.name).font(Typography.headline).foregroundStyle(Ink.primary)
                    Text(example.equipment.displayName).font(Typography.caption).foregroundStyle(Ink.secondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").foregroundStyle(Ink.tertiary)
            }
            .frame(minHeight: 44).padding(Space.lg).contentCard()
        }
        .buttonStyle(.plain)
    }

    private var supportingPercentage: Int {
        Int((row.indirectShare * 100).rounded())
    }

    private var targetedPercentage: Int {
        100 - supportingPercentage
    }
}

private struct ExerciseSourceBreakdown: View {
    let title: String
    let caption: String
    let sources: [MuscleDirectness.Source]
    let total: Double
    let tint: Color
    let textTint: Color
    let roleLabel: String

    var body: some View {
        VStack(alignment: .leading, spacing: Space.lg) {
            VStack(alignment: .leading, spacing: Space.xs) {
                Text(title).font(Typography.title).accessibilityAddTraits(.isHeader)
                Text(caption).font(Typography.caption).foregroundStyle(Ink.secondary)
            }
            VStack(alignment: .leading, spacing: 0) {
                ForEach(sources) { source in
                    ExerciseSourceShareRow(
                        source: source, total: total, tint: tint, textTint: textTint, roleLabel: roleLabel
                    )
                    if source.id != sources.last?.id {
                        SectionDivider().padding(.vertical, Space.lg)
                    }
                }
            }
            .padding(Space.xl).contentCard()
        }
    }
}

private struct ExerciseSourceShareRow: View {
    let source: MuscleDirectness.Source
    let total: Double
    let tint: Color
    let textTint: Color
    let roleLabel: String
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var share: Double {
        total > 0 ? min(1, max(0, source.sets / total)) : 0
    }

    private var percentage: Int {
        Int((share * 100).rounded())
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.md) {
            let layout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: Space.xs))
                : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: Space.md))
            layout {
                Text(source.name)
                    .font(Typography.headline).foregroundStyle(Ink.primary)
                    .fixedSize(horizontal: false, vertical: true)
                if !dynamicTypeSize.isAccessibilitySize {
                    Spacer(minLength: 0)
                }
                Text("\(percentage)%")
                    .font(Typography.statValueCompact).foregroundStyle(textTint)
                    .monospacedDigit().fixedSize()
            }
            FractionBar(value: share, track: Surface.edge, fill: tint.gradient, height: InstrumentBarHeight.micro)
                .accessibilityHidden(true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(source.name), \(percentage) percent of \(roleLabel)")
    }
}

private let muscleDirectnessCaption = "Targeted work comes from exercises aimed at a muscle. Supporting work comes from exercises where it helps."

private func roleSummary(_ row: MuscleDirectness.Row) -> String {
    guard row.total > 0 else { return "No recorded work" }
    if row.direct == 0 {
        return "Supporting work only"
    }
    if row.indirect == 0 {
        return "Targeted work only"
    }
    let supporting = Int((row.indirectShare * 100).rounded())
    return "\(100 - supporting)% targeted · \(supporting)% supporting"
}

private struct MuscleRoleBeam: View {
    let row: MuscleDirectness.Row
    var roster = false
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            HStack {
                Text(row.muscle.displayName)
                    .font(roster ? .title2.bold() : Typography.headline)
                    .tracking(roster ? -0.7 : 0)
                    .foregroundStyle(roster ? Ink.studio : Ink.primary)
                    .fixedSize(horizontal: false, vertical: true)
                if roster {
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.subheadline.bold())
                        .foregroundStyle(Ink.secondary)
                }
            }
            if row.total > 0 {
                if row.direct == 0 || row.indirect == 0 {
                    Text(roleSummary(row))
                        .font(shareFont)
                        .foregroundStyle(row.direct == 0 ? Ink.secondary : Tint.primaryText)
                } else {
                    let supporting = Int((row.indirectShare * 100).rounded())
                    let layout = dynamicTypeSize.isAccessibilitySize
                        ? AnyLayout(VStackLayout(alignment: .leading, spacing: Space.xs))
                        : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: Space.sm))
                    layout {
                        Text("\(100 - supporting)% targeted").foregroundStyle(Tint.primaryText)
                        if !dynamicTypeSize.isAccessibilitySize {
                            Spacer(minLength: 0)
                        }
                        Text("\(supporting)% supporting").foregroundStyle(Ink.secondary)
                    }
                    .font(shareFont).monospacedDigit()
                    .fixedSize(horizontal: false, vertical: true)
                }
                GeometryReader { proxy in
                    let share = 1 - row.indirectShare
                    let gap: CGFloat = share > 0 && share < 1 ? 3 : 0
                    let width = max(0, proxy.size.width - gap)
                    HStack(spacing: gap) {
                        if share > 0 {
                            Rectangle().fill(Tint.primary)
                                .frame(width: width * share)
                        }
                        if share < 1 {
                            Rectangle().fill(Ink.tertiary.opacity(Opacity.soft))
                                .overlay {
                                    if roster {
                                        Canvas { context, size in
                                            var stripes = Path()
                                            for x in stride(from: -size.height, to: size.width, by: 5) {
                                                stripes.move(to: CGPoint(x: x, y: size.height))
                                                stripes.addLine(to: CGPoint(x: x + size.height, y: 0))
                                            }
                                            context.stroke(stripes, with: .color(Ink.secondary), lineWidth: 2)
                                        }
                                        .clipped()
                                    }
                                }
                                .frame(width: width * (1 - share))
                        }
                    }
                }
                .frame(height: roster ? 10 : 8)
            } else {
                Text("No recorded work").font(Typography.caption).foregroundStyle(Ink.secondary)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(row.muscle.displayName), \(roleSummary(row)), all time")
    }

    private var shareFont: Font {
        roster ? .subheadline.monospaced().weight(.medium) : Typography.headline
    }
}

private struct InsightsCatalogExerciseDestination: View {
    @Query private var items: [ExerciseCatalogItem]

    init(catalogID: String) {
        var descriptor = FetchDescriptor<ExerciseCatalogItem>(
            predicate: #Predicate { $0.catalogID == catalogID }
        )
        descriptor.fetchLimit = 1
        _items = Query(descriptor)
    }

    var body: some View {
        if let item = items.first {
            ExerciseDetailScreen(item: item, onPickAndDismiss: nil)
        } else {
            ContentUnavailableView("Exercise unavailable", systemImage: "dumbbell")
        }
    }
}
