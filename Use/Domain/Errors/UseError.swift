//
//  UseError.swift
//  Use
//
//  Created by Use project contributors on 05/08/2026.
//

import Foundation

/// Typed domain errors mapped to user-facing messages.
/// See `docs/ARCHITECTURE.md` section 15.
enum UseError: LocalizedError, Equatable {
    case emptyName
    case invalidQuantity
    case invalidRemainingFraction
    case invalidSelection
    case storageNotEmpty(name: String)
    case compartmentNotEmpty(name: String)
    case invalidMove(String)
    case notFound
    case undoUnavailable
    case persistence(String)
    case rulesetUnavailable(String)
    case recipeUnavailable(String)

    var errorDescription: String? {
        switch self {
        case .emptyName:
            "A name is required."
        case .invalidQuantity:
            "Quantity must be a number greater than zero, or leave it blank."
        case .invalidRemainingFraction:
            "Remaining quantity must be between zero and one hundred percent, or unknown."
        case .invalidSelection:
            "Please complete the required fields."
        case .storageNotEmpty(let name):
            "\"\(name)\" still contains food. Move or remove those items first."
        case .compartmentNotEmpty(let name):
            "\"\(name)\" still contains items. Move or remove them first."
        case .invalidMove(let message):
            message
        case .notFound:
            "That item could not be found."
        case .undoUnavailable:
            "That removal can no longer be undone."
        case .persistence(let message):
            "Could not save your changes. \(message)"
        case .rulesetUnavailable(let message):
            "Shelf-life guidance is unavailable. \(message)"
        case .recipeUnavailable(let message):
            "Recipe ideas are unavailable right now. \(message)"
        }
    }
}