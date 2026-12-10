//
//  RestExpiryClock.swift
//  vivobody
//
//  Sleeps until the current rest deadline, then asks the controller to end
//  the rest. Mounted zero-size in the shell so expiry fires behind whichever
//  bottom bar the selected tab happens to show. An extended rest changes the
//  deadline, which restarts the task.
//

import SwiftUI

struct RestExpiryClock: View {
    let workout: WorkoutSessionController

    var body: some View {
        let deadline = workout.activeSession?.restDeadline
        Color.clear
            .frame(width: 0, height: 0)
            .task(id: deadline) {
                guard let deadline else { return }
                // Loop because a sleep can return slightly before the
                // deadline, and the task would not run again for this id.
                while !Task.isCancelled {
                    let remaining = deadline.timeIntervalSinceNow
                    if remaining <= 0 {
                        workout.endExpiredRestIfNeeded()
                        return
                    }
                    try? await Task.sleep(for: .seconds(remaining))
                }
            }
            .accessibilityHidden(true)
    }
}
