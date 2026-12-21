//
//  HistoryScreen.swift
//  vivobody
//
//  Month queries and receipt selection share a lifetime across compact and split navigation.
//

import SwiftData
import SwiftUI
import VivoKit

struct HistoryScreen: View {
    @Bindable var appState: AppState

    static let pageSize = 60

    @Environment(\.calendar) private var calendar
    @State private var browsedMonth: Date?
    @State private var today = Date.now

    var body: some View {
        let anchor = browsedMonth ?? today
        if let interval = calendar.dateInterval(of: .month, for: anchor) {
            HistoryContent(appState: appState, month: interval, today: today, browsedMonth: $browsedMonth)
                .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
                    today = .now
                }
        }
    }
}

/// The History tab's real body. The live first page remains an `@Query`;
/// older pages append through a keyset cursor so reaching page N never
/// refetches pages 1 ... N-1.
struct HistoryContent: View {
    var appState: AppState

    @Environment(\.modelContext) private var modelContext
    @Environment(\.catalogReady) var catalogReady

    @State private var olderSessions: [WorkoutSession] = []
    @State private var reachedArchiveEnd = false
    @State private var isLoadingPage = false
    @State private var selectedSessionID: UUID?
    @State private var isStartRequested = false
    @State var showsManualLog = false
    @State private var pendingDeletion: HistoryDeletionRequest?
    @State private var saveError: SaveErrorBox?

    @AppStorage(SettingsKey.weightUnit)
    var unitRaw: String = SettingsDefaults.weightUnit

    var unit: WeightUnit {
        WeightUnit(rawValue: unitRaw) ?? .lb
    }

    /// The live newest page. Mid-flight sessions are unarchived and
    /// therefore invisible to this query.
    @Query private var newestSessions: [WorkoutSession]

    let month: DateInterval
    let today: Date
    @Binding var browsedMonth: Date?
    @State var selectedDay: Date?
    @Environment(\.calendar) var calendar
    @Query var monthSessions: [WorkoutSession]
    @Query var oldestSessions: [WorkoutSession]

    /// Only the empty archive's start reads these.
    @Query private var templates: [WorkoutTemplate]

