//
//  RemovalUndoBanner.swift
//  Use
//
//  Created by Use project contributors on 05/08/2026.
//

import SwiftUI

/// Transient banner shown after a removal, offering undo. Non-color, VoiceOver
/// friendly, and meets the 44 pt minimum target. See `docs/DESIGN_SYSTEM.md`.
struct RemovalUndoBanner: View {
    @Environment(RemovalUndoCenter.self) private var undoCenter
    @Environment(\.appEnvironment) private var environment

    @State private var errorMessage: String?

    var body: some View {
        if let entry = undoCenter.entry {
            HStack(spacing: UseSpacing.cardSpacing) {
                Text("Removed \"\(entry.name)\"")
                    .font(UseTypography.body)
                    .foregroundStyle(UseColor.textPrimary)
                    .lineLimit(2)

                Spacer()

                Button {
                    undo(entry)
                } label: {
                    Text("Undo")
                        .font(UseTypography.button)
                        .foregroundStyle(UseColor.ctaBlack)
                        .padding(.horizontal, UseSpacing.gutter)
                        .padding(.vertical, UseSpacing.base)
                        .background(UseColor.surface, in: Capsule())
                        .overlay(Capsule().strokeBorder(UseColor.textSecondary.opacity(0.3)))
                }
                .frame(minHeight: UseMetrics.minimumTarget)
                .accessibilityLabel("Undo removal of \(entry.name)")
            }
            .padding(UseSpacing.gutter)
            .background(
                UseColor.surface,
                in: RoundedRectangle(cornerRadius: UseMetrics.cardRadius, style: .continuous)
            )
            .shadow(color: .black.opacity(0.12), radius: 12, y: 4)
            .padding(.horizontal, UseSpacing.gutter)
            .transition(.move(edge: .bottom).combined(with: .opacity))
            .accessibilityElement(children: .combine)
            .alert("Could not undo", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }

    private func undo(_ entry: RemovalUndoCenter.Entry) {
        do {
            guard let repository = environment?.foodRepository else { return }
            _ = try repository.undoRemoval(undoToken: entry.undoToken)
            undoCenter.clear()
        } catch {
            errorMessage = (error as? UseError)?.errorDescription ?? error.localizedDescription
        }
    }
}

#Preview {
    VStack {
        Spacer()
        RemovalUndoBanner()
            .environment(RemovalUndoCenter())
            .environment(\.appEnvironment, AppEnvironment.preview())
    }
    .background(UseColor.background)
}

extension View {
    func removalUndoBanner() -> some View {
        overlay(alignment: .bottom) {
            RemovalUndoBanner()
        }
    }
}

#Preview("banner with state") {
    let center = RemovalUndoCenter()
    center.record(undoToken: UUID(), name: "Milk")
    return VStack {
        Spacer()
        RemovalUndoBanner()
            .environment(center)
            .environment(\.appEnvironment, AppEnvironment.preview())
    }
    .background(UseColor.background)
}