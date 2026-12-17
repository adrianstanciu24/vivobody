//
//  TimelineTouch.swift
//  vivobody
//

import SwiftUI
import VivoKit

/// Reject vertical pans before recognition so the report scroll can start
/// anywhere on the rail.
struct TimelineTouch: UIViewRepresentable {
    let move: (CGPoint) -> Void

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.addGestureRecognizer(HorizontalPanGesture(target: context.coordinator, action: #selector(Coordinator.track)))
        view.addGestureRecognizer(UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.track)))
        return view
    }

    func updateUIView(_: UIView, context: Context) {
        context.coordinator.move = move
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(move: move)
    }

    @MainActor
    final class Coordinator: NSObject {
        var move: (CGPoint) -> Void

        init(move: @escaping (CGPoint) -> Void) {
            self.move = move
        }

        @objc func track(_ gesture: UIGestureRecognizer) {
            guard gesture.state != .cancelled, gesture.state != .failed else { return }
            move(gesture.location(in: gesture.view))
        }
    }
}
