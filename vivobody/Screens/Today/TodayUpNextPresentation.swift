import Foundation
import VivoKit

enum TodayUpNextPresentation {
    static func scheduleText(daysUntil: Int) -> String {
        switch daysUntil {
        case -1: "Repeat option"
        case 0: "Today"
        case 1: "Tomorrow"
        default: "in \(daysUntil) days"
        }
    }

    static func durationEstimate(
        sets: Int,
        defaultRestSeconds: Int
    ) -> String? {
        guard sets > 0 else { return nil }
        let rest = defaultRestSeconds > 0
            ? defaultRestSeconds
            : SettingsDefaults.defaultRestSeconds
        let workSecondsPerSet = 45.0
        let total = Double(sets) * (Double(rest) + workSecondsPerSet)
        let minutes = max(5, Int((total / 60 / 5).rounded()) * 5)
        return "~\(minutes) min"
    }
}
