import SwiftUI

extension TodayScreen {
    var sortedTemplates: [WorkoutTemplate] {
        templates.inStartOrder
    }
}
