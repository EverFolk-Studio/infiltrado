import SwiftUI

// MARK: - Palette

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}

/// "Mesa de Juego Táctil": warm cream paper, charcoal ink, wax-seal crimson and forest green.
/// Brand values stay exact in light mode; dark mode lifts text tones slightly for contrast.
enum TabletopTheme {
    // Paper & ink
    static let paper = adaptive(light: 0xF7F3EB, dark: 0x14120F)
    static let paperDeep = adaptive(light: 0xEFE7DA, dark: 0x0D0C0A)
    static let card = adaptive(light: 0xFFFCF7, dark: 0x211E19)
    static let cardRaised = adaptive(light: 0xFFFFFF, dark: 0x2A2620)
    static let ink = adaptive(light: 0x16161A, dark: 0xF5EFE4)
    static let inkSoft = adaptive(light: 0x5F594F, dark: 0xB9B1A3)
    static let inkFaint = adaptive(light: 0x8B8376, dark: 0x8E8678)
    static let shadow = adaptive(light: 0x3A2A18, dark: 0x000000)

    // Brand accents (exact in light mode)
    static let crimson = Color(hex: 0xD63826)
    static let crimsonText = adaptive(light: 0xC4301F, dark: 0xFF7A67)
    static let crimsonSoft = adaptive(light: 0xFAE8E3, dark: 0x3B201B)
    static let forest = Color(hex: 0x1E6B4B)
    static let forestText = adaptive(light: 0x1E6B4B, dark: 0x6DC49C)
    static let forestSoft = adaptive(light: 0xE6F0EA, dark: 0x183327)
    static let gold = Color(hex: 0xC3963A)
    static let goldText = adaptive(light: 0x8A6418, dark: 0xE8C16B)
    static let goldSoft = adaptive(light: 0xF4EAD2, dark: 0x352B19)
    static let parchmentOnSeal = Color(hex: 0xF7F3EB)

    static let border = ink.opacity(0.16)
    static let hairline = ink.opacity(0.10)

    private static func adaptive(light: UInt32, dark: UInt32) -> Color {
        Color(uiColor: UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(
                red: CGFloat((hex >> 16) & 0xFF) / 255,
                green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255,
                alpha: 1
            )
        })
    }
}

// MARK: - Typography (SF Pro + editorial serif display)

extension Font {
    static func tabletopDisplay(_ size: CGFloat, weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight, design: .serif)
    }

    static func tabletopBody(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .default)
    }

    static func tabletopLabel(_ size: CGFloat = 12, weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight, design: .default)
    }
}

// MARK: - Paper backdrop

struct TabletopBackdrop: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            TabletopTheme.paper.ignoresSafeArea()

            RadialGradient(
                colors: [
                    Color.white.opacity(colorScheme == .dark ? 0.045 : 0.65),
                    Color.clear
                ],
                center: .topLeading,
                startRadius: 10,
                endRadius: 560
            )
            .ignoresSafeArea()

            RadialGradient(
                colors: [
                    TabletopTheme.crimson.opacity(colorScheme == .dark ? 0.08 : 0.055),
                    Color.clear
                ],
                center: .bottomTrailing,
                startRadius: 20,
                endRadius: 430
            )
            .ignoresSafeArea()

            paperDots
                .ignoresSafeArea()
                .allowsHitTesting(false)
        }
    }

    private var paperDots: some View {
        let dotColor = TabletopTheme.ink.opacity(colorScheme == .dark ? 0.075 : 0.05)
        return Canvas { context, size in
            let spacing: CGFloat = 26
            let radius: CGFloat = 0.75
            var y: CGFloat = 13
            while y < size.height {
                var x: CGFloat = 13
                while x < size.width {
                    let rect = CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)
                    context.fill(Path(ellipseIn: rect), with: .color(dotColor))
                    x += spacing
                }
                y += spacing
            }
        }
    }
}

// MARK: - Tactile card surface

