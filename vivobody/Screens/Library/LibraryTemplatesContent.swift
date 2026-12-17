//
//  LibraryTemplatesContent.swift
//  vivobody
//
//  Each workout appears once, even when it contributes to several training days.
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
    @State private var searching = false
    @FocusState private var searchFocused: Bool
    @State private var selectedID: UUID?
    @State private var editor: TemplateEditorTarget?
    @State private var weekday: Int?
    @State private var building = false

    private var rows: [WorkoutTemplate] {
        let search = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if searching {
            return templates.filter { search.isEmpty || $0.name.localizedCaseInsensitiveContains(search) }
        }
        if let weekday {
            return templates.filter { $0.isScheduled(on: weekday) }
        }
        let today = Calendar.current.component(.weekday, from: Date())
        let scheduled = templates.filter(\.isScheduled)
        return scheduled.filter { $0.isScheduled(on: today) } + scheduled.filter { !$0.isScheduled(on: today) }
            + templates.filter { !$0.isScheduled }
    }

    var body: some View {
        let matches = rows
        let wide = displayLayout.showsBrowserDetail
        HStack(spacing: 0) {
            LibraryTemplatesContent(
                appState: appState, templates: templates, rows: matches, showsDetailBeside: wide,
                selectedID: $selectedID, templateEditorTarget: $editor, weekday: $weekday,
                searching: searching,
                onCreateTemplate: create, onBuild: { building = true }
            )
            .frame(maxWidth: .infinity)
            .safeAreaInset(edge: .top, spacing: 0) {
                if searching {
                    searchBar
                }
            }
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
        .navigationTitle("Routines")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if !templates.isEmpty {
                if !searching {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Search", systemImage: "magnifyingglass") { searching = true }
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu("Create routine", systemImage: "plus") {
                        Button("Build my week", systemImage: "calendar.badge.plus") { building = true }
                        Button("Create a workout", systemImage: "plus", action: create)
                    }
                    .accessibilityIdentifier("routineCreate")
                }
            }
        }
        .sheet(item: $editor) { target in
            TemplateEditorScreen(target: target, initialDay: weekday, onSaved: saved)
        }
        .sheet(isPresented: $building) {
            StrengthRoutineBuilderScreen(onSaved: saved)
        }
        .onChange(of: templates.isEmpty) { _, empty in
            if empty {
                closeSearch()
            }
        }
    }

    private var searchBar: some View {
        HStack(spacing: Space.sm) {
            HStack(spacing: Space.sm) {
                Image(systemName: "magnifyingglass").accessibilityHidden(true)
                TextField("Search workouts", text: $query)
                    .focused($searchFocused)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.search)
                    .frame(minHeight: Space.tapMin)
                    .onAppear { searchFocused = true }
                if !query.isEmpty {
                    Button {
                        query = ""
                        searchFocused = true
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .frame(width: Space.tapMin, height: Space.tapMin)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("Clear text")
                }
            }
            .padding(.leading, Space.lg)
            .background(Surface.cardTintBright, in: Capsule())
            Button(action: closeSearch) {
                Image(systemName: "xmark")
                    .frame(width: Space.tapMin, height: Space.tapMin)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Close")
        }
        .buttonStyle(.plain)
        .padding(.horizontal, Space.gutter)
        .padding(.vertical, Space.sm)
        .background(Surface.background)
    }

    private func closeSearch() {
        searchFocused = false
        searching = false
        query = ""
    }

    private func saved(_ template: WorkoutTemplate) {
        closeSearch()
        weekday = nil
        selectedID = template.id
    }

    private func create() {
        Haptics.soft()
        editor = .new(sortOrder: templates.count)
    }
}

struct LibraryTemplatesContent: View {
    @Bindable var appState: AppState
    /// Every template in manual order.
    let templates: [WorkoutTemplate]
    /// The search-matched rows in display order.
    let rows: [WorkoutTemplate]
    let showsDetailBeside: Bool
    @Binding var selectedID: UUID?
    @Binding var templateEditorTarget: TemplateEditorTarget?
    @Binding var weekday: Int?
    let searching: Bool
    let onCreateTemplate: () -> Void
    let onBuild: () -> Void

    @Environment(\.modelContext) private var modelContext

    @State private var deletingTemplate: WorkoutTemplate? = nil
    @State private var saveError: SaveErrorBox? = nil

