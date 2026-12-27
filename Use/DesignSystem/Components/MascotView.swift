//
//  MascotView.swift
//  Use
//
//  Created by Use project contributors on 09/08/2026.
//

import SwiftUI

/// The Use mascot: a rounded green body, large white eyes, and one orange
/// accessory. Design system section 9 restricts it to onboarding, empty
/// states, and occasional tips — never safety warnings or dense data UI.
struct MascotView: View {
    var body: some View {
        ZStack {
            bodyShape
            eyes
            leaf
        }
        .frame(width: 120, height: 120)
        .accessibilityHidden(true)
    }

    private var bodyShape: some View {
        Ellipse()
            .fill(
                LinearGradient(
                    colors: [Color(hex: 0x66BB6A), Color(hex: 0x2E7D32)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .frame(width: 92, height: 84)
            .overlay {
                Ellipse()
                    .stroke(Color.white.opacity(0.35), lineWidth: 2)
            }
            .offset(y: 6)
    }

    private var eyes: some View {
        HStack(spacing: 18) {
            ForEach(0..<2, id: \.self) { _ in
                ZStack {
                    Circle()
                        .fill(Color.white)
                    Circle()
                        .fill(Color(hex: 0x212121))
                        .frame(width: 10, height: 10)
                        .offset(x: 3, y: 4)
                }
                .frame(width: 22, height: 24)
            }
        }
        .offset(y: -8)
    }

    private var leaf: some View {
        Capsule()
            .fill(Color(hex: 0xFFB020))
            .frame(width: 26, height: 10)
            .rotationEffect(.degrees(-28))
            .offset(x: 34, y: -38)
    }
}

#Preview {
    VStack(spacing: UseSpacing.majorSection) {
        MascotView()
        Text("Keep an eye on your fridge")
            .font(UseTypography.body)
            .foregroundStyle(UseColor.textSecondary)
    }
    .padding()
    .background(UseColor.background)
}