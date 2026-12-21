//  ReportPrintHeader.swift
//  Report headers pair the time window and summary with a single accessible heading.

import SwiftUI
import VivoKit

struct ReportPrintScroll<Content: View>: View {
    @ViewBuilder let content: (CGFloat) -> Content
    @State private var collapsed = false

    var body: some View {
        GeometryReader { viewport in
            ScrollView {
                content(viewport.safeAreaInsets.top)
            }
            .scrollBounceBehavior(.basedOnSize, axes: .vertical)
            .onScrollGeometryChange(for: Bool.self) { geometry in
                geometry.contentOffset.y + geometry.contentInsets.top > viewport.safeAreaInsets.top
            } action: { _, value in
                collapsed = value
            }
            .scrollEdgeEffectHidden(!collapsed, for: .top)
            .ignoresSafeArea(edges: .top)
        }
        .background(Surface.instrument.ignoresSafeArea())
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(collapsed ? .visible : .hidden, for: .navigationBar)
        .toolbarColorScheme(collapsed ? .dark : .light, for: .navigationBar)
    }
}

struct ReportPrintHeader: View {
    let topInset: CGFloat
    let title: String
    let countLabel: String?
    let headingID: String
    var scope = "All time"
    var wrapsTitle = false

    var body: some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            HStack {
                Text(scope.uppercased())
                Spacer()
                if let countLabel {
                    Text(countLabel.uppercased())
                }
            }
            .font(.caption.monospaced().bold())
            .tracking(1)
            Rectangle().frame(height: 1)
            Text(title.uppercased())
                .font(wrapsTitle ? .largeTitle.bold() : .system(size: 84, weight: .bold))
                .tracking(wrapsTitle ? -1.2 : -2)
                .lineLimit(wrapsTitle ? nil : 1)
                .minimumScaleFactor(wrapsTitle ? 1 : 0.28)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel(title)
                .accessibilityIdentifier(headingID)
                .accessibilityAddTraits(.isHeader)
        }
        .foregroundStyle(.black)
        .padding(.horizontal, Space.gutter)
        .padding(.vertical, Space.lg)
        .padding(.top, topInset)
        .background(HistoryPrintBackground())
    }
}
