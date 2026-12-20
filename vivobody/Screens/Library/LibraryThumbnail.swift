//
//  LibraryThumbnail.swift
//  vivobody
//
//  Shows a catalog exercise as a still from its How to perform demonstration,
//  or a movement-pattern symbol for custom exercises.
//

import SwiftUI
import UIKit
import VivoKit

struct LibraryThumbnail: View {
    let item: ExerciseCatalogItem

    var body: some View {
        Group {
            if let still {
                Image(uiImage: still)
                    .resizable()
                    .scaledToFit()
            } else {
                Image(systemName: symbol)
                    .font(.system(size: 30, weight: .light))
                    .foregroundStyle(Ink.secondary)
            }
        }
        .frame(width: 68, height: 68)
        .background {
            RadialGradient(
                colors: [Ink.studio.opacity(0.14), .clear],
                center: .center, startRadius: 4, endRadius: 50
            )
            .mask { CalendarDayStamp(trained: true, isToday: false, ink: .white) }
            .padding(-Space.sm)
            // The demonstration's graphite backdrop, so the dark figure reads on black.
            RadialGradient(
                colors: [Color.white.opacity(0.2), Color.white.opacity(0.06), .clear],
                center: .center, startRadius: 0, endRadius: 36
            )
        }
        .accessibilityHidden(true)
    }

    /// Baked from the exercise's own How to perform demonstration by
    /// `Scripts/install_library_thumbnails.py`. Custom exercises have none.
    private var still: UIImage? {
        item.catalogID.flatMap { UIImage(named: "LibraryThumbnails/\($0)") }
    }

    private var symbol: String {
        switch item.pattern {
        case .core: "figure.core.training"
        case .lunge, .squat: "figure.strengthtraining.functional"
        case .carry: "figure.walk"
        case .push, .pull, .hinge, .hang: "figure.strengthtraining.traditional"
        case nil: "dumbbell"
        }
    }
}
