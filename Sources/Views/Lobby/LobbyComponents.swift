import SwiftUI


struct ModeCard: View {
    let mode: GameMode
    let isSelected: Bool

    private var accentFill: Color {
        switch mode.accent {
        case .crimson: TabletopTheme.crimson
        case .forest: TabletopTheme.forest
        }
    }

    private var accentText: Color {
        switch mode.accent {
        case .crimson: TabletopTheme.crimsonText
        case .forest: TabletopTheme.forestText
        }
    }

    private var accentSoft: Color {
        switch mode.accent {
        case .crimson: TabletopTheme.crimsonSoft
        case .forest: TabletopTheme.forestSoft
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center) {
                EyebrowLabel(text: mode.eyebrow, color: accentText)
                Spacer()
                ZStack {
                    Circle().fill(accentSoft)
                    Image(systemName: mode.iconName)
                        .font(.tabletopBody(20, weight: .semibold))
                        .foregroundStyle(accentText)
                }
                .frame(width: 46, height: 46)
            }

            Text(mode.title)
                .font(.tabletopDisplay(27, weight: .bold))
                .foregroundStyle(TabletopTheme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.8)

            Text(mode.tagline)
                .font(.tabletopBody(14))
                .foregroundStyle(TabletopTheme.inkSoft)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 2)

            HStack(spacing: 7) {
                PaperTag(text: mode.playerRangeText, color: accentText, background: accentSoft, icon: "person.2.fill")
                PaperTag(text: mode.ruleText, color: accentText, background: accentSoft, icon: "eye.slash.fill")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .tactileCard(
            padding: 18,
            cornerRadius: 20,
            fill: isSelected ? TabletopTheme.cardRaised : TabletopTheme.card,
            borderColor: isSelected ? accentFill : TabletopTheme.border,
            elevation: isSelected ? 1 : 0.55
        )
        .overlay(alignment: .bottomTrailing) {
            if isSelected {
                Image(systemName: "checkmark.seal.fill")
                    .font(.tabletopBody(19, weight: .bold))
                    .foregroundStyle(accentFill)
                    .padding(16)
                    .accessibilityHidden(true)
            }
        }
    }
}

// MARK: - SharePlay status card

struct SharePlayStatusCard: View {
    let status: SharePlayService.Status
    let isHost: Bool
    let onActivate: () -> Void
    let onDisconnect: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            iconView
            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(.tabletopBody(15, weight: .bold))
                    .foregroundStyle(TabletopTheme.ink)
                Text(detail)
                    .font(.tabletopBody(13))
                    .foregroundStyle(TabletopTheme.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
                actionView
                    .padding(.top, 2)
            }
            Spacer(minLength: 0)
        }
        .tactileCard(padding: 14, cornerRadius: 18, fill: background, borderColor: borderColor, elevation: 0.5)
    }

    @ViewBuilder
    private var iconView: some View {
        ZStack {
            Circle().fill(iconBackground)
            switch status {
            case .activating, .waiting:
                ProgressView()
                    .controlSize(.small)
                    .tint(iconColor)
            default:
                Image(systemName: iconName)
                    .font(.tabletopBody(16, weight: .bold))
                    .foregroundStyle(iconColor)
            }
        }
        .frame(width: 40, height: 40)
    }

    @ViewBuilder
    private var actionView: some View {
        switch status {
        case .idle, .unavailable:
            TabletopCompactFilledButton(
                title: "Iniciar SharePlay",
                systemImage: "phone.connection.fill",
                tint: TabletopTheme.crimson,
                action: onActivate
            )
        case .activating:
            EmptyView()
        case .waiting:
            TabletopCompactOutlinedButton(title: "Cancelar", systemImage: "xmark", action: onDisconnect)
        case .connected(let count):
            HStack(spacing: 8) {
                StatusBadge(
                    text: "\(count) en la llamada",
                    systemImage: "person.2.fill",
                    color: TabletopTheme.forestText,
                    background: TabletopTheme.forestSoft
                )
                TabletopCompactOutlinedButton(title: "Desconectar", action: onDisconnect)
            }
        }
    }

    private var title: String {
        switch status {
        case .idle: "SharePlay listo para conectar"
        case .activating: "Conectando con SharePlay…"
        case .waiting: "Esperando la sesión de FaceTime…"
        case .connected: "SharePlay en directo"
        case .unavailable: "SharePlay no disponible"
        }
    }

    private var detail: String {
        switch status {
        case .idle:
            "Inicia una llamada de FaceTime y comparte la actividad para jugar con voz en directo. En Simulador puedes seguir en local."
        case .activating:
            "Buscando una llamada de FaceTime activa en este dispositivo."
        case .waiting:
            "Acepta la invitación de SharePlay en la llamada. Mientras tanto, la mesa sigue preparada."
        case .connected(let count):
            if isHost {
                "\(count) \(count == 1 ? "persona conectada" : "personas conectadas"). Tú controlas la mesa y repartes las cartas."
            } else {
                "La mesa la controla el anfitrión. Tú revelas tu carta y votas en tu turno."
            }
        case .unavailable(let reason):
            reason
        }
    }

    private var background: Color {
        switch status {
        case .connected: TabletopTheme.forestSoft
        case .unavailable: TabletopTheme.goldSoft
        default: TabletopTheme.card
        }
    }

    private var borderColor: Color {
        switch status {
        case .connected: TabletopTheme.forest.opacity(0.3)
        case .unavailable: TabletopTheme.gold.opacity(0.35)
        default: TabletopTheme.border
        }
    }

    private var iconName: String {
        switch status {
        case .connected: "phone.connection.fill"
        case .unavailable: "wifi.exclamationmark"
        default: "phone.connection.fill"
        }
    }

    private var iconColor: Color {
        switch status {
        case .connected: TabletopTheme.forestText
        case .unavailable: TabletopTheme.goldText
        default: TabletopTheme.crimsonText
        }
    }

    private var iconBackground: Color {
        switch status {
        case .connected: TabletopTheme.card.opacity(0.7)
        case .unavailable: TabletopTheme.card.opacity(0.6)
        default: TabletopTheme.crimsonSoft
        }
    }
}