struct TactileCardModifier: ViewModifier {
    var padding: CGFloat = 20
    var cornerRadius: CGFloat = 20
    var fill: Color = TabletopTheme.card
    var borderColor: Color?
    var elevation: Double = 1

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .padding(padding)
            .background {
                shape
                    .fill(fill)
                    .shadow(
                        color: TabletopTheme.shadow.opacity(0.16 * elevation),
                        radius: 16 * elevation,
                        x: 0,
                        y: 9 * elevation
                    )
                    .shadow(
                        color: TabletopTheme.shadow.opacity(0.10 * elevation),
                        radius: 2,
                        x: 0,
                        y: 1
                    )
            }
            .overlay {
                shape.strokeBorder(borderColor ?? TabletopTheme.border, lineWidth: 1.5)
            }
    }
}

extension View {
    func tactileCard(
        padding: CGFloat = 20,
        cornerRadius: CGFloat = 20,
        fill: Color = TabletopTheme.card,
        borderColor: Color? = nil,
        elevation: Double = 1
    ) -> some View {
        modifier(
            TactileCardModifier(
                padding: padding,
                cornerRadius: cornerRadius,
                fill: fill,
                borderColor: borderColor,
                elevation: elevation
            )
        )
    }
}

// MARK: - Buttons (44pt+ targets, thumb-zone CTAs)

struct TabletopPrimaryButtonStyle: ButtonStyle {
    var tint: Color = TabletopTheme.crimson

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.tabletopBody(17, weight: .bold))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 56)
            .padding(.horizontal, 20)
            .background {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(tint)
                    .shadow(color: tint.opacity(0.30), radius: configuration.isPressed ? 3 : 10, x: 0, y: configuration.isPressed ? 2 : 6)
            }
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.18), lineWidth: 1)
            }
            .scaleEffect(configuration.isPressed ? 0.975 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.72), value: configuration.isPressed)
    }
}

struct TabletopSecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.tabletopBody(16, weight: .semibold))
            .foregroundStyle(TabletopTheme.ink)
            .frame(maxWidth: .infinity, minHeight: 52)
            .padding(.horizontal, 18)
            .background {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(TabletopTheme.card.opacity(configuration.isPressed ? 0.6 : 1))
            }
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(TabletopTheme.ink.opacity(0.24), lineWidth: 1.5)
            }
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.72), value: configuration.isPressed)
    }
}

struct TabletopPrimaryButton: View {
    let title: String
    var systemImage: String?
    var iconLeading = false
    var tint: Color = TabletopTheme.crimson
    var isEnabled = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                if let systemImage, iconLeading {
                    Image(systemName: systemImage)
                        .font(.tabletopBody(16, weight: .bold))
                }
                Text(title)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                if let systemImage, !iconLeading {
                    Image(systemName: systemImage)
                        .font(.tabletopBody(16, weight: .bold))
                }
            }
        }
        .buttonStyle(TabletopPrimaryButtonStyle(tint: tint))
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.42)
        .accessibilityIdentifier("cta.\(title)")
    }
}

struct TabletopSecondaryButton: View {
    let title: String
    var systemImage: String?
    var isEnabled = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.tabletopBody(15, weight: .semibold))
                }
                Text(title)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
        .buttonStyle(TabletopSecondaryButtonStyle())
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.42)
    }
}

struct TabletopCompactFilledButton: View {
    let title: String
    var systemImage: String?
    var tint: Color = TabletopTheme.crimson
    var isEnabled = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.tabletopBody(13, weight: .bold))
                }
                Text(title)
                    .font(.tabletopBody(14, weight: .bold))
                    .lineLimit(1)
            }
            .foregroundStyle(.white)
            .frame(minHeight: 44)
            .padding(.horizontal, 16)
            .background(Capsule(style: .continuous).fill(tint))
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.45)
    }
}