    init(appState: AppState, month: DateInterval, today: Date, browsedMonth: Binding<Date?>) {
        self.month = month
        self.today = today
        _browsedMonth = browsedMonth
        self.appState = appState

        var newest = FetchDescriptor<WorkoutSession>(
            predicate: #Predicate { $0.completedAt != nil },
            sortBy: [SortDescriptor(\.startedAt, order: .reverse)]
        )
        newest.fetchLimit = HistoryScreen.pageSize
        _newestSessions = Query(newest)

        let start = month.start
        let end = month.end
        _monthSessions = Query(
            filter: #Predicate<WorkoutSession> {
                $0.completedAt != nil && $0.completedAt! >= start && $0.completedAt! < end
            },
            sort: [SortDescriptor(\.completedAt, order: .reverse)]
        )
        var oldest = FetchDescriptor<WorkoutSession>(
            predicate: #Predicate { $0.completedAt != nil },
            sortBy: [SortDescriptor(\.completedAt)]
        )
        oldest.fetchLimit = 1
        _oldestSessions = Query(oldest)
    }

    var body: some View {
        BrowserColumns(selection: $selectedSessionID) { navigation in
            Group {
                if sessions.isEmpty {
                    emptyState
                } else {
                    content(navigation: navigation)
                }
            }
            .screenBackground()
            .navigationTitle("History")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $showsManualLog) {
                HistoryWorkoutSheet(controller: appState.workout, day: selectedDay ?? browsedMonth ?? .now,
                                    onSaved: showSavedWorkout)
            }
            .toolbar(sessions.isEmpty || navigation.showsDetailBeside ? .visible : .hidden, for: .navigationBar)
        } detail: { id, navigation in
            sessionDetail(for: id, navigation: navigation)
        }
        .workoutStartFlow(
            isRequested: $isStartRequested,
            workout: appState.workout,
            lastSession: nil,
            templates: templates.inStartOrder,
            scheduledTemplate: sessions.isEmpty ? scheduledTemplate : nil
        )
        .onChange(of: newestSessions.map(\.id), initial: true) { oldIDs, newIDs in
            if oldIDs != newIDs {
                olderSessions.removeAll(keepingCapacity: true)
                reachedArchiveEnd = false
            }
            reconcileSelection()
        }
        .onChange(of: appState.cloudSync.remoteChangeRevision) { _, _ in
            // Another device may have deleted a workout on an appended page,
            // which the live first-page query cannot see.
            pruneRemovedOlderSessions()
            reconcileSelection()
        }
        .onChange(of: selectedDay) { _, day in
            if let day, let session = monthSessions.first(where: { calendar.isDate($0.date, inSameDayAs: day) }) {
                selectedSessionID = session.id
            }
        }
        .onChange(of: month) { _, _ in
            selectedDay = nil
            selectedSessionID = monthSessions.first?.id
        }
        .onChange(of: monthSessions.map(\.id)) { _, _ in
            if let selectedDay, !monthSessions.contains(where: { calendar.isDate($0.date, inSameDayAs: selectedDay) }) {
                self.selectedDay = nil
            }
            if let oldest = oldestSessions.first, oldest.date >= month.end {
                browsedMonth = nil
            }
        }
        .alert(
            "Delete this workout?",
            isPresented: deletionAlertBinding,
            presenting: pendingDeletion
        ) { request in
            Button("Delete", role: .destructive) {
                confirmDeletion(request)
            }
            Button("Cancel", role: .cancel) {}
        } message: { request in
            Text("\(request.summary). It will be removed from History and Insights on all your devices. This can't be undone.")
        }
        .saveErrorAlert($saveError)
    }

    @ViewBuilder
    private func sessionDetail(for id: UUID?, navigation: BrowserNavigation<UUID>) -> some View {
        if let id, let session = sessions.first(where: { $0.id == id }) ?? (try? archivedSession(id)) {
            SessionDetailScreen(
                session: session,
                onDelete: {
                    requestDeletion(of: session, navigation: navigation, fromDetail: true)
                },
                onEdit: { appState.workout.beginEditing(session) },
                timingController: appState.workout,
                onTimingSaved: showSavedWorkout,
                canEdit: catalogReady && appState.workout.canEditArchivedWorkout
            )
        } else if sessions.isEmpty {
            HistoryEmptyDetail(
                appState: appState,
                startsFreshDirectly: WorkoutStartFlow.startsFreshDirectly(lastSession: nil, templates: templates)
            ) {
                isStartRequested = true
            }
            .disabled(!catalogReady)
        } else {
            Color.clear.screenBackground()
        }
    }

    private func showSavedWorkout(_ session: WorkoutSession) {
        olderSessions.removeAll()
        reachedArchiveEnd = false
        selectedDay = nil
        browsedMonth = calendar.isDate(session.date, equalTo: today, toGranularity: .month) ? nil : session.date
        selectedSessionID = session.id
    }

    /// The start flow opens only while the archive is empty, so nothing
    /// is due from history yet.
    private var scheduledTemplate: WorkoutTemplate? {
        let upNext = UpNext.compute(templates: templates, sessions: [], load: appState.analytics.load)
        guard case let .scheduled(template, _, _) = upNext.kind else { return nil }
        return template
    }

    /// Keeps a valid selection, else selects the newest session. A
    /// selection that only left the loaded pages, because a newly archived
    /// workout reset the paging, is still archived and stays selected. A
    /// failed lookup also keeps it: only a confirmed absence is a removal.
    private func reconcileSelection() {
        let loaded = browsedMonth == nil ? sessions : monthSessions
        selectedSessionID = BrowserSelection.retainOrFirst(
            selectedSessionID,
            isValid: { id in loaded.contains { $0.id == id } || mayStillBeArchived(id) },
            first: loaded.first?.id
        )
    }

    private func mayStillBeArchived(_ id: UUID) -> Bool {
        do {
            return try archivedSession(id) != nil
        } catch {
            return true
        }
    }

    private func archivedSession(_ id: UUID) throws -> WorkoutSession? {
        var descriptor = FetchDescriptor<WorkoutSession>(
            predicate: #Predicate { $0.id == id && $0.completedAt != nil }
        )
        descriptor.fetchLimit = 1
        return try modelContext.fetch(descriptor).first
    }

    /// Newest live page plus appended older pages, de-duplicated in one
    /// cumulative pass in case a newly archived workout shifts the live page.
    var sessions: [WorkoutSession] {
        var seen = Set<UUID>()
        var result: [WorkoutSession] = []
        result.reserveCapacity(newestSessions.count + olderSessions.count)
        // A deletion merged from another device can leave a detached model
        // in the appended pages until the import finishes.
        for session in newestSessions + olderSessions
            where session.modelContext != nil && seen.insert(session.id).inserted
        {
            result.append(session)
        }
        return result
    }

    var hasMoreSessions: Bool {
        !reachedArchiveEnd && !newestSessions.isEmpty
    }

    /// Fetch only the page strictly older than the current indexed,
    /// nonoptional start-time cursor. Completion remains the displayed date.
    @MainActor
    func loadMoreSessions() {
        guard hasMoreSessions, !isLoadingPage, let cursor = sessions.last else {
            return
        }
        let startedAt = cursor.startedAt
        isLoadingPage = true
        defer { isLoadingPage = false }

        var page = FetchDescriptor<WorkoutSession>(
            predicate: #Predicate {
                $0.completedAt != nil
                    && $0.startedAt < startedAt
            },
            sortBy: [SortDescriptor(\.startedAt, order: .reverse)]
        )
        page.fetchLimit = HistoryScreen.pageSize

        do {
            let fetched = try modelContext.fetch(page)
            olderSessions.append(contentsOf: fetched)
            reachedArchiveEnd = fetched.count < HistoryScreen.pageSize
        } catch {
            reachedArchiveEnd = true
        }
    }

    // MARK: - Deletion

    /// The pushed detail's slide back to the list. The session must stay
    /// alive until it ends, or the cascade would empty the receipt while
    /// it is still on screen.
    private static let detailPopDuration: Duration = .milliseconds(450)

    func requestDeletion(
        of session: WorkoutSession,
        navigation: BrowserNavigation<UUID>,
        fromDetail: Bool
    ) {
        let date = WorkoutDateLine.day(session.date)
        pendingDeletion = HistoryDeletionRequest(
            id: session.id,
            summary: "\(date) · \(CountLabel.string(session.exercises.count, "exercise"))",
            navigation: navigation,
            leavesPushedDetail: fromDetail && !navigation.showsDetailBeside
        )
    }

    private var deletionAlertBinding: Binding<Bool> {
        Binding(
            get: { pendingDeletion != nil },
            set: {
                if !$0 {
                    pendingDeletion = nil
                }
            }
        )
    }

    private func confirmDeletion(_ request: HistoryDeletionRequest) {
        pendingDeletion = nil
        guard request.leavesPushedDetail else {
            deleteSession(request.id)
            return
        }
        request.navigation.showList()
        Task { @MainActor in
            try? await Task.sleep(for: Self.detailPopDuration)
            deleteSession(request.id)
        }
    }

    /// Moves the selection off the session in the same update as the
    /// delete, so a detail beside the list switches to the neighboring
    /// workout instead of rendering a deleted one.
    private func deleteSession(_ id: UUID) {
        guard let session = sessions.first(where: { $0.id == id }) ?? (try? archivedSession(id)) else {
            return
        }
        let previousSelection = selectedSessionID
        if selectedSessionID == id {
            selectedSessionID = neighbor(of: id)
        }
        do {
            try appState.workout.deleteArchivedSession(session)
        } catch {
            selectedSessionID = previousSelection
            saveError = SaveErrorBox(error, situation: .deletion)
            return
        }
        olderSessions.removeAll { $0.modelContext == nil || $0.id == id }
        reconcileSelection()
        Haptics.soft()
    }

    /// The next older workout, or the newer one when the oldest goes.
    private func neighbor(of id: UUID) -> UUID? {
        let loaded = browsedMonth == nil ? sessions : monthSessions
        guard let index = loaded.firstIndex(where: { $0.id == id }) else { return nil }
        if loaded.indices.contains(index + 1) {
            return loaded[index + 1].id
        }
        return index > 0 ? loaded[index - 1].id : nil
    }

    private func pruneRemovedOlderSessions() {
        guard !olderSessions.isEmpty else { return }
        let ids = olderSessions.compactMap { $0.modelContext == nil ? nil : $0.id }
        let descriptor = FetchDescriptor<WorkoutSession>(
            predicate: #Predicate { ids.contains($0.id) && $0.completedAt != nil }
        )
        guard let surviving = try? modelContext.fetch(descriptor) else { return }
        let survivingIDs = Set(surviving.map(\.id))
        olderSessions.removeAll { $0.modelContext == nil || !survivingIDs.contains($0.id) }
    }
}

/// A delete waiting for the user's confirmation.
struct HistoryDeletionRequest {
    let id: UUID
    let summary: String
    let navigation: BrowserNavigation<UUID>
    /// True when the request came from a receipt pushed over the list,
    /// which has to leave the screen before its session is deleted.
    let leavesPushedDetail: Bool
}

#Preview {
    HistoryScreen(appState: AppState())
        .preferredColorScheme(.dark)
}