// MARK: - Deck card

struct DeckCard: View {
    let deck: WordDeck
    let isSelected: Bool
    let onTap: () -> Void
    var onDelete: (() -> Void)?
    var onHide: (() -> Void)?
    var onReport: (() -> Void)?

    private var isCommunity: Bool {
        !deck.isBuiltIn && !deck.isCustom
    }

    private var accentText: Color {
        if deck.isCustom { return TabletopTheme.goldText }
        return deck.id == "builtin.parejas" ? TabletopTheme.forestText : TabletopTheme.crimsonText
    }

    private var accentSoft: Color {
        if deck.isCustom { return TabletopTheme.goldSoft }
        return deck.id == "builtin.parejas" ? TabletopTheme.forestSoft : TabletopTheme.crimsonSoft
    }

    private var accentFill: Color {
        if deck.isCustom { return TabletopTheme.gold }
        return deck.id == "builtin.parejas" ? TabletopTheme.forest : TabletopTheme.crimson
    }

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            Button(action: onTap) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        ZStack {
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .fill(accentSoft)
                            Image(systemName: deck.iconName)
                                .font(.tabletopBody(17, weight: .semibold))
                                .foregroundStyle(accentText)
                        }
                        .frame(width: 38, height: 38)

                        Spacer()

                        if isSelected {
                            Image(systemName: "checkmark.seal.fill")
                                .font(.tabletopBody(18, weight: .bold))
                                .foregroundStyle(accentFill)
                        }
                    }

                    Text(deck.title)
                        .font(.tabletopDisplay(18, weight: .bold))
                        .foregroundStyle(TabletopTheme.ink)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)

                    Spacer(minLength: 0)

                    HStack(spacing: 4) {
                        Text(deck.isCustom ? "Propio · \(deck.pairs.count) parejas" : "\(deck.pairs.count) parejas")
                            .font(.tabletopLabel(11, weight: .semibold))
                            .foregroundStyle(deck.isCustom ? accentText : TabletopTheme.inkFaint)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        if onDelete != nil || (isCommunity && (onHide != nil || onReport != nil)) {
                            Color.clear.frame(width: 34, height: 34)
                        }
                    }
                }
                .frame(width: 138, height: 112, alignment: .topLeading)
                .padding(14)
                .background {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(isSelected ? TabletopTheme.cardRaised : TabletopTheme.card)
                        .shadow(color: TabletopTheme.shadow.opacity(0.13), radius: 10, x: 0, y: 6)
                }
                .overlay {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(isSelected ? accentFill : TabletopTheme.border, lineWidth: isSelected ? 2.5 : 1.5)
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Mazo \(deck.title), \(deck.pairs.count) parejas\(deck.isCustom ? ", personalizado" : "")\(isSelected ? ", seleccionado" : "")")
            .accessibilityAddTraits(isSelected ? .isSelected : [])

            if let onDelete {
                Button(action: onDelete) {
                    Image(systemName: "trash")
                        .font(.tabletopLabel(12, weight: .bold))
                        .foregroundStyle(TabletopTheme.crimsonText)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Eliminar mazo \(deck.title)")
            } else if isCommunity, onHide != nil || onReport != nil {
                Menu {
                    if let onHide {
                        Button(role: .destructive, action: onHide) {
                            Label("Ocultar mazo", systemImage: "eye.slash")
                        }
                    }
                    if let onReport {
                        Button(action: onReport) {
                            Label("Reportar mazo", systemImage: "flag")
                        }
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.tabletopLabel(13, weight: .bold))
                        .foregroundStyle(TabletopTheme.inkSoft)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Ocultar o reportar mazo \(deck.title)")
            }
        }
        .contextMenu {
            if isCommunity, onHide != nil || onReport != nil {
                if let onHide {
                    Button(role: .destructive, action: onHide) {
                        Label("Ocultar mazo", systemImage: "eye.slash")
                    }
                }
                if let onReport {
                    Button(action: onReport) {
                        Label("Reportar mazo", systemImage: "flag")
                    }
                }
            }
        }
    }
}