struct TabletopCompactOutlinedButton: View {
    let title: String
    var systemImage: String?
    var isEnabled = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.tabletopBody(13, weight: .bold))
                }
                Text(title)
                    .font(.tabletopBody(14, weight: .bold))
                    .lineLimit(1)
            }
            .foregroundStyle(TabletopTheme.ink)
            .frame(minHeight: 44)
            .padding(.horizontal, 16)
            .background(Capsule(style: .continuous).fill(TabletopTheme.card.opacity(0.7)))
            .overlay(Capsule(style: .continuous).strokeBorder(TabletopTheme.ink.opacity(0.22), lineWidth: 1.5))
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.45)
    }
}

// MARK: - Editorial atoms

struct EyebrowLabel: View {
    let text: String
    var color: Color = TabletopTheme.inkSoft
    var alignment: TextAlignment = .leading

    var body: some View {
        Text(text.uppercased())
            .font(.tabletopLabel(11, weight: .bold))
            .tracking(1.6)
            .foregroundStyle(color)
            .multilineTextAlignment(alignment)
    }
}

struct WaxSealMark: View {
    var size: CGFloat = 54

    var body: some View {
        ZStack {
            Circle()
                .fill(TabletopTheme.crimson)
                .shadow(color: TabletopTheme.crimson.opacity(0.32), radius: size * 0.12, x: 0, y: size * 0.08)
            Circle()
                .strokeBorder(TabletopTheme.parchmentOnSeal.opacity(0.88), lineWidth: max(1.5, size * 0.03))
                .padding(size * 0.09)
            Circle()
                .strokeBorder(TabletopTheme.parchmentOnSeal.opacity(0.35), lineWidth: 1)
                .padding(size * 0.16)
            Text("I")
                .font(.tabletopDisplay(size * 0.46, weight: .black))
                .foregroundStyle(TabletopTheme.parchmentOnSeal)
                .offset(y: size * 0.01)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

struct EditorialRule: View {
    var body: some View {
        HStack(spacing: 8) {
            Rectangle()
                .fill(TabletopTheme.hairline)
                .frame(height: 1.5)
            Circle()
                .fill(TabletopTheme.crimson)
                .frame(width: 6, height: 6)
            Rectangle()
                .fill(TabletopTheme.hairline)
                .frame(height: 1.5)
        }
        .accessibilityHidden(true)
    }
}

struct PaperTag: View {
    let text: String
    var color: Color = TabletopTheme.inkSoft
    var background: Color = TabletopTheme.paperDeep
    var icon: String?

    var body: some View {
        HStack(spacing: 5) {
            if let icon {
                Image(systemName: icon)
                    .font(.tabletopLabel(10, weight: .bold))
            }
            Text(text)
                .font(.tabletopLabel(11, weight: .bold))
                .tracking(0.4)
                .lineLimit(1)
        }
        .foregroundStyle(color)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Capsule(style: .continuous).fill(background))
    }
}

struct StatusBadge: View {
    let text: String
    let systemImage: String
    var color: Color = TabletopTheme.inkSoft
    var background: Color = TabletopTheme.paperDeep

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: systemImage)
                .font(.tabletopLabel(11, weight: .bold))
            Text(text)
                .font(.tabletopLabel(12, weight: .semibold))
                .lineLimit(1)
        }
        .foregroundStyle(color)
        .padding(.horizontal, 11)
        .padding(.vertical, 7)
        .background(Capsule(style: .continuous).fill(background))
    }
}

struct TopBarButton: View {
    let title: String
    var systemImage: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.tabletopLabel(12, weight: .bold))
                }
                Text(title)
                    .font(.tabletopLabel(13, weight: .semibold))
            }
            .foregroundStyle(TabletopTheme.inkSoft)
            .frame(minHeight: 44)
            .padding(.horizontal, 12)
            .background(Capsule(style: .continuous).fill(TabletopTheme.card.opacity(0.75)))
            .overlay(Capsule(style: .continuous).strokeBorder(TabletopTheme.hairline, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}
