//  MeScreen.swift
//  Body weight and settings remain available independently of training analytics.

import SwiftData
import SwiftUI
import VivoKit

struct MeScreen: View {
    let appState: AppState
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.catalogReady) private var catalogReady
    @Query private var latestSessions: [WorkoutSession]
    @Query private var bodyWeightEntries: [BodyWeightEntry]
    @AppStorage(SettingsKey.weightUnit) private var weightUnitRaw = SettingsDefaults.weightUnit
    @State private var logTarget: BodyWeightLogTarget?

    init(appState: AppState) {
        self.appState = appState
        var latest = FetchDescriptor<WorkoutSession>(
            predicate: #Predicate { $0.completedAt != nil },
            sortBy: [SortDescriptor(\.completedAt, order: .reverse)]
        )
        latest.fetchLimit = 1
        _latestSessions = Query(latest)
        var weights = FetchDescriptor<BodyWeightEntry>(sortBy: [SortDescriptor(\.date, order: .reverse)])
        weights.fetchLimit = 30
        _bodyWeightEntries = Query(weights)
    }

    var body: some View {
        let analytics = appState.analytics
        let overview = analytics.overview
        let loading = !latestSessions.isEmpty && overview.totalWorkouts == 0
        DashboardLanesReader { lanes in
            ScrollView {
                let hero = MeJourneySection(overview: overview, loading: loading, besideDetail: lanes != nil)
                ZStack(alignment: .topTrailing) {
                    if let lanes {
                        HStack(alignment: .top, spacing: lanes.separation) {
                            hero.frame(width: lanes.width(of: .leading))
                            sections(loading: loading).frame(width: lanes.width(of: .trailing))
                                .padding(.top, Space.tapMin)
                        }
                    } else {
                        VStack(spacing: Space.lg) {
                            hero
                            sections(loading: loading)
                        }
                    }
                    settings
                        .disabled(!catalogReady)
                }
                .id(typeSize)
            }
            .contentMargins(.horizontal, Space.gutter, for: .scrollContent)
            .contentMargins(.bottom, Space.section, for: .scrollContent)
            .scrollBounceBehavior(.basedOnSize)
        }
        .toolbar(.hidden, for: .navigationBar)
        .screenBackground()
        .sheet(item: $logTarget) { BodyWeightLogSheet(target: $0) }
    }

    private var settings: some View {
        NavigationLink {
            SettingsScreen(appState: appState)
        } label: {
            Image(systemName: "gearshape")
                .font(.title2)
                .foregroundStyle(Ink.studio)
                .frame(width: Space.tapMin, height: Space.tapMin)
                .background(.ultraThinMaterial, in: Circle())
        }
        .accessibilityLabel("Settings")
    }

    private func sections(loading: Bool) -> some View {
        let analytics = appState.analytics
        let unit = WeightUnit(rawValue: weightUnitRaw) ?? .lb
        return VStack(alignment: .leading, spacing: Space.lg) {
            if loading {
                pendingSection("Personal records")
                Divider()
            } else if !analytics.standingRecords.isEmpty {
                MeRecordsSection(records: analytics.standingRecords, unit: unit)
                Divider()
            }
            MeBodyWeightSection(entries: bodyWeightEntries, unit: unit) {
                Haptics.soft()
                logTarget = .create
            }
            if loading {
                Divider()
                pendingSection("Milestones")
            } else if !analytics.overview.milestones.isEmpty {
                Divider()
                MeMilestonesSection(events: analytics.overview.milestones)
            }
        }
    }

    private func pendingSection(_ title: String) -> some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            MeHeading(title: title).frame(minHeight: Space.tapMin)
            PendingTrainingRows()
        }
        .accessibilityHidden(true)
    }
}

struct MeHeading: View {
    let title: String

    var body: some View {
        Text(title.uppercased())
            .font(.system(.title, design: .rounded, weight: .bold))
            .tracking(-1)
            .lineLimit(nil)
            .fixedSize(horizontal: false, vertical: true)
            .foregroundStyle(Ink.studio)
            .accessibilityLabel(title)
            .accessibilityAddTraits(.isHeader)
    }
}
