//
//  CountLabel.swift
//  vivobody
//
//  Counted nouns for UI copy, so a count of one never reads "1 sets".
//

import Foundation

enum CountLabel {
    /// "1 set", "3 sets". Pass `plural` for irregular nouns.
    nonisolated static func string(_ count: Int, _ singular: String, plural: String? = nil) -> String {
        "\(count) \(count == 1 ? singular : plural ?? singular + "s")"
    }
}
