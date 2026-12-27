//
//  ScanFlowRootView.swift
//  Use
//
//  Created by Use project contributors on 06/08/2026.
//

import SwiftData
import SwiftUI

/// Sheet destination for the `scanBarcode` route (Home entry point). After a
/// scan completes, or when the user chooses manual entry from a fallback, the
/// Add Item form appears with the scanned outcome prefilled.
struct ScanFlowRootView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var outcome: ScanOutcome?
    @State private var showManualEntry = false

    var initialDestination: GroceryDestination? = nil
    var requireExplicitDestination = false

    var body: some View {
        Group {
            if let outcome {
                AddItemView(initialOutcome: outcome, initialDestination: initialDestination,
                            requireExplicitDestination: requireExplicitDestination)
            } else if showManualEntry {
                AddItemView(initialOutcome: nil, initialDestination: initialDestination,
                            requireExplicitDestination: requireExplicitDestination)
            } else {
                ScanFlowView(
                    onComplete: { outcome = $0 },
                    onManualEntry: { showManualEntry = true },
                    onCancel: { dismiss() }
                )
            }
        }
    }
}

#Preview {
    ScanFlowRootView()
        .environment(\.appEnvironment, AppEnvironment.preview())
        .modelContainer(PreviewStore.previewContainer)
}