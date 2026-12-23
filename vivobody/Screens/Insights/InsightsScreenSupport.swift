//
//  InsightsScreenSupport.swift
//  vivobody
//
//  Shared navigation and report pieces keep the
//  Insights panel and its drill-outs visually consistent without putting
//  analytics decisions in the screen shell.
//

import SwiftUI
import VivoKit

/// A report whose time window and summary sit above its content.
struct InsightsReportScreen<Content: View>: View {
    let title: String
    let scope: String
    let summary: String
    let summaryID: String
    @ViewBuilder let content: () -> Content

    var body: some View {
        InsightsDrilloutScreen(title: title) {
            VStack(alignment: .leading, spacing: Space.xl) {
                ReportSummaryLine(scope: scope, summary: summary)
                    .accessibilityIdentifier(summaryID)
                content()
            }
        }
    }
}

struct ReportSummaryLine: View {
    var scope = "All time"
    let summary: String?

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack {
                Text(scope.uppercased()).fixedSize()
                Spacer(minLength: Space.sm)
                if let summary {
                    Text(summary.uppercased()).fixedSize()
                }
            }
            VStack(alignment: .leading, spacing: Space.xs) {
                Text(scope.uppercased())
                if let summary {
                    Text(summary.uppercased())
                }
            }
        }
        .font(.caption.monospaced())
        .tracking(1)
        .foregroundStyle(Ink.secondary)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([scope, summary].compactMap(\.self).joined(separator: ", "))
    }
}

struct InsightsDrilloutScreen<Content: View>: View {
    let title: String
    private let content: (DashboardLanes?) -> Content
    private let usesLanes: Bool
    @Environment(\.appDisplayLayout) private var displayLayout

    init(title: String, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.content = { _ in content() }
        usesLanes = false
    }

    /// Content that receives the two lanes beside the fold on a window that
    /// splits dashboards, and nil on every other window.
    init(title: String, @ViewBuilder content: @escaping (DashboardLanes?) -> Content) {
        self.title = title
        self.content = content
        usesLanes = true
    }

    var body: some View {
        Group {
            if usesLanes, displayLayout.showsDashboardColumns, #available(iOS 27.1, *) {
                // Read outside the scroll: the fold stays put while the cards move.
                GeometryReader { viewport in
                    scroll(content(DashboardLanes(
                        width: viewport.size.width,
                        divisions: viewport.reservedRegions(kind: .division).map(\.frame)
                    )))
                }
            } else {
                scroll(content(nil))
                    .contentMargins(.horizontal, Space.gutter, for: .scrollContent)
            }
        }
        .screenBackground()
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func scroll(_ content: Content) -> some View {
        ScrollView(.vertical) {
            content
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, Space.sm)
                .padding(.bottom, Space.xxl)
        }
        .scrollBounceBehavior(.basedOnSize, axes: .vertical)
        .scrollEdgeEffectStyle(.soft, for: .bottom)
    }
}
