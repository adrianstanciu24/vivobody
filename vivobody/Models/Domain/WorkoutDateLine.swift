//
//  WorkoutDateLine.swift
//  vivobody
//
//  The one date format that identifies a logged workout, shared by the
//  History list, the workout receipt, and the live summary.
//

import Foundation

enum WorkoutDateLine {
    /// "Tue, Nov 17", ordered by the device locale.
    nonisolated static func day(_ date: Date) -> String {
        date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
    }

    nonisolated static func time(_ date: Date) -> String {
        date.formatted(.dateTime.hour().minute())
    }

    /// "Tue, Nov 17  ·  18:45"
    nonisolated static func dayAndTime(_ date: Date) -> String {
        "\(day(date))  ·  \(time(date))"
    }
}
