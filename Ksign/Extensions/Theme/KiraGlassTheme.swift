//
//  KiraGlassTheme.swift
//  Ksign
//
//  Visual theme inspired by MultiApp-iKiraPlus: deep purple-black space, periwinkle-blue
//  to lavender gradient, soft liquid-glass cards. No business logic is changed here.
//

import SwiftUI
import UIKit

// MARK: - MultiApp-iKiraPlus inspired liquid-glass visual system

enum KiraGlassTheme {
    static let accent = Color(red: 0.549, green: 0.486, blue: 0.941)   // #8C7CF0 violet
    static let deepBlue = Color(red: 0.09, green: 0.07, blue: 0.16)     // deep indigo
    static let night = Color(red: 0.035, green: 0.03, blue: 0.07)       // near-black purple
    static let cyan = Color(red: 0.431, green: 0.549, blue: 0.980)      // #6E8CFA periwinkle blue
    static let mint = Color(red: 0.706, green: 0.549, blue: 0.961)      // #B48CF5 lavender
    static let glow = Color(red: 0.60, green: 0.63, blue: 0.99)         // soft periwinkle glow
    static let ink = Color(red: 0.03, green: 0.025, blue: 0.06)

    static let uiAccent = UIColor(red: 0.549, green: 0.486, blue: 0.941, alpha: 1.0)
    static let uiAccentSoft = UIColor(red: 0.549, green: 0.486, blue: 0.941, alpha: 0.18)
    static let uiMint = UIColor(red: 0.706, green: 0.549, blue: 0.961, alpha: 1.0)

    static let glassBorder = Color.white.opacity(0.16)
    static let innerHighlight = Color.white.opacity(0.08)
    static let cardTint = Color.white.opacity(0.055)
    static let shadow = Color(red: 0.431, green: 0.549, blue: 0.980).opacity(0.24)
    static let emeraldShadow = Color(red: 0.706, green: 0.549, blue: 0.961).opacity(0.20)

    static var accentGradient: LinearGradient {
        LinearGradient(
            colors: [cyan, accent, mint],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    static var softGradient: LinearGradient {
        LinearGradient(
            colors: [
                Color.white.opacity(0.10),
                cyan.opacity(0.12),
                mint.opacity(0.08)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

struct KiraGlassBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    KiraGlassTheme.night,
                    Color(red: 0.05, green: 0.04, blue: 0.10),
                    KiraGlassTheme.deepBlue,
                    Color.black
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            RadialGradient(
                colors: [KiraGlassTheme.cyan.opacity(0.34), .clear],
                center: .topLeading,
                startRadius: 8,
                endRadius: 460
            )
            .blendMode(.screen)

            RadialGradient(
                colors: [KiraGlassTheme.mint.opacity(0.18), .clear],
                center: .bottomTrailing,
                startRadius: 20,
                endRadius: 420
            )
            .blendMode(.screen)

            Circle()
                .fill(KiraGlassTheme.accent.opacity(0.22))
                .blur(radius: 64)
                .frame(width: 260, height: 260)
                .offset(x: -150, y: -260)

            Circle()
                .fill(KiraGlassTheme.mint.opacity(0.18))
                .blur(radius: 70)
                .frame(width: 280, height: 280)
                .offset(x: 170, y: 300)

            ZStack {
                ForEach(0..<18, id: \.self) { index in
                    Circle()
                        .fill(index.isMultiple(of: 3) ? KiraGlassTheme.mint.opacity(0.55) : Color.white.opacity(0.38))
                        .frame(width: CGFloat((index % 4) + 2), height: CGFloat((index % 4) + 2))
                        .blur(radius: index.isMultiple(of: 5) ? 1.5 : 0.2)
                        .offset(
                            x: CGFloat(((index * 47) % 340) - 170),
                            y: CGFloat(((index * 83) % 760) - 380)
                        )
                }
            }
            .allowsHitTesting(false)
        }
    }
}

struct KiraGlassRoundedBackground: View {
    var cornerRadius: CGFloat = 18
    var isProminent: Bool = false

    var body: some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(.ultraThinMaterial)
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(isProminent ? KiraGlassTheme.accentGradient : KiraGlassTheme.softGradient)
                    .opacity(isProminent ? 0.88 : 0.72)
            }
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.14), Color.white.opacity(0.02), Color.black.opacity(0.08)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .blendMode(.screen)
            }
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [Color.white.opacity(0.25), KiraGlassTheme.cyan.opacity(0.22), Color.white.opacity(0.05)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: isProminent ? 1.2 : 0.8
                    )
            }
    }
}

struct KiraGlassCapsuleBackground: View {
    var isSelected: Bool = false

