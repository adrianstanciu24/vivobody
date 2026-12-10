//
//  InsightsScreenSupport.swift
//  vivobody
//
//  Shared navigation and empty-state pieces keep the
//  Insights panel and its drill-outs visually consistent without putting
//  analytics decisions in the screen shell.
//

import SwiftUI
import VivoKit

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

struct InsightsEmptyMark: View {
    var isLoading = false

    var body: some View {
        ZStack {
            RadialGradient(
                colors: [Tint.primary.opacity(isLoading ? 0.20 : 0.13), .clear],
                center: .center,
                startRadius: 1,
                endRadius: 90
            )

            ForEach(0 ..< 3, id: \.self) { index in
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .stroke(
                        index == 1
                            ? Tint.primary.opacity(isLoading ? 0.62 : 0.38)
                            : Ink.primary.opacity(0.13),
                        lineWidth: index == 1 ? 1.5 : 1
                    )
                    .frame(
                        width: 54 + CGFloat(index) * 34,
                        height: 112 - CGFloat(index) * 22
                    )
                    .rotationEffect(.degrees(Double(index - 1) * 31))
            }

            Circle()
                .fill(Tint.primary)
                .frame(width: 8, height: 8)
                .shadow(color: Tint.primary.opacity(0.78), radius: 9)
        }
    }
}
