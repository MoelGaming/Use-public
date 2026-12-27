//
//  ItemDateChoice.swift
//  Use
//
//  Created by Use project contributors on 05/08/2026.
//

import Foundation

/// The bounded milestone-2 date input. The full shelf-life engine allows
/// estimates later; this preserves the manual date / review-later distinction.
/// See `docs/SHELF_LIFE_ENGINE.md` section 2.
enum ItemDateChoice: Equatable {
    /// No confirmed date yet; the item is surfaced as requiring review.
    case reviewLater

    /// A user-selected date with an explicit kind. Use by and best before are
    /// distinct; an unknown printed date still displays but stays reviewable.
    case manual(date: Date, kind: PrintedDateKind)
}