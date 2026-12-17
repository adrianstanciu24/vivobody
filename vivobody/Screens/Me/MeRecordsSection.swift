import SwiftData
import SwiftUI
import VivoKit

struct MeRecordsSection: View {
    let records: [StandingRecord]
    let unit: WeightUnit
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            NavigationLink {
                PersonalRecordsScreen()
            } label: {
                HStack(alignment: .firstTextBaseline, spacing: Space.sm) {
                    MeHeading(title: "Personal records")
                    Text(records.count.formatted()).font(Typography.headline).foregroundStyle(Tint.primaryText)
                    Spacer(minLength: 0)
                    Image(systemName: "arrow.up.right").foregroundStyle(Tint.primaryText)
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(minHeight: typeSize.isAccessibilitySize ? nil : Space.tapMin)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Personal records, See all")
            .accessibilityValue(records.count.formatted())

            ForEach(records.prefix(3)) { record in
                if record.id != records.first?.id {
                    Divider()
                }
                MeRecordRow(record: record, unit: unit)
            }
        }
    }
}

private struct MeRecordRow: View {
    let record: StandingRecord
    let unit: WeightUnit
    @Query private var matches: [ExerciseCatalogItem]
    @Environment(\.dynamicTypeSize) private var typeSize

    init(record: StandingRecord, unit: WeightUnit) {
        self.record = record
        self.unit = unit
        let catalogID = record.catalogID
        let itemID = record.catalogItemID
        let name = record.name
        let predicate: Predicate<ExerciseCatalogItem>
        if let catalogID {
            predicate = #Predicate { $0.catalogID == catalogID }
        } else if let itemID {
            predicate = #Predicate { $0.id == itemID }
        } else {
            predicate = #Predicate { $0.name == name }
        }
        _matches = Query(filter: predicate)
    }

    var body: some View {
        if let item = matches.first(where: { $0.historyKey == record.id }) {
            NavigationLink {
                ExerciseDetailScreen(item: item, onPickAndDismiss: nil)
            } label: {
                row(item)
            }
            .buttonStyle(.plain)
        } else {
            row(nil)
        }
    }

    @ViewBuilder
    private func row(_ item: ExerciseCatalogItem?) -> some View {
        let identity = VStack(alignment: .leading, spacing: Space.xs) {
            Text(record.name).font(Typography.headline)
            Text("\(record.group.displayName) · \(RelativeDate.short(record.date))")
                .font(Typography.caption)
                .foregroundStyle(Ink.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        let value = Text(PRRow.recordValue(record, unit: unit))
            .font(.system(.headline, design: .rounded)).monospacedDigit()
            .foregroundStyle(isRecent ? Tint.primaryText : Ink.studio)
        Group {
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: Space.sm) {
                    identity
                    value
                }
            } else {
                HStack(spacing: Space.sm) {
                    if let item {
                        LibraryThumbnail(item: item)
                    }
                    identity
                    value.layoutPriority(1)
                }
                .frame(minHeight: 68)
            }
        }
        .lineLimit(nil)
        .fixedSize(horizontal: false, vertical: true)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private var isRecent: Bool {
        record.date >= Calendar.current.date(byAdding: .day, value: -30, to: Date()) ?? Date()
    }
}
