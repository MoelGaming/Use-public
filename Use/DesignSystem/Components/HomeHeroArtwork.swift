//
//  HomeHeroArtwork.swift
//  Use
//
//  Created by Use project contributors on 09/08/2026.
//

import SwiftUI

/// Code-drawn placeholder artwork for the full-bleed hero. There are no
/// bundled photos in the beta; this keeps the hero large, calm, and free of
/// network or media dependencies (asset-budget rule).
struct HomeHeroArtwork: View {
    var body: some View {
        GeometryReader { proxy in
            ZStack {
                LinearGradient(
                    colors: [
                        Color(hex: 0x2E7D32),
                        Color(hex: 0x4CAF50),
                        Color(hex: 0x9CCC65)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )

                Circle()
                    .fill(Color.white.opacity(0.10))
                    .frame(width: proxy.size.width * 0.72)
                    .offset(x: proxy.size.width * 0.42, y: -proxy.size.height * 0.30)

                Circle()
                    .fill(Color.white.opacity(0.08))
                    .frame(width: proxy.size.width * 0.52)
                    .offset(x: -proxy.size.width * 0.34, y: proxy.size.height * 0.42)

                Image(systemName: "leaf.fill")
                    .font(.system(size: proxy.size.width * 0.30, weight: .light))
                    .foregroundStyle(Color.white.opacity(0.18))
                    .offset(x: proxy.size.width * 0.30, y: proxy.size.height * 0.18)
            }
        }
        .accessibilityHidden(true)
    }
}

#Preview {
    HomeHeroArtwork()
        .frame(height: 340)
}