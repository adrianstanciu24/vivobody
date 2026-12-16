//
//  LibraryAnatomy.swift
//  vivobody
//
//  The catalog map shows exercise targets, independent of training history.
//

import SwiftUI
import VivoKit

struct LibraryAnatomy: View {
    let listing: LibraryListing
    @Binding var filter: ExerciseCatalogFilter

    @Environment(\.displayScale) private var displayScale
    @State private var zoom = AnatomyZoom.portrait

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let inset = width * 0.075
            let height = max(1, proxy.size.height - inset)
            ZStack(alignment: .top) {
                masthead(width)
                model(height)
                    .mask {
                        LinearGradient(stops: [
                            .init(color: .clear, location: 0),
                            .init(color: .white, location: min(1, width * 0.12 / height)),
                            .init(color: .white, location: 0.84),
                            .init(color: zoom.enlarged ? .clear : .white, location: 1)
                        ], startPoint: .top, endPoint: .bottom)
                    }
                    .environment(\.colorScheme, .dark)
                    .padding(.top, inset)
            }
            .overlay(alignment: .bottomTrailing) {
                zoomButton
                    .padding(.trailing, Space.gutter)
                    .padding(.bottom, Space.md)
            }
            .background {
                GeometryReader { bounds in
                    Rectangle().fill(.white)
                        .colorEffect(ShaderLibrary.graphite(.float2(bounds.size), .float(displayScale)))
                }
                .padding(.top, -140)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
        }
    }

    private func masthead(_ width: CGFloat) -> some View {
        var title = AttributedString("LIBRARY")
        title[..<title.characters.index(before: title.endIndex)].tracking = -width * 0.013
        return Text(title)
            .font(.system(size: width * 0.255, weight: .semibold, design: .rounded))
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .frame(maxWidth: .infinity)
            .fixedSize(horizontal: false, vertical: true)
            .frame(height: width * 0.20)
            .foregroundStyle(Ink.studio)
            .padding(.horizontal, Space.gutter)
            .accessibilityLabel("Library")
            .accessibilityAddTraits(.isHeader)
    }

    private func model(_ height: CGFloat) -> some View {
        // Highlight via channels rather than an inspection pick so the user
        // can rotate to another muscle without losing the current filter.
        RotatableBodyModel(
            renderHeight: height, channels: listing.channels,
            thermal: ThermalFocus(pose: zoom.pose, exerciseID: nil, history: true, pick: nil, timeline: true),
            onPick: { hit in
                guard let muscle = hit?.muscle else { return }
                Haptics.selection(playsSound: false)
                filter.toggle(.muscle(muscle))
            },
            anatomyZoom: $zoom
        )
        .frame(height: height)
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier("libraryAnatomy")
        .accessibilityLabel("Muscle map")
        .accessibilityValue(filter.muscle?.displayName ?? "No muscle selected")
        .accessibilityHint("Choose a muscle by name in Filters.")
    }

    private var zoomButton: some View {
        Button {
            Haptics.selection(playsSound: false)
            zoom = zoom.enlarged ? AnatomyZoom() : .portrait
        } label: {
            Image(systemName: zoom.enlarged ? "arrow.up.left.and.arrow.down.right" : "viewfinder")
                .font(.body.weight(.medium))
                .foregroundStyle(Ink.studio)
                .frame(width: Space.tapMin, height: Space.tapMin)
                .background(.black.opacity(0.55), in: Circle())
                .overlay(Circle().strokeBorder(Ink.studio.opacity(0.4)))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("libraryZoom")
        .accessibilityLabel(zoom.enlarged ? "Show full body" : "Zoom in")
    }
}
