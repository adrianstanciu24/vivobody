//
//  LibraryTemplatesContent.swift
//  vivobody
//
//  Today's template browser keeps draft editing on phones and live editing beside wide lists.
//

import SwiftData
import SwiftUI
import VivoKit

struct TemplatesScreen: View {
    @Bindable var appState: AppState
    @Environment(\.appDisplayLayout) private var displayLayout
    @Query(sort: [SortDescriptor(\WorkoutTemplate.sortOrder)])
    private var templates: [WorkoutTemplate]
    @State private var query = ""
    @State private var selectedID: UUID?
    @State private var editor: TemplateEditorTarget?

    private var rows: [WorkoutTemplate] {
        let search = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let matches = templates.filter { search.isEmpty || $0.name.localizedCaseInsensitiveContains(search) }
        let weekday = Calendar.current.component(.weekday, from: Date())
        return matches.filter { $0.isScheduled(on: weekday) } + matches.filter { !$0.isScheduled(on: weekday) }
    }

    var body: some View {
        let matches = rows
        let wide = displayLayout.showsBrowserDetail
        HStack(spacing: 0) {
            LibraryTemplatesContent(
                appState: appState,
                templates: templates,
                rows: matches,
                showsDetailBeside: wide,
                selectedID: $selectedID,
                templateEditorTarget: $editor,
                onCreateTemplate: create
            )
            .frame(maxWidth: .infinity)
            if wide {
                Divider()
                Group {
                    if let selected = matches.first(where: { $0.id == selectedID }) {
                        TemplateLiveEditorScreen(template: selected)
                            .id(selected.id)
                    } else if templates.isEmpty {
                        LibraryTemplatesEmptyDetail(onCreate: create)
                    } else {
                        Color.clear
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
        .onChange(of: matches.map(\.id), initial: true) { _, ids in
            selectedID = BrowserSelection.retainOrFirst(selectedID, isValid: ids.contains, first: ids.first)
        }
        .screenBackground()
        .navigationTitle("Templates")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search templates")
        .toolbar {
            if !templates.isEmpty {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("New template", systemImage: "plus", action: create)
                }
            }
        }
        .sheet(item: $editor) { target in
            TemplateEditorScreen(target: target) { template in
                query = ""
                selectedID = template.id
            }
        }
    }

    private func create() {
        guard ProGate.canCreateTemplate(existingCount: templates.count, status: appState.pro.status) else {
            appState.pro.requestUnlock(context: .templateLimit)
            return
        }
        Haptics.soft()
        editor = .new(sortOrder: templates.count)
    }
}

/// List of saved workout plans. Tap a row to
/// edit it: in the modal builder in compact width, or as the live
/// detail beside the list in regular width. Every card carries a Start
/// button (also on swipe-right and long-press), which becomes Resume
/// while a workout is active; swipe-left to delete. Empty state offers
/// an inline create button.
struct LibraryTemplatesContent: View {
    @Bindable var appState: AppState
    /// Every template in manual order.
    let templates: [WorkoutTemplate]
    /// The search-matched rows in display order.
    let rows: [WorkoutTemplate]
    let showsDetailBeside: Bool
    @Binding var selectedID: UUID?
    @Binding var templateEditorTarget: TemplateEditorTarget?
    let onCreateTemplate: () -> Void

    @Environment(\.modelContext) private var modelContext

    @State private var deletingTemplate: WorkoutTemplate? = nil
    @State private var saveError: SaveErrorBox? = nil

    var body: some View {
        Group {
            if templates.isEmpty {
                emptyState
            } else if rows.isEmpty {
                noMatchesState
            } else {
                list
            }
        }
        .alert(
            "Delete this template?",
            isPresented: deleteAlertBinding,
            presenting: deletingTemplate
        ) { template in
            Button("Delete", role: .destructive) {
                deleteTemplate(template)
            }
            Button("Cancel", role: .cancel) {}
        } message: { template in
            Text("\(template.name) · \(CountLabel.string(template.orderedExercises.count, "exercise")). This can't be undone.")
        }
        .saveErrorAlert($saveError)
    }

    // MARK: - List

    private var list: some View {
        List {
            ForEach(rows) { template in
                TemplateCard(
                    template: template,
                    isSelected: showsDetailBeside && selectedID == template.id,
                    isWorkoutActive: isWorkoutActive,
                    onOpen: { open(template) },
                    onStart: { startWorkout(from: template) }
                )
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets(
                    top: 0,
                    leading: Space.sm,
                    bottom: Space.md,
                    trailing: Space.sm
                ))
                .swipeActions(edge: .leading, allowsFullSwipe: true) {
                    Button {
                        startWorkout(from: template)
                    } label: {
                        Label(isWorkoutActive ? "Resume" : "Start", systemImage: "play.fill")
                    }
                    .tint(Tint.inProgress)
                }
                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                    Button(role: .destructive) {
                        deletingTemplate = template
                    } label: {
                        Label("Delete", systemImage: "trash")
                    }
                    // Force red: the app's global lime .tint would
                    // otherwise override the destructive role's color.
                    .tint(.red)
                }
                .contextMenu {
                    Button {
                        startWorkout(from: template)
                    } label: {
                        Label(isWorkoutActive ? "Resume workout" : "Start workout", systemImage: "play.fill")
                    }
                    Button {
                        open(template)
                    } label: {
                        Label("Edit", systemImage: "pencil")
                    }
                    Button(role: .destructive) {
                        deletingTemplate = template
                    } label: {
                        Label("Delete", systemImage: "trash")
                    }
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .scrollEdgeEffectStyle(.soft, for: .bottom)
    }

    // MARK: - Empty states

    /// The empty state keeps one clear manual-creation action. Beside the
    /// detail, that action moves to the detail column.
    private var emptyState: some View {
        ContentUnavailableView {
            Label("No templates yet", systemImage: "list.bullet.clipboard")
        } description: {
            Text("Create a reusable workout to get started.")
        } actions: {
            if !showsDetailBeside {
                Button {
                    onCreateTemplate()
                } label: {
                    Text("Create template")
                }
                .primaryButtonStyle()
            }
        }
    }

    private var noMatchesState: some View {
        ContentUnavailableView.search
    }

    // MARK: - Plumbing

    /// Beside the list, a template opens as its live detail, which saves
    /// each edit as it happens. In compact width it opens the draft
    /// editor sheet, which saves on Save.
    private func open(_ template: WorkoutTemplate) {
        if showsDetailBeside {
            selectedID = template.id
        } else {
            templateEditorTarget = .edit(template)
        }
    }

    private var deleteAlertBinding: Binding<Bool> {
        Binding(
            get: { deletingTemplate != nil },
            set: {
                if !$0 {
                    deletingTemplate = nil
                }
            }
        )
    }

    private func deleteTemplate(_ template: WorkoutTemplate) {
        do {
            try TemplateMutationBoundary(context: modelContext).delete(template)
        } catch {
            saveError = SaveErrorBox(error, situation: .deletion)
            return
        }
        Haptics.soft()
        deletingTemplate = nil
    }

    private var isWorkoutActive: Bool {
        appState.workout.activeSession != nil
    }

    private func startWorkout(from template: WorkoutTemplate) {
        if isWorkoutActive {
            Haptics.soft(playsSound: false)
        } else {
            Haptics.crescendo(sound: .commit)
        }
        appState.workout.startWorkoutFromTemplate(template)
    }
}

// MARK: - Template row

/// A saved plan in the template list. Every row is a card — the list
/// is a stack of plan objects, not text on black — with hierarchy in
/// the surface: a template scheduled for today gets the bright card,
/// a "TODAY" eyebrow, and the bright Start action; the rest get the
/// standard card and a quieter Start action. Every row shares one
/// anatomy: name, an exercise-name preview line, a workload line (set pips grouped per
/// exercise beside the set count as a tabular numeral), and — when
/// pinned — the schedule as a mini ember week strip (scheduled days
/// filled, today's day glowing).
struct TemplateCard: View {
    let template: WorkoutTemplate
    /// True when this template's detail shows beside the list.
    var isSelected = false
    /// While a workout runs, Start reopens it rather than starting anew.
    var isWorkoutActive = false
    let onOpen: () -> Void
    var onStart: (() -> Void)? = nil

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var today: Int {
        Calendar.current.component(.weekday, from: Date())
    }

    private var isToday: Bool {
        template.isScheduled(on: today)
    }

    var body: some View {
        rowContent
            .padding(.horizontal, Space.md)
            .padding(.vertical, isToday ? Space.lg : Space.md)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentCard(bright: isToday)
            .overlay {
                if isSelected {
                    RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                        .strokeBorder(Tint.primaryDim, lineWidth: 1.5)
                }
            }
    }

    /// Open-editor and Start are SIBLING buttons, not nested — a
    /// button inside another button's label gets flattened out of
    /// the accessibility tree and loses its tap target. The open
    /// button stretches to fill everything the Start pill doesn't.
    /// At accessibility text sizes the pill drops below the info so
    /// the template name keeps the full card width.
    private var rowContent: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Space.md))
            : AnyLayout(HStackLayout(alignment: .center, spacing: Space.md))
        return layout {
            Button(action: onOpen) {
                info
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(isSelected ? .isSelected : [])
            if onStart != nil {
                startButton
            }
        }
    }

    private var info: some View {
        VStack(alignment: .leading, spacing: 3) {
            if isToday {
                Text("TODAY")
                    .font(Typography.micro)
                    .tracking(1.2)
                    .foregroundStyle(Tint.primaryText)
                    .padding(.bottom, 1)
            }
            Text(template.name)
                .font(Typography.sectionHeading)
                .foregroundStyle(isToday ? Ink.primary : Ink.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            if !exercisePreview.isEmpty {
                Text(exercisePreview)
                    .font(Typography.caption)
                    .foregroundStyle(isToday ? Ink.tertiary : Ink.quaternary)
                    .lineLimit(1)
            }
            workloadLine
                .padding(.top, Space.sm)
            if template.isScheduled {
                ScheduleStrip(
                    scheduled: Set(template.scheduledWeekdays),
                    today: today
                )
                .padding(.top, Space.xs + 2)
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// First three exercise names — the row's identity. Template
    /// names are abstract ("Lower B"); the lifts inside are not.
    private var exercisePreview: String {
        let names = template.orderedExercises.map(\.name)
        guard !names.isEmpty else { return "" }
        var preview = names.prefix(3).joined(separator: " · ")
        if names.count > 3 {
            preview += "  +\(names.count - 3)"
        }
        return preview
    }

    private var workloadLine: some View {
        HStack(alignment: .center, spacing: Space.sm + 2) {
            SetPipStrip(
                groups: template.orderedExercises.map(\.effectiveSetCount).filter { $0 > 0 },
                tint: isToday ? Ink.secondary : Ink.tertiary
            )
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text("\(template.totalPlannedSets)")
                    .font(Typography.metricInline)
                    .foregroundStyle(isToday ? Ink.primary : Ink.secondary)
                Text(template.totalPlannedSets == 1 ? "set" : "sets")
                    .font(Typography.micro)
                    .foregroundStyle(Ink.quaternary)
            }
        }
    }

    /// The today card keeps the bright accent pill; every other card
    /// gets the neutral glass pill so the scheduled plan still leads.
    private var startButton: some View {
        Button {
            onStart?()
        } label: {
            Text(isWorkoutActive ? "Resume workout" : "Start workout")
                .font(Typography.sectionLabel.weight(.semibold))
                .foregroundStyle(isToday ? Tint.onAccent : Ink.primary)
                .lineLimit(1)
                .fixedSize()
                .padding(.horizontal, Space.lg)
                .frame(minHeight: Space.tapMin)
        }
        .buttonStyle(.borderless)
        .coloredGlassControl(cornerRadius: Radius.pill, fill: isToday ? Tint.primary : nil)
        // Every card has this button, so the identifier carries the
        // template name to keep automation targets unique.
        .accessibilityIdentifier("templateStart.\(template.name)")
        // Resume leaves out the template name: it reopens the running
        // workout, whichever template that came from.
        .accessibilityLabel(isWorkoutActive ? "Resume workout" : "Start \(template.name)")
        .accessibilityHint(isWorkoutActive ? "Returns to the workout in progress." : "")
    }
}

// MARK: - Schedule strip

/// The template's week as seven tiny letter-over-dot cells — the
/// History cadence strip's DNA at miniature scale. A scheduled day
/// is a filled ember (today's ember glows full-bright), an
/// unscheduled day a faint pip that recedes into the card. Replaces
/// the old gray "Mon · Thu" text line: every pinned row now carries
/// a quiet accent texture instead of another string of gray.
struct ScheduleStrip: View {
    let scheduled: Set<Int>
    let today: Int

    var body: some View {
        HStack(spacing: Space.md) {
            ForEach(WeekdayLabels.ordered(), id: \.self) { day in
                cell(for: day)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Scheduled \(WeekdayLabels.summary(Array(scheduled)))")
    }

    private func cell(for day: Int) -> some View {
        let isScheduled = scheduled.contains(day)
        let isToday = day == today
        return VStack(spacing: 3) {
            Text(WeekdayLabels.veryShort(day))
                .font(Typography.micro)
                .foregroundStyle(isScheduled ? Ink.secondary : Ink.quaternary.opacity(0.7))
            Circle()
                .fill(dotColor(isScheduled: isScheduled, isToday: isToday))
                .frame(width: 5, height: 5)
                .shadow(
                    color: isScheduled && isToday ? Tint.primary.opacity(0.55) : .clear,
                    radius: 4
                )
        }
        .frame(width: 14)
    }

    private func dotColor(isScheduled: Bool, isToday: Bool) -> Color {
        guard isScheduled else { return Surface.edge.opacity(0.6) }
        return isToday ? Tint.primary : Tint.primaryDim
    }
}

// MARK: - Set-pip strip

/// Tally-style workload texture: one pip per planned set, grouped
/// per exercise, so each row carries a physical fingerprint of its
/// plan. Decorative — capped so outlier templates can't blow the row
/// width; the numeral beside it carries the exact count.
struct SetPipStrip: View {
    let groups: [Int]
    let tint: Color

    private static let pipCap = 24

    private var cappedGroups: [Int] {
        var remaining = Self.pipCap
        var result: [Int] = []
        for count in groups {
            guard remaining > 0 else { break }
            let take = min(count, remaining)
            result.append(take)
            remaining -= take
        }
        return result
    }

    var body: some View {
        HStack(spacing: Space.sm) {
            ForEach(Array(cappedGroups.enumerated()), id: \.offset) { _, count in
                HStack(spacing: 2.5) {
                    ForEach(0 ..< count, id: \.self) { _ in
                        Capsule()
                            .fill(tint)
                            .frame(width: 3, height: 9)
                    }
                }
            }
        }
        .accessibilityHidden(true)
    }
}