struct NewDeckCard: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                ZStack {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(TabletopTheme.crimsonSoft)
                    Image(systemName: "plus")
                        .font(.tabletopBody(17, weight: .black))
                        .foregroundStyle(TabletopTheme.crimsonText)
                }
                .frame(width: 38, height: 38)

                Text("+ Nuevo mazo")
                    .font(.tabletopDisplay(18, weight: .bold))
                    .foregroundStyle(TabletopTheme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .multilineTextAlignment(.leading)

                Spacer(minLength: 0)

                Text("Crea tus parejas")
                    .font(.tabletopLabel(11, weight: .semibold))
                    .foregroundStyle(TabletopTheme.crimsonText)
            }
            .frame(width: 138, height: 112, alignment: .topLeading)
            .padding(14)
            .background {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(TabletopTheme.card.opacity(0.62))
            }
            .overlay {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(
                        TabletopTheme.crimson.opacity(0.4),
                        style: StrokeStyle(lineWidth: 1.5, dash: [6, 5])
                    )
            }
            .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("+ Nuevo mazo")
        .accessibilityHint("Abre el editor para crear un mazo propio.")
        .accessibilityIdentifier("lobby.newDeck")
    }
}

// MARK: - Roster rows

struct PlayerRosterRow: View {
    let player: Player
    let subtitle: String
    let canRemove: Bool
    let onRemove: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            AvatarView(name: player.name, size: 38)
            VStack(alignment: .leading, spacing: 2) {
                Text(player.name)
                    .font(.tabletopBody(16, weight: .semibold))
                    .foregroundStyle(TabletopTheme.ink)
                    .lineLimit(1)
                Text(subtitle)
                    .font(.tabletopLabel(11, weight: .medium))
                    .foregroundStyle(TabletopTheme.inkFaint)
                    .lineLimit(1)
            }
            Spacer(minLength: 6)
            if player.score > 0 {
                PaperTag(text: "\(player.score) pts", color: TabletopTheme.goldText, background: TabletopTheme.goldSoft, icon: "star.fill")
            }
            Button(action: onRemove) {
                Image(systemName: "xmark")
                    .font(.tabletopLabel(12, weight: .bold))
                    .foregroundStyle(TabletopTheme.inkFaint)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!canRemove)
            .accessibilityLabel("Quitar a \(player.name)")
        }
        .frame(minHeight: 54)
    }
}

struct CoupleRosterRow: View {
    let couple: CouplePair
    let playerA: Player?
    let playerB: Player?
    let canRemove: Bool
    let onRemove: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            ZStack {
                AvatarView(name: playerA?.name ?? "A", size: 36)
                    .offset(x: -9)
                    .overlay(Circle().strokeBorder(TabletopTheme.card, lineWidth: 2).offset(x: -9))
                AvatarView(name: playerB?.name ?? "B", size: 36)
                    .offset(x: 9)
                    .overlay(Circle().strokeBorder(TabletopTheme.card, lineWidth: 2).offset(x: 9))
            }
            .frame(width: 62, height: 44)

            VStack(alignment: .leading, spacing: 2) {
                Text(couple.name)
                    .font(.tabletopBody(16, weight: .semibold))
                    .foregroundStyle(TabletopTheme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                HStack(spacing: 4) {
                    Image(systemName: "heart.fill")
                        .font(.tabletopLabel(8, weight: .bold))
                    Text("Pareja · 2 jugadores")
                        .font(.tabletopLabel(11, weight: .medium))
                }
                .foregroundStyle(TabletopTheme.forestText)
            }

            Spacer(minLength: 6)

            Button(action: onRemove) {
                Image(systemName: "xmark")
                    .font(.tabletopLabel(12, weight: .bold))
                    .foregroundStyle(TabletopTheme.inkFaint)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!canRemove)
            .accessibilityLabel("Quitar pareja \(couple.name)")
        }
        .padding(.leading, 10)
        .padding(.trailing, 4)
        .padding(.vertical, 6)
        .background {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(TabletopTheme.card)
                .shadow(color: TabletopTheme.shadow.opacity(0.10), radius: 8, x: 0, y: 4)
        }
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(TabletopTheme.border, lineWidth: 1.5)
        }
    }
}
