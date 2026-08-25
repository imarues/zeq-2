//
//  Image+appIconStyle.swift
//  Feather
//
//  Created by samara on 11.04.2025.
//

import SwiftUI

extension Image {
    /// Applies a certain style to an image
    func appIconStyle(
        size: CGFloat = 56,
        lineWidth: CGFloat = 1,
        isCircle: Bool = false,
        background: Color = .clear
    ) -> some View {
        let radius = isCircle ? (size * 2) : (size * 0.2337)

        return self.resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(background)
                    .overlay {
                        LinearGradient(
                            colors: [Color.white.opacity(0.16), Color.clear, KiraGlassTheme.glow.opacity(0.10)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    }
            )
            .overlay {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [Color.white.opacity(0.50), KiraGlassTheme.glow.opacity(0.32), Color.black.opacity(0.14)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: lineWidth
                    )
            }
            .overlay(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: radius * 0.72, style: .continuous)
                    .fill(Color.white.opacity(0.18))
                    .frame(width: size * 0.48, height: size * 0.18)
                    .rotationEffect(.degrees(-18))
                    .offset(x: size * 0.06, y: size * 0.08)
                    .blur(radius: 1.2)
            }
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .shadow(color: KiraGlassTheme.glow.opacity(0.28), radius: max(6, size * 0.16), x: 0, y: max(3, size * 0.07))
    }
}