    var body: some View {
        Capsule(style: .continuous)
            .fill(.ultraThinMaterial)
            .overlay {
                Capsule(style: .continuous)
                    .fill(isSelected ? KiraGlassTheme.accentGradient : KiraGlassTheme.softGradient)
                    .opacity(isSelected ? 0.95 : 0.70)
            }
            .overlay {
                Capsule(style: .continuous)
                    .strokeBorder(isSelected ? Color.white.opacity(0.28) : KiraGlassTheme.glassBorder, lineWidth: 0.9)
            }
    }
}

private struct KiraGlassScreenModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .scrollContentBackground(.hidden)
            .background(KiraGlassBackground().ignoresSafeArea())
            .toolbarBackground(.ultraThinMaterial, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarBackground(.ultraThinMaterial, for: .tabBar)
            .toolbarBackground(.visible, for: .tabBar)
    }
}

private struct KiraGlassListRowModifier: ViewModifier {
    var cornerRadius: CGFloat

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, 10)
            .padding(.vertical, 9)
            .background {
                KiraGlassRoundedBackground(cornerRadius: cornerRadius)
            }
            .shadow(color: KiraGlassTheme.shadow, radius: 12, x: 0, y: 7)
            .shadow(color: KiraGlassTheme.emeraldShadow.opacity(0.45), radius: 9, x: 0, y: 5)
            .listRowInsets(EdgeInsets(top: 5, leading: 12, bottom: 5, trailing: 12))
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
    }
}

private struct KiraGlassPlainRowModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
    }
}



// MARK: - Motion / glow primitives

struct KiraAnimatedShine: View {
    var cornerRadius: CGFloat = 18
    var intensity: Double = 0.55
    @State private var xOffset: CGFloat = -180

    var body: some View {
        GeometryReader { proxy in
            LinearGradient(
                colors: [
                    Color.white.opacity(0.0),
                    Color.white.opacity(0.18 * intensity),
                    Color.white.opacity(0.55 * intensity),
                    Color.white.opacity(0.12 * intensity),
                    Color.white.opacity(0.0)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(width: max(proxy.size.width * 0.42, 42), height: proxy.size.height * 2.4)
            .rotationEffect(.degrees(24))
            .offset(x: xOffset, y: -proxy.size.height * 0.72)
            .blendMode(.screen)
            .onAppear {
                xOffset = -max(proxy.size.width, 160)
                withAnimation(.linear(duration: 2.7).repeatForever(autoreverses: false)) {
                    xOffset = max(proxy.size.width * 1.8, 260)
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .allowsHitTesting(false)
    }
}

struct KiraSparkleField: View {
    var count: Int = 10

    var body: some View {
        ZStack {
            ForEach(0..<count, id: \.self) { index in
                Circle()
                    .fill(index.isMultiple(of: 2) ? KiraGlassTheme.glow.opacity(0.55) : Color.white.opacity(0.45))
                    .frame(width: CGFloat((index % 3) + 2), height: CGFloat((index % 3) + 2))
                    .blur(radius: index.isMultiple(of: 4) ? 1.1 : 0.1)
                    .offset(
                        x: CGFloat(((index * 31) % 118) - 59),
                        y: CGFloat(((index * 47) % 52) - 26)
                    )
            }
        }
        .allowsHitTesting(false)
    }
}

struct KiraGlassPressButtonStyle: ButtonStyle {
    var lift: CGFloat = 1.0

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : lift)
            .brightness(configuration.isPressed ? -0.025 : 0.008)
            .shadow(
                color: KiraGlassTheme.glow.opacity(configuration.isPressed ? 0.08 : 0.20),
                radius: configuration.isPressed ? 3 : 8,
                x: 0,
                y: configuration.isPressed ? 1 : 4
            )
            .animation(.spring(response: 0.18, dampingFraction: 0.76), value: configuration.isPressed)
    }
}

private struct KiraGlassPillModifier: ViewModifier {
    var isSelected: Bool
    var horizontalPadding: CGFloat
    var verticalPadding: CGFloat
    var allowsShine: Bool

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, horizontalPadding)
            .padding(.vertical, verticalPadding)
            .background {
                KiraGlassCapsuleBackground(isSelected: isSelected)
                    .shadow(color: KiraGlassTheme.glow.opacity(isSelected ? 0.26 : 0.08), radius: isSelected ? 10 : 5, x: 0, y: 4)
                    .overlay {
                        if allowsShine {
                            KiraAnimatedShine(cornerRadius: 999, intensity: isSelected ? 0.32 : 0.14)
                        }
                    }
            }
    }
}

private struct KiraGlassGlowCardModifier: ViewModifier {
    var cornerRadius: CGFloat
    var isProminent: Bool
    var allowsShine: Bool

