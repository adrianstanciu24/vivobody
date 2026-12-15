//
//  TodayHeroSizing.swift
//  vivobody
//
//  The height of Today's trained-body figure. It latches the scroll container
//  that holds the figure, so transient layout passes do not re-scale the
//  model, and caps the height so the full body fits a narrow pane. In both
//  layouts the figure takes the height left above the measured bar.
//

import CoreGraphics

struct TodayHeroSizing {
    /// One reading of the scroll container that holds the figure.
    nonisolated struct Container: Equatable {
        var size: CGSize
        /// The container's top safe-area inset. Zero means the reading
        /// ignores the title above the container.
        var topInset: CGFloat = 0
    }

    /// The width the latched height belongs to.
    private(set) var containerWidth: CGFloat = 0
    /// The largest container height plus top inset seen at `containerWidth`.
    private var largestReach: CGFloat = 0
    /// The largest top inset seen at `containerWidth`.
    private var largestTopInset: CGFloat = 0
    /// The last size of the pinned bar inside the container. Both layouts report it.
    private var pinnedBar: CGSize = .zero

    /// The latched container height the figure is sized from.
    var containerHeight: CGFloat {
        largestReach - largestTopInset
    }

    /// Keeps the largest container seen at one width. Native bottom chrome can
    /// report a transient, collapsed height during launch; tracking the
    /// maximum ignores it. A new width is a new container (a rotation, a fold,
    /// or the other Today layout), so its first reading replaces the old one
    /// instead of carrying a taller display's figure into it.
    ///
    /// A collapsing large title moves its height from the top inset into the
    /// container. A reading that includes the inset therefore keeps the figure
    /// at its expanded-title size; one without it lets the figure grow with
    /// the container.
    mutating func accept(_ container: Container) {
        let size = container.size
        let topInset = container.topInset
        guard size.width.isFinite, size.height.isFinite, topInset.isFinite,
              size.width > 0, size.height > 0, topInset >= 0
        else { return }
        let reach = size.height + topInset
        if size.width != containerWidth {
            containerWidth = size.width
            largestReach = reach
            largestTopInset = topInset
        } else {
            largestReach = max(largestReach, reach)
            largestTopInset = max(largestTopInset, topInset)
        }
    }

    /// Keeps the last bar reading, not the largest: the Resume bar's status
    /// line makes it taller than the Start bar, and the figure must clear the
    /// bar on screen. The bar spans its container, so a container of another
    /// width, such as the single column after a fold, ignores the reading.
    mutating func acceptPinnedBar(_ size: CGSize) {
        guard size.width.isFinite, size.height.isFinite,
              size.width > 0, size.height > 0
        else { return }
        pinnedBar = size
    }

    func heroHeight(accessibility: Bool) -> CGFloat {
        guard containerHeight > 0 else { return 0 }
        let bar = pinnedBar.width == containerWidth ? pinnedBar.height : 88
        let available = containerHeight - bar - 12
        let height = accessibility ? min(440, available) : available
        return max(220, min(height, containerWidth * 1.58))
    }
}
