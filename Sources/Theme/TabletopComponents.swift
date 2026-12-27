import SwiftUI

// MARK: - Avatars

struct AvatarTone {
    let background: Color
    let foreground: Color

    static func forName(_ name: String) -> AvatarTone {
        let sum = name.unicodeScalars.reduce(0) { $0 + Int($1.value) }
        switch sum % 4 {
        case 0:
            return AvatarTone(background: TabletopTheme.crimsonSoft, foreground: TabletopTheme.crimsonText)
        case 1:
            return AvatarTone(background: TabletopTheme.forestSoft, foreground: TabletopTheme.forestText)
        case 2:
            return AvatarTone(background: TabletopTheme.goldSoft, foreground: TabletopTheme.goldText)
        default:
            return AvatarTone(background: TabletopTheme.paperDeep, foreground: TabletopTheme.ink)
        }
    }
}

struct AvatarView: View {
    let name: String
    var size: CGFloat = 42
    var isActive = false
    var isDimmed = false

    private var initials: String {
        let parts = name.split(separator: " ").prefix(2)
        let letters = parts.compactMap(\.first).map(String.init).joined()
        return letters.isEmpty ? "?" : letters.uppercased()
    }

    var body: some View {
        let tone = AvatarTone.forName(name)
        ZStack {
            Circle().fill(tone.background)
            Text(initials)
                .font(.tabletopDisplay(size * 0.36, weight: .bold))
                .foregroundStyle(tone.foreground)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
        }
        .frame(width: size, height: size)
        .overlay {
            Circle()
                .strokeBorder(
                    isActive ? TabletopTheme.crimson : TabletopTheme.ink.opacity(0.14),
                    lineWidth: isActive ? 2.5 : 1.5
                )
        }
        .opacity(isDimmed ? 0.45 : 1)
        .accessibilityHidden(true)
    }
}

// MARK: - Turn order strip

struct TurnOrderStrip: View {
    let players: [Player]
    let activeIndex: Int
    var activeColor: Color = TabletopTheme.crimson

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 10) {
                    ForEach(Array(players.enumerated()), id: \.element.id) { index, player in
                        let isActive = index == activeIndex
                        VStack(spacing: 7) {
                            ZStack {
                                if isActive {
                                    Circle()
                                        .stroke(activeColor.opacity(0.22), lineWidth: 4)
                                        .frame(width: 56, height: 56)
                                }
                                AvatarView(
                                    name: player.name,
                                    size: 44,
                                    isActive: isActive,
                                    isDimmed: !isActive && index < activeIndex
                                )
                            }
                            .frame(width: 58, height: 58)
                            .scaleEffect(isActive ? 1.04 : 1)

                            Text(player.name)
                                .font(.tabletopLabel(11, weight: isActive ? .bold : .medium))
                                .foregroundStyle(isActive ? TabletopTheme.ink : TabletopTheme.inkFaint)
                                .lineLimit(1)
                                .frame(maxWidth: 64)
                        }
                        .frame(width: 66)
                        .id(player.id)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("Turno \(index + 1), \(player.name)\(isActive ? ", turno actual" : "")")
                    }
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 4)
                .animation(.snappy(duration: 0.3), value: activeIndex)
            }
            .onChange(of: activeIndex) { _, newValue in
                guard players.indices.contains(newValue) else { return }
                withAnimation(.snappy(duration: 0.35)) {
                    proxy.scrollTo(players[newValue].id, anchor: .center)
                }
            }
        }
    }
}

// MARK: - Couple pills

struct CouplePillsRow: View {
    let couples: [CouplePair]
    let highlightedCoupleId: UUID?

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(couples) { couple in
                    let isHighlighted = couple.id == highlightedCoupleId
                    HStack(spacing: 6) {
                        Image(systemName: "heart.fill")
                            .font(.tabletopLabel(10, weight: .bold))
                        Text(couple.name)
                            .font(.tabletopLabel(12, weight: .semibold))
                            .lineLimit(1)
                    }
                    .foregroundStyle(isHighlighted ? Color.white : TabletopTheme.forestText)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 36)
                    .background {
                        Capsule(style: .continuous)
                            .fill(isHighlighted ? TabletopTheme.forest : TabletopTheme.forestSoft)
                    }
                    .overlay {
                        Capsule(style: .continuous)
                            .strokeBorder(TabletopTheme.forest.opacity(isHighlighted ? 0 : 0.25), lineWidth: 1.5)
                    }
                    .accessibilityLabel("Pareja \(couple.name)\(isHighlighted ? ", pareja de este turno" : "")")
                }
            }
            .padding(.horizontal, 2)
            .padding(.vertical, 2)
        }
    }
}

// MARK: - Round top bar

struct RoundTopBar: View {
    let eyebrow: String
    let title: String
    let onExit: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                EyebrowLabel(text: eyebrow, color: TabletopTheme.crimsonText)
                Text(title)
                    .font(.tabletopDisplay(24, weight: .bold))
                    .foregroundStyle(TabletopTheme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            Spacer(minLength: 8)
            TopBarButton(title: "Salir", systemImage: "xmark", action: onExit)
        }
    }
}

// MARK: - Segmented pill

struct TabletopSegmentedControl<Option: Hashable>: View {
    let options: [Option]
    @Binding var selection: Option
    let title: (Option) -> String
    let icon: (Option) -> String
    @Namespace private var namespace

    var body: some View {
        HStack(spacing: 4) {
            ForEach(options, id: \.self) { option in
                let isSelected = option == selection
                Button {
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.8)) {
                        selection = option
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: icon(option))
                            .font(.tabletopLabel(11, weight: .bold))
                        Text(title(option))
                            .font(.tabletopLabel(13, weight: isSelected ? .bold : .medium))
                            .lineLimit(1)
                            .minimumScaleFactor(0.72)
                    }
                    .foregroundStyle(isSelected ? TabletopTheme.ink : TabletopTheme.inkSoft)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .padding(.horizontal, 8)
                    .background {
                        if isSelected {
                            Capsule(style: .continuous)
                                .fill(TabletopTheme.card)
                                .shadow(color: TabletopTheme.shadow.opacity(0.14), radius: 6, x: 0, y: 3)
                                .matchedGeometryEffect(id: "segment", in: namespace)
                        }
                    }
                    .contentShape(Capsule(style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(4)
        .background {
            Capsule(style: .continuous)
                .fill(TabletopTheme.paperDeep)
        }
        .overlay {
            Capsule(style: .continuous)
                .strokeBorder(TabletopTheme.border, lineWidth: 1.5)
        }
    }
}

// MARK: - Section header

struct SectionHeader: View {
    let eyebrow: String
    let title: String
    var trailing: String?

    var body: some View {
        HStack(alignment: .lastTextBaseline, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                EyebrowLabel(text: eyebrow)
                Text(title)
                    .font(.tabletopDisplay(22, weight: .bold))
                    .foregroundStyle(TabletopTheme.ink)
            }
            Spacer(minLength: 8)
            if let trailing {
                Text(trailing)
                    .font(.tabletopLabel(12, weight: .semibold))
                    .foregroundStyle(TabletopTheme.inkFaint)
            }
        }
    }
}
