import SwiftUI

struct RevealCardView: View {
    let engine: GameEngine
    @State private var viewModel: RevealViewModel
    @State private var showExitConfirmation = false

    init(engine: GameEngine) {
        self.engine = engine
        _viewModel = State(initialValue: RevealViewModel(engine: engine))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                RoundTopBar(
                    eyebrow: "Ronda \(engine.roundNumber) · Reparto secreto",
                    title: "Carta bajo la manga",
                    onExit: { showExitConfirmation = true }
                )

                turnOrderPanel

                dealHeader

                RevealPlayingCard(
                    assignment: viewModel.assignment,
                    playerName: viewModel.currentPlayer?.name ?? "Jugador",
                    isCouplesMode: viewModel.isCouplesMode,
                    roundNumber: engine.roundNumber,
                    cardIndex: viewModel.currentIndex + 1,
                    cardCount: viewModel.totalCount,
                    isRevealed: viewModel.isRevealed,
                    isPressing: viewModel.isPressing,
                    onPressingChanged: { pressing in
                        viewModel.setPressing(pressing)
                    },
                    onReveal: {
                        viewModel.reveal()
                    }
                )
                .frame(maxWidth: .infinity)

                privacyHint

                if viewModel.isCouplesMode {
                    couplesPanel
                }

                Color.clear.frame(height: 4)
            }
            .padding(.horizontal, 20)
            .padding(.top, 10)
            .padding(.bottom, 16)
        }
        .scrollIndicators(.hidden)
        .task {
            if ProcessInfo.processInfo.arguments.contains("-uiPreviewRevealed") {
                viewModel.reveal()
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            bottomCTA
        }
        .confirmationDialog("¿Salir de la ronda?", isPresented: $showExitConfirmation, titleVisibility: .visible) {
            Button("Volver al lobby", role: .destructive) {
                viewModel.conceal()
                engine.returnToLobby()
            }
            Button("Seguir jugando", role: .cancel) {}
        } message: {
            Text("Se perderán las cartas repartidas de esta ronda.")
        }
        .sensoryFeedback(.impact(weight: .heavy, intensity: 0.9), trigger: viewModel.revealCount)
        .sensoryFeedback(.selection, trigger: engine.currentRevealIndex)
        .onChange(of: engine.currentRevealIndex) { _, _ in
            viewModel.resetForNewPlayer()
        }
        .onChange(of: engine.phase) { _, newPhase in
            if newPhase != .reveal {
                viewModel.conceal()
            }
        }
    }

    // MARK: Turn order

    private var turnOrderPanel: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                EyebrowLabel(text: "Orden de revelado")
                Spacer()
                Text("\(min(viewModel.currentIndex + 1, viewModel.totalCount)) / \(viewModel.totalCount)")
                    .font(.tabletopLabel(12, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(TabletopTheme.inkSoft)
            }

            TurnOrderStrip(
                players: viewModel.roundPlayers,
                activeIndex: viewModel.currentIndex,
                activeColor: TabletopTheme.crimson
            )
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 12)
        .background {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(TabletopTheme.card.opacity(0.72))
        }
        .overlay {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(TabletopTheme.hairline, lineWidth: 1)
        }
    }

    // MARK: Deal header

    private var dealHeader: some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                EyebrowLabel(text: "Turno de \(viewModel.currentPlayer?.name ?? "jugador")", color: TabletopTheme.crimsonText)
                Text("Pasa el móvil a \(viewModel.currentPlayer?.name ?? "la siguiente persona")")
                    .font(.tabletopDisplay(21, weight: .bold))
                    .foregroundStyle(TabletopTheme.ink)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
            }
            Spacer(minLength: 6)
            StatusBadge(
                text: viewModel.isRevealed ? "Visible" : "Protegida",
                systemImage: viewModel.isRevealed ? "lock.open.fill" : "lock.fill",
                color: viewModel.isRevealed ? TabletopTheme.crimsonText : TabletopTheme.inkSoft,
                background: viewModel.isRevealed ? TabletopTheme.crimsonSoft : TabletopTheme.paperDeep
            )
            .animation(.snappy(duration: 0.2), value: viewModel.isRevealed)
        }
    }

    // MARK: Privacy hint

    private var privacyHint: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "hand.tap.fill")
                .font(.tabletopLabel(12, weight: .bold))
                .foregroundStyle(TabletopTheme.crimsonText)
                .padding(.top, 1)
            Text("Mantén pulsado dentro de la carta para ver tu rol y tu palabra. Al soltar, se oculta de nuevo.")
                .font(.tabletopBody(13, weight: .medium))
                .foregroundStyle(TabletopTheme.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 4)
    }

    // MARK: Couples

    private var couplesPanel: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                EyebrowLabel(text: "Parejas en la mesa", color: TabletopTheme.forestText)
                Spacer()
                Text("Tu pareja va marcada")
                    .font(.tabletopLabel(11, weight: .medium))
                    .foregroundStyle(TabletopTheme.inkFaint)
            }
            CouplePillsRow(couples: engine.couples, highlightedCoupleId: viewModel.currentCoupleId)
        }
        .padding(12)
        .background {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(TabletopTheme.card.opacity(0.72))
        }
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(TabletopTheme.hairline, lineWidth: 1)
        }
    }

    // MARK: CTA

    private var bottomCTA: some View {
        VStack(spacing: 8) {
            if !engine.sharePlayIsHost {
                Text("Tu avance se sincroniza con el anfitrión de la llamada.")
                    .font(.tabletopLabel(12, weight: .semibold))
                    .foregroundStyle(TabletopTheme.goldText)
            }
            TabletopPrimaryButton(
                title: viewModel.ctaTitle,
                systemImage: viewModel.ctaIcon,
                tint: TabletopTheme.crimson
            ) {
                withAnimation(.snappy(duration: 0.35)) {
                    viewModel.advance()
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .background(bottomFade)
    }

    private var bottomFade: some View {
        LinearGradient(
            colors: [
                TabletopTheme.paper.opacity(0),
                TabletopTheme.paper.opacity(0.94),
                TabletopTheme.paper
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        .ignoresSafeArea()
    }
}

// MARK: - The playing card

private struct RevealPlayingCard: View {
    let assignment: RoleAssignment?
    let playerName: String
    let isCouplesMode: Bool
    let roundNumber: Int
    let cardIndex: Int
    let cardCount: Int
    let isRevealed: Bool
    let isPressing: Bool
    let onPressingChanged: (Bool) -> Void
    let onReveal: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)

        ZStack {
            RevealCardBack(
                playerName: playerName,
                roundNumber: roundNumber,
                cardIndex: cardIndex,
                cardCount: cardCount,
                isPressing: isPressing
            )
            .opacity(isRevealed ? 0 : 1)
            .scaleEffect(isRevealed ? 0.975 : 1)

            if let assignment {
                RevealCardFace(
                    assignment: assignment,
                    playerName: playerName,
                    isCouplesMode: isCouplesMode,
                    roundNumber: roundNumber,
                    cardIndex: cardIndex,
                    cardCount: cardCount
                )
                .opacity(isRevealed ? 1 : 0)
                .scaleEffect(isRevealed ? 1 : 0.975)
            }
        }
        .aspectRatio(0.67, contentMode: .fit)
        .frame(maxWidth: 322)
        .background {
            shape
                .fill(Color(hex: 0x16161A))
                .shadow(color: TabletopTheme.shadow.opacity(0.28), radius: isPressing ? 10 : 20, x: 0, y: isPressing ? 5 : 14)
                .shadow(color: TabletopTheme.shadow.opacity(0.12), radius: 2, x: 0, y: 1)
        }
        .clipShape(shape)
        .overlay {
            shape.strokeBorder(
                isRevealed
                    ? (assignment?.isImpostor == true ? TabletopTheme.crimson : TabletopTheme.forest)
                    : TabletopTheme.ink.opacity(0.2),
                lineWidth: 1.5
            )
        }
        .scaleEffect(isPressing ? 0.986 : 1)
        .animation(.spring(response: 0.38, dampingFraction: 0.8), value: isRevealed)
        .animation(.easeOut(duration: 0.16), value: isPressing)
        .contentShape(shape)
        .onLongPressGesture(minimumDuration: 0.18, maximumDistance: 70, perform: {
            onReveal()
        }, onPressingChanged: { pressing in
            onPressingChanged(pressing)
        })
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityHint("Mantén pulsado para ver tu rol y tu palabra; suelta para ocultarla.")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction {
            onReveal()
        }
    }

    private var accessibilityLabel: String {
        if isRevealed, let assignment {
            let wordText = assignment.isImpostor && assignment.isBlind ? "sin palabra" : assignment.word
            var parts = ["Carta de \(playerName)", "Rol: \(roleTitle(for: assignment))", "Palabra: \(wordText)"]
            if assignment.isImpostor && assignment.isBlind {
                parts.append("Improvisa escuchando a los demás")
            }
            if let partner = assignment.partnerName {
                parts.append("Pareja: \(partner)")
            }
            return parts.joined(separator: ". ")
        }
        return "Carta protegida de \(playerName)"
    }

    private func roleTitle(for assignment: RoleAssignment) -> String {
        if assignment.isImpostor {
            return isCouplesMode ? "Pareja infiltrada" : "Infiltrado"
        }
        return isCouplesMode ? "Pareja inocente" : "Inocente"
    }
}

// MARK: - Card back

private struct RevealCardBack: View {
    let playerName: String
    let roundNumber: Int
    let cardIndex: Int
    let cardCount: Int
    let isPressing: Bool

    private let cardInk = Color(hex: 0x16161A)
    private let parchment = Color(hex: 0xF7F3EB)

    var body: some View {
        ZStack {
            cardInk

            cardPattern

            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(parchment.opacity(0.5), lineWidth: 1.5)
                .padding(12)
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(parchment.opacity(0.18), lineWidth: 1)
                .padding(19)

            VStack(spacing: 12) {
                HStack {
                    Text("INFILTRADO")
                        .font(.tabletopLabel(11, weight: .bold))
                        .tracking(2.4)
                    Spacer()
                    Text("RONDA \(roundNumber) · \(cardIndex)/\(cardCount)")
                        .font(.tabletopLabel(10, weight: .semibold))
                        .tracking(0.8)
                }
                .foregroundStyle(parchment.opacity(0.68))

                Spacer(minLength: 4)

                WaxSealMark(size: 112)

                Spacer(minLength: 4)

                VStack(spacing: 8) {
                    Text("CARTA DE \(playerName.uppercased())")
                        .font(.tabletopLabel(10, weight: .bold))
                        .tracking(1.7)
                        .foregroundStyle(parchment.opacity(0.62))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)

                    Text(isPressing ? "Suelta para ocultar" : "Mantén pulsado\npara revelar")
                        .font(.tabletopDisplay(26, weight: .bold))
                        .foregroundStyle(parchment)
                        .multilineTextAlignment(.center)
                        .lineSpacing(1)
                        .fixedSize(horizontal: false, vertical: true)

                    Text(isPressing ? "Sigue pulsando para leer tu carta." : "Solo tus ojos. La carta se oculta al soltar.")
                        .font(.tabletopBody(13))
                        .foregroundStyle(parchment.opacity(0.64))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 2)

                HStack(spacing: 8) {
                    Rectangle().fill(parchment.opacity(0.25)).frame(width: 26, height: 1)
                    Image(systemName: "hand.tap.fill")
                        .font(.tabletopLabel(11, weight: .bold))
                    Rectangle().fill(parchment.opacity(0.25)).frame(width: 26, height: 1)
                }
                .foregroundStyle(parchment.opacity(0.7))
            }
            .padding(.horizontal, 32)
            .padding(.vertical, 30)
        }
    }

    private var cardPattern: some View {
        Canvas { context, size in
            let step: CGFloat = 28
            var x = -size.height
            while x < size.width {
                var path = Path()
                path.move(to: CGPoint(x: x, y: 0))
                path.addLine(to: CGPoint(x: x + size.height, y: size.height))
                context.stroke(path, with: .color(parchment.opacity(0.055)), lineWidth: 1)
                x += step
            }
            let dotStep: CGFloat = 26
            var y: CGFloat = 13
            while y < size.height {
                var dx: CGFloat = 13
                while dx < size.width {
                    let rect = CGRect(x: dx - 0.8, y: y - 0.8, width: 1.6, height: 1.6)
                    context.fill(Path(ellipseIn: rect), with: .color(parchment.opacity(0.10)))
                    dx += dotStep
                }
                y += dotStep
            }
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Card face

private struct RevealCardFace: View {
    let assignment: RoleAssignment
    let playerName: String
    let isCouplesMode: Bool
    let roundNumber: Int
    let cardIndex: Int
    let cardCount: Int

    private let parchment = Color(hex: 0xF7F3EB)

    private var accentFill: Color {
        assignment.isImpostor ? TabletopTheme.crimson : TabletopTheme.forest
    }

    private var accentText: Color {
        assignment.isImpostor ? TabletopTheme.crimsonText : TabletopTheme.forestText
    }

    private var accentSoft: Color {
        assignment.isImpostor ? TabletopTheme.crimsonSoft : TabletopTheme.forestSoft
    }

    private var roleTitle: String {
        if assignment.isImpostor {
            return isCouplesMode ? "Pareja infiltrada" : "Infiltrado"
        }
        return isCouplesMode ? "Pareja inocente" : "Inocente"
    }

    private var roleIcon: String {
        if assignment.isImpostor {
            return isCouplesMode ? "heart.slash.fill" : "eye.slash.fill"
        }
        return isCouplesMode ? "heart.fill" : "checkmark.seal.fill"
    }

    private var isBlindImpostor: Bool {
        assignment.isImpostor && assignment.isBlind
    }

    private var roleMessage: String {
        if isBlindImpostor {
            return isCouplesMode
                ? "Los dos sois la pareja infiltrada. Esta ronda jugáis sin palabra: escuchad y cubríos."
                : "No conoces ninguna palabra. Escucha las pistas de los demás y disimula."
        }
        return switch (assignment.isImpostor, isCouplesMode) {
        case (true, true):
            "Los dos sois la pareja infiltrada. Conocéis la palabra falsa y podéis cubríos."
        case (true, false):
            "No conoces la palabra real. Escucha, improvisa y pasa desapercibido."
        case (false, true):
            "Tú y tu pareja tenéis la palabra real. Describidla sin decirla."
        case (false, false):
            "Conoces la palabra secreta. Descríbela sin decirla literalmente."
        }
    }

    var body: some View {
        ZStack {
            TabletopTheme.card

            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .strokeBorder(TabletopTheme.ink.opacity(0.16), lineWidth: 1.5)
                .padding(12)

            VStack(spacing: 0) {
                HStack {
                    Text("INFILTRADO")
                        .font(.tabletopLabel(11, weight: .bold))
                        .tracking(2.4)
                        .foregroundStyle(TabletopTheme.inkSoft)
                    Spacer()
                    Text("RONDA \(roundNumber) · \(cardIndex)/\(cardCount)")
                        .font(.tabletopLabel(10, weight: .semibold))
                        .tracking(0.8)
                        .foregroundStyle(TabletopTheme.inkFaint)
                }

                Spacer(minLength: 10)

                ZStack {
                    Circle()
                        .fill(accentFill)
                        .frame(width: 86, height: 86)
                        .shadow(color: accentFill.opacity(0.3), radius: 10, x: 0, y: 6)
                    Circle()
                        .strokeBorder(parchment.opacity(0.85), lineWidth: 2)
                        .frame(width: 72, height: 72)
                    Image(systemName: roleIcon)
                        .font(.tabletopBody(30, weight: .bold))
                        .foregroundStyle(parchment)
                }
                .accessibilityHidden(true)

                Text("TU ROL")
                    .font(.tabletopLabel(10, weight: .bold))
                    .tracking(1.9)
                    .foregroundStyle(accentText)
                    .padding(.top, 12)

                Text(roleTitle)
                    .font(.tabletopDisplay(33, weight: .black))
                    .foregroundStyle(accentText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)
                    .padding(.top, 2)
                    .accessibilityIdentifier("reveal.role")

                Text(roleMessage)
                    .font(.tabletopBody(13.5, weight: .medium))
                    .foregroundStyle(TabletopTheme.inkSoft)
                    .multilineTextAlignment(.center)
                    .lineSpacing(1.5)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 5)
                    .padding(.horizontal, 4)

                HStack(spacing: 8) {
                    Rectangle().fill(TabletopTheme.hairline).frame(height: 1)
                    Image(systemName: "diamond.fill")
                        .font(.system(size: 5, weight: .bold))
                        .foregroundStyle(accentFill.opacity(0.65))
                    Rectangle().fill(TabletopTheme.hairline).frame(height: 1)
                }
                .padding(.vertical, 11)

                VStack(spacing: 6) {
                    Text("TU PALABRA")
                        .font(.tabletopLabel(10, weight: .bold))
                        .tracking(1.9)
                        .foregroundStyle(TabletopTheme.inkFaint)

                    if isBlindImpostor {
                        VStack(spacing: 5) {
                            Text("SIN PALABRA")
                                .font(.tabletopDisplay(32, weight: .black))
                                .foregroundStyle(TabletopTheme.crimsonText)
                                .multilineTextAlignment(.center)
                                .lineLimit(1)
                                .minimumScaleFactor(0.6)
                                .accessibilityIdentifier("reveal.word")

                            Text("Eres el infiltrado: improvisa escuchando a los demás")
                                .font(.tabletopBody(13, weight: .semibold))
                                .foregroundStyle(TabletopTheme.inkSoft)
                                .multilineTextAlignment(.center)
                                .lineSpacing(1.5)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.horizontal, 2)
                        }
                        .frame(maxWidth: .infinity, minHeight: 88, alignment: .center)
                    } else {
                        Text(assignment.word)
                            .font(.tabletopDisplay(40, weight: .black))
                            .foregroundStyle(TabletopTheme.ink)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                            .minimumScaleFactor(0.44)
                            .frame(maxWidth: .infinity, minHeight: 88, alignment: .center)
                            .accessibilityIdentifier("reveal.word")
                    }
                }

                if isCouplesMode, let partnerName = assignment.partnerName {
                    HStack(spacing: 6) {
                        Image(systemName: "heart.fill")
                            .font(.tabletopLabel(10, weight: .bold))
                        Text("Tu pareja es \(partnerName)")
                            .font(.tabletopLabel(13, weight: .bold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                    .foregroundStyle(TabletopTheme.forestText)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 36)
                    .background(Capsule(style: .continuous).fill(TabletopTheme.forestSoft))
                    .overlay(Capsule(style: .continuous).strokeBorder(TabletopTheme.forest.opacity(0.25), lineWidth: 1.5))
                    .padding(.top, 6)
                }

                Spacer(minLength: 8)

                HStack(spacing: 6) {
                    Image(systemName: "lock.open.fill")
                        .font(.system(size: 9, weight: .bold))
                    Text("Suelta el dedo para ocultar")
                        .font(.tabletopLabel(10, weight: .semibold))
                        .tracking(0.3)
                }
                .foregroundStyle(TabletopTheme.inkFaint)
            }
            .padding(.horizontal, 26)
            .padding(.vertical, 26)
        }
    }
}
