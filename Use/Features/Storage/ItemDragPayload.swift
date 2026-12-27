//
//  ItemDragPayload.swift
//  Use
//
//  Created by Use project contributors on 05/08/2026.
//

import SwiftUI

/// Carries an item identity through SwiftUI drag and drop. Exported as a plain
/// UUID string so no custom UTI registration is required.
struct ItemDragPayload: Transferable, Hashable {
    let itemID: UUID

    static var transferRepresentation: some TransferRepresentation {
        ProxyRepresentation(exporting: \.itemID.uuidString) { text in
            guard let id = UUID(uuidString: text) else {
                throw CocoaError(.fileReadCorruptFile)
            }
            return ItemDragPayload(itemID: id)
        }
    }
}