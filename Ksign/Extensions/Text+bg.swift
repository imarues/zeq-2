//
//  Text+bg.swift
//  Ksign
//
//  Created by Nagata Asami on 14/8/25.
//

import SwiftUI

extension Text {
    func bg() -> some View {
        self
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.white)
            .kiraGlassPill(isSelected: true, horizontalPadding: 12, verticalPadding: 6)
            .frame(minHeight: 29)
    }
}

struct style: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(.ultraThinMaterial)
            .overlay { KiraAnimatedShine(cornerRadius: 999, intensity: 0.4) }
    }
}