    func body(content: Content) -> some View {
        content
            .background {
                KiraGlassRoundedBackground(cornerRadius: cornerRadius, isProminent: isProminent)
                    .shadow(color: KiraGlassTheme.shadow.opacity(isProminent ? 0.58 : 0.28), radius: isProminent ? 14 : 8, x: 0, y: isProminent ? 7 : 4)
                    .shadow(color: KiraGlassTheme.emeraldShadow.opacity(isProminent ? 0.42 : 0.18), radius: isProminent ? 10 : 5, x: 0, y: 3)
                    .overlay {
                        if allowsShine {
                            KiraAnimatedShine(cornerRadius: cornerRadius, intensity: isProminent ? 0.26 : 0.12)
                        }
                    }
            }
    }
}

extension View {
    func kiraGlassScreen() -> some View {
        modifier(KiraGlassScreenModifier())
    }

    func kiraGlassListRow(cornerRadius: CGFloat = 18) -> some View {
        modifier(KiraGlassListRowModifier(cornerRadius: cornerRadius))
    }

    func kiraGlassPlainRow() -> some View {
        modifier(KiraGlassPlainRowModifier())
    }

    func kiraGlassCard(cornerRadius: CGFloat = 22, isProminent: Bool = false) -> some View {
        padding(16)
            .background {
                KiraGlassRoundedBackground(cornerRadius: cornerRadius, isProminent: isProminent)
            }
            .shadow(color: KiraGlassTheme.shadow, radius: 18, x: 0, y: 10)
    }


    func kiraGlassPill(isSelected: Bool = false, horizontalPadding: CGFloat = 14, verticalPadding: CGFloat = 8, allowsShine: Bool = true) -> some View {
        modifier(KiraGlassPillModifier(isSelected: isSelected, horizontalPadding: horizontalPadding, verticalPadding: verticalPadding, allowsShine: allowsShine))
    }

    func kiraGlowCard(cornerRadius: CGFloat = 18, isProminent: Bool = false, allowsShine: Bool = true) -> some View {
        modifier(KiraGlassGlowCardModifier(cornerRadius: cornerRadius, isProminent: isProminent, allowsShine: allowsShine))
    }

    func kiraPressEffect(lift: CGFloat = 1.0) -> some View {
        buttonStyle(KiraGlassPressButtonStyle(lift: lift))
    }

    func kiraIconGlow(radius: CGFloat = 12, showSparkles: Bool = true) -> some View {
        shadow(color: KiraGlassTheme.glow.opacity(0.22), radius: radius, x: 0, y: 3)
            .overlay {
                if showSparkles {
                    KiraSparkleField(count: 4).opacity(0.18)
                }
            }
    }
}

// MARK: - UIKit appearance bridge

enum KiraGlassUIKitStyle {
    static func apply() {
        UITableView.appearance().backgroundColor = .clear
        UITableView.appearance().separatorColor = UIColor.white.withAlphaComponent(0.08)
        UITableViewCell.appearance().backgroundColor = .clear
        UICollectionView.appearance().backgroundColor = .clear

        let navAppearance = UINavigationBarAppearance()
        navAppearance.configureWithTransparentBackground()
        navAppearance.backgroundEffect = UIBlurEffect(style: .systemUltraThinMaterialDark)
        navAppearance.backgroundColor = UIColor(red: 0.06, green: 0.05, blue: 0.11, alpha: 0.62)
        navAppearance.shadowColor = UIColor.white.withAlphaComponent(0.06)
        UINavigationBar.appearance().standardAppearance = navAppearance
        UINavigationBar.appearance().scrollEdgeAppearance = navAppearance
        UINavigationBar.appearance().compactAppearance = navAppearance
        UINavigationBar.appearance().tintColor = KiraGlassTheme.uiAccent
        UINavigationBar.appearance().largeTitleTextAttributes = [.foregroundColor: UIColor.white]
        UINavigationBar.appearance().titleTextAttributes = [.foregroundColor: UIColor.white]

        let tabAppearance = UITabBarAppearance()
        tabAppearance.configureWithTransparentBackground()
        tabAppearance.backgroundEffect = UIBlurEffect(style: .systemUltraThinMaterialDark)
        tabAppearance.backgroundColor = UIColor(red: 0.06, green: 0.05, blue: 0.11, alpha: 0.66)
        tabAppearance.shadowColor = UIColor.white.withAlphaComponent(0.08)
        UITabBar.appearance().standardAppearance = tabAppearance
        UITabBar.appearance().scrollEdgeAppearance = tabAppearance
        UITabBar.appearance().tintColor = KiraGlassTheme.uiAccent
        UITabBar.appearance().unselectedItemTintColor = UIColor.white.withAlphaComponent(0.52)

        UISegmentedControl.appearance().selectedSegmentTintColor = KiraGlassTheme.uiAccent.withAlphaComponent(0.86)
        UISegmentedControl.appearance().backgroundColor = UIColor.white.withAlphaComponent(0.08)
    }
}