    var body: some View {
        Group {
            if templates.isEmpty {
                emptyState
            } else if searching, rows.isEmpty {
                noMatchesState
            } else {
                list
            }
        }
        .alert(
            "Delete this workout plan?",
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
        let cards = rows.map(TemplateRow.init)
        let firstUnscheduled = cards.first { $0.scheduledWeekdays.isEmpty }?.id
        return List {
            if !searching {
                RoutineWeek(templates: templates, weekday: $weekday)
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets(top: Space.md, leading: Space.gutter, bottom: Space.xl, trailing: Space.gutter))
            }
            ForEach(cards) { row in
                let template = row.template
                VStack(alignment: .leading, spacing: Space.sm) {
                    if !searching, row.id == firstUnscheduled {
                        JournalHeading(title: "Unscheduled", trailing: nil)
                    }
                    TemplateCard(
                        row: row,
                        isSelected: showsDetailBeside && selectedID == row.id,
                        isWorkoutActive: isWorkoutActive,
                        onOpen: { open(template) },
                        onStart: { startWorkout(from: template) }
                    )
                }
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets(top: 0, leading: Space.gutter, bottom: 0, trailing: Space.gutter))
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
            if !searching, rows.isEmpty {
                creationActions
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets(top: Space.xl, leading: Space.gutter, bottom: Space.xl, trailing: Space.gutter))
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .scrollEdgeEffectStyle(.soft, for: .bottom)
    }

    private var creationActions: some View {
        VStack(spacing: Space.md) {
            Button {
                onBuild()
            } label: {
                Label("Build my week", systemImage: "calendar.badge.plus")
                    .frame(maxWidth: .infinity)
            }
            .primaryButtonStyle()
            .accessibilityIdentifier("buildRoutineEntry")
            if !showsDetailBeside || !templates.isEmpty {
                Button(action: onCreateTemplate) {
                    Label("Create a workout", systemImage: "plus")
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: Space.tapMin)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var emptyState: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.lg) {
                Text("Plan your week")
                    .font(.system(.largeTitle, design: .rounded, weight: .semibold))
                    .accessibilityAddTraits(.isHeader)
                Text("Build a strength routine around your schedule and equipment, or create one workout at a time.")
                    .foregroundStyle(Ink.secondary)
                creationActions
            }
            .padding(Space.gutter)
        }
    }

    private var noMatchesState: some View {
        ContentUnavailableView("No matching workouts", systemImage: "magnifyingglass",
                               description: Text("Check the spelling or try a different workout name."))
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
        guard isWorkoutActive || !template.exercises.isEmpty else { return }
        if isWorkoutActive {
            Haptics.soft()
        } else {
            Haptics.crescendo()
        }
        appState.workout.startWorkoutFromTemplate(template)
    }
}

/// List can rebuild a departing row after SwiftData detaches its template.
private struct TemplateRow: Identifiable {
    let id: UUID
    let template: WorkoutTemplate
    let name: String
    let scheduledWeekdays: [Int]
    let exerciseCount: Int
    let totalPlannedSets: Int

    init(_ template: WorkoutTemplate) {
        id = template.id
        self.template = template
        name = template.name
        scheduledWeekdays = template.scheduledWeekdays
        exerciseCount = template.exercises.count
        totalPlannedSets = template.totalPlannedSets
    }
}

private struct TemplateCard: View {
    let row: TemplateRow
    let isSelected: Bool
    let isWorkoutActive: Bool
    let onOpen: () -> Void
    let onStart: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    @AppStorage(SettingsKey.defaultRestSeconds) private var rest = SettingsDefaults.defaultRestSeconds

    var body: some View {
        let today = row.scheduledWeekdays.contains(Calendar.current.component(.weekday, from: Date()))
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Space.xs))
            : AnyLayout(HStackLayout(spacing: Space.sm))
        VStack(spacing: 0) {
            if !row.scheduledWeekdays.isEmpty {
                Divider()
            }
            layout {
                Button(action: onOpen) {
                    details(today: today)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
                Button(action: onStart) {
                    HStack(spacing: Space.xs) {
                        Image(systemName: "play.fill").font(.caption2)
                        Text(isWorkoutActive ? "Resume" : "Start")
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Ink.primary)
                    .padding(.horizontal, Space.md)
                    .frame(minHeight: Space.tapMin)
                    .background(Surface.cardTint, in: Capsule())
                    .fixedSize(horizontal: true, vertical: false)
                }
                .buttonStyle(.borderless)
                .accessibilityIdentifier("templateStart.\(row.name)")
                .accessibilityLabel(isWorkoutActive ? "Resume workout" : "Start \(row.name)")
                .disabled(row.exerciseCount == 0 && !isWorkoutActive)
            }
            .padding(.vertical, Space.xl)
        }
        .background(isSelected ? Surface.cardTint : Color.clear)
    }

    private func details(today: Bool) -> some View {
        let duration = TodayUpNextPresentation.durationEstimate(sets: row.totalPlannedSets, defaultRestSeconds: rest)
        let schedule = WeekdayLabels.summary(row.scheduledWeekdays)
        return VStack(alignment: .leading, spacing: Space.sm) {
            if !row.scheduledWeekdays.isEmpty {
                Text(today ? (row.scheduledWeekdays.count == 1 ? "Today" : "Today  ·  \(schedule)") : schedule)
                    .font(.system(.caption, design: .monospaced, weight: .medium))
                    .textCase(.uppercase)
                    .foregroundStyle(today ? Tint.primaryText : Ink.secondary)
            }
            Text(row.name)
                .font(.title3.weight(.semibold))
                .foregroundStyle(Ink.studio)
            Text([CountLabel.string(row.exerciseCount, "exercise"), CountLabel.string(row.totalPlannedSets, "set"), duration]
                .compactMap(\.self).joined(separator: " · "))
                .font(.subheadline)
                .foregroundStyle(Ink.secondary)
        }
        .frame(maxWidth: .infinity, minHeight: Space.tapMin, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([row.name, CountLabel.string(row.exerciseCount, "exercise"),
                             CountLabel.string(row.totalPlannedSets, "set"), duration,
                             !row.scheduledWeekdays.isEmpty ? "Scheduled \(schedule)" : nil].compactMap(\.self).joined(separator: ", "))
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
