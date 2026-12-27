//
//  ScannedDateConfirmation.swift
//  Use
//
//  Created by Use project contributors on 06/08/2026.
//

import Foundation

/// A printed date the user explicitly confirmed or corrected. The kind stays
/// distinct from inferred year handling so the UI can always show why the date
/// was accepted. See `docs/PRD_V1.md` PRD-DAT-002..005.
struct ScannedDateConfirmation: Equatable, Sendable {
    let date: Date
    let kind: PrintedDateKind
    let yearWasInferred: Bool
    let sourceText: String?
}