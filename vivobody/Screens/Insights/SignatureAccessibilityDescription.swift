//
//  SignatureAccessibilityDescription.swift
//  vivobody
//
import VivoKit

enum SignatureAccessibilityDescription {
    static func text(for signature: TrainingSignature, focus: String) -> String {
        let split = signature.petals
            .filter { $0.volumeShare > 0 }
            .map {
                "\($0.group.displayName) \(signatureShareSpokenLabel($0.volumeShare))"
            }
            .joined(separator: ", ")
        return "Training shape. All-time volume split: \(split). \(focus). Dashed markers show an even six-way split."
    }
}
