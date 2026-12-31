import SwiftUI

struct SpeakingRoundView: View {
    let engine: GameEngine
    @State private var viewModel: SpeakingViewModel
    @State private var showExitConfirmation = false

    init(engine: GameEngine) {
        self.engine = engine
        _viewModel = State(initialValue: SpeakingViewModel(engine: engine))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                RoundTopBar(
                    eyebrow: "Ronda \(engine.roundNumber) · Voz en directo",
                    title: "Ronda de pistas",
                    onExit: { showExitConfirmation = true }
                )

                turnOrderPanel

                voiceStatusBadge

                speakerCard

                clueCard

                Color.clear.frame(height: 4)
            }
            .padding(.horizontal, 20)
            .padding(.top, 10)
            .padding(.bottom, 16)
        }
        .scrollIndicators(.hidden)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            bottomCTA
        }
        .confirmationDialog("¿Salir de la ronda?", isPresented: $showExitConfirmation, titleVisibility: .visible) {
            Button("Volver al lobby", role: .destructive) {
                engine.returnToLobby()
            }
            Button("Seguir jugando", role: .cancel) {}
        } message: {
            Text("Se perderá el debate y los votos de esta ronda.")
        }
        .sensoryFeedback(.selection, trigger: engine.currentSpeakerIndex)
    }

    // MARK: Turn order

    private var turnOrderPanel: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                EyebrowLabel(text: "Orden de palabra")
                Spacer()
                Text("\(min(viewModel.currentIndex + 1, viewModel.roundPlayers.count)) / \(viewModel.roundPlayers.count)")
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

    // MARK: Voice badge

    private var voiceStatusBadge: some View {
        let connected = viewModel.connectionMode == .sharePlay && viewModel.isSharePlayConnected
        let selectedSharePlay = viewModel.connectionMode == .sharePlay && !viewModel.isSharePlayConnected

        let title: String
        let subtitle: String
        let icon: String
        let color: Color
        let background: Color

        if connected {
            title = "SharePlay en directo"
            subtitle = "Voz por FaceTime · \(viewModel.participantCount) en la llamada"
            icon = "phone.connection.fill"
            color = TabletopTheme.forestText
            background = TabletopTheme.forestSoft
        } else if selectedSharePlay {
            title = "SharePlay sin conexión"
            subtitle = "La ronda sigue en voz local, en persona"
            icon = "phone.down.fill"
            color = TabletopTheme.goldText
            background = TabletopTheme.goldSoft
        } else {
            title = "Modo local"
            subtitle = "Voz en persona · pasad el móvil tras cada pista"
            icon = "hand.raised.fill"
            color = TabletopTheme.inkSoft
            background = TabletopTheme.paperDeep
        }

        return HStack(spacing: 10) {
            ZStack {
                Circle().fill(TabletopTheme.card.opacity(0.75))
                Image(systemName: icon)
                    .font(.tabletopBody(14, weight: .bold))
                    .foregroundStyle(color)
            }
            .frame(width: 36, height: 36)

            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.tabletopBody(14, weight: .bold))
                    .foregroundStyle(color)
                Text(subtitle)
                    .font(.tabletopLabel(11, weight: .medium))
                    .foregroundStyle(TabletopTheme.inkSoft)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }

            Spacer(minLength: 4)

            if connected {
                HStack(spacing: 5) {
                    Circle()
                        .fill(TabletopTheme.forest)
                        .frame(width: 7, height: 7)
                    Text("EN VIVO")
                        .font(.tabletopLabel(10, weight: .bold))
                        .tracking(0.8)
                }
                .foregroundStyle(TabletopTheme.forestText)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(background)
        }
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(color.opacity(0.18), lineWidth: 1.5)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Speaker card

    private var speakerCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    EyebrowLabel(text: "Turno \(min(viewModel.currentIndex + 1, viewModel.roundPlayers.count)) de \(viewModel.roundPlayers.count)", color: TabletopTheme.crimsonText)
                    Text(viewModel.isCouplesMode ? "Pareja en el punto de mira" : "Tiene la palabra")
                        .font(.tabletopBody(14, weight: .medium))
                        .foregroundStyle(TabletopTheme.inkSoft)
                }
                Spacer(minLength: 8)

                if viewModel.showTimer {
                    SpeakingTimerBadge(viewModel: viewModel, style: .ring)
                }
            }

            if let speaker = viewModel.currentSpeaker {
                HStack(alignment: .center, spacing: 16) {
                    SpeakingSpeakerAvatar(viewModel: viewModel, speaker: speaker)

                    VStack(alignment: .leading, spacing: 5) {
                        if viewModel.isCouplesMode, let coupleName = viewModel.currentCoupleName {
                            HStack(spacing: 5) {
                                Image(systemName: "heart.fill")
                                    .font(.tabletopLabel(9, weight: .bold))
                                Text("PAREJA \(coupleName.uppercased())")
                                    .font(.tabletopLabel(10, weight: .bold))
                                    .tracking(1.1)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.7)
                            }
                            .foregroundStyle(TabletopTheme.forestText)
                        } else {
                            EyebrowLabel(text: "Jugador en curso", color: TabletopTheme.inkFaint)
                        }

                        Text(speaker.name)
                            .font(.tabletopDisplay(38, weight: .black))
                            .foregroundStyle(TabletopTheme.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                            .accessibilityIdentifier("speaking.speakerName")

                        if let nextName = viewModel.nextSpeakerName {
                            HStack(spacing: 5) {
                                Image(systemName: "arrow.right")
                                    .font(.tabletopLabel(10, weight: .bold))
                                Text("Después: \(nextName)")
                                    .font(.tabletopBody(13, weight: .medium))
                                    .lineLimit(1)
                            }
                            .foregroundStyle(TabletopTheme.inkSoft)
                        } else {
                            HStack(spacing: 5) {
                                Image(systemName: "flag.checkered")
                                    .font(.tabletopLabel(10, weight: .bold))
                                Text("Último turno antes de votar")
                                    .font(.tabletopBody(13, weight: .semibold))
                            }
                            .foregroundStyle(TabletopTheme.crimsonText)
                        }
                    }
                    Spacer(minLength: 0)
                }
            } else {
                Text("Preparando el siguiente turno…")
                    .font(.tabletopDisplay(24, weight: .bold))
                    .foregroundStyle(TabletopTheme.inkSoft)
                    .frame(maxWidth: .infinity, minHeight: 94, alignment: .leading)
            }

            if viewModel.showTimer {
                SpeakingTimerBadge(viewModel: viewModel, style: .bar)
            }

            SpeakingTimeUpNotice(viewModel: viewModel)
        }
        .tactileCard(padding: 18, cornerRadius: 22, fill: TabletopTheme.cardRaised, elevation: 1.05)
    }

    // MARK: Clue card

    private var clueCard: some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(TabletopTheme.crimsonSoft)
                Image(systemName: "quote.bubble.fill")
                    .font(.tabletopBody(17, weight: .semibold))
                    .foregroundStyle(TabletopTheme.crimsonText)
            }
            .frame(width: 42, height: 42)

            VStack(alignment: .leading, spacing: 4) {
                Text("Una pista, sin decir la palabra")
                    .font(.tabletopDisplay(18, weight: .bold))
                    .foregroundStyle(TabletopTheme.ink)
                Text(viewModel.isCouplesMode
                     ? "Describe lo que te sugiere tu palabra. Los infiltrados improvisan y pueden cubrirse entre ellos; tú también puedes mencionar a tu pareja."
                     : "Describe lo que te sugiere tu palabra. Los infiltrados improvisan con la palabra parecida; escucha quién duda o se pasa de concreto.")
                    .font(.tabletopBody(14))
                    .foregroundStyle(TabletopTheme.inkSoft)
                    .lineSpacing(1.5)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .tactileCard(padding: 16, cornerRadius: 20, elevation: 0.6)
    }

    // MARK: CTA

    private var bottomCTA: some View {
        VStack(spacing: 10) {
            if !engine.sharePlayIsHost {
                Text("Tus cambios de turno se sincronizan con el anfitrión.")
                    .font(.tabletopLabel(12, weight: .semibold))
                    .foregroundStyle(TabletopTheme.goldText)
            }

            if viewModel.isLastSpeaker {
                TabletopPrimaryButton(
                    title: engine.isVotingEnabled ? "Ir a votar" : "Revelar infiltrado",
                    systemImage: engine.isVotingEnabled ? "checkmark.seal.fill" : "eye.fill",
                    iconLeading: true,
                    tint: TabletopTheme.crimson
                ) {
                    withAnimation(.snappy(duration: 0.35)) {
                        viewModel.goToVoting()
                    }
                }
            } else {
                HStack(spacing: 10) {
                    TabletopSecondaryButton(
                        title: engine.isVotingEnabled ? "Ir a votar" : "Revelar",
                        systemImage: engine.isVotingEnabled ? "checkmark.seal.fill" : "eye.fill"
                    ) {
                        withAnimation(.snappy(duration: 0.35)) {
                            viewModel.goToVoting()
                        }
                    }

                    TabletopPrimaryButton(title: "Siguiente turno", systemImage: "arrow.right", tint: TabletopTheme.crimson) {
                        withAnimation(.snappy(duration: 0.35)) {
                            viewModel.advanceTurn()
                        }
                    }
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .background {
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
        .animation(.snappy(duration: 0.25), value: viewModel.isLastSpeaker)
    }
}

// MARK: - Timer isolation

/// Countdown UI isolated in its own view so 1-second timer updates only invalidate this badge,
/// not the full speaking round hierarchy.
private struct SpeakingTimerBadge: View {
    enum Style {
        case ring
        case bar
    }

    let viewModel: SpeakingViewModel
    let style: Style

    private var color: Color {
        if viewModel.isTimeUp { return TabletopTheme.crimson }
        if viewModel.timerProgress <= 0.25 { return TabletopTheme.gold }
        return TabletopTheme.forest
    }

    var body: some View {
        switch style {
        case .ring:
            ring
        case .bar:
            bar
        }
    }

    private var ring: some View {
        ZStack {
            Circle()
                .stroke(TabletopTheme.hairline, lineWidth: 6)
            Circle()
                .trim(from: 0, to: viewModel.timerProgress)
                .stroke(color, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.linear(duration: 0.3), value: viewModel.timerProgress)
            VStack(spacing: -1) {
                Text(viewModel.formattedTime)
                    .font(.tabletopDisplay(19, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(viewModel.isTimeUp ? TabletopTheme.crimsonText : TabletopTheme.ink)
                Text("REST")
                    .font(.tabletopLabel(8, weight: .bold))
                    .tracking(1.0)
                    .foregroundStyle(TabletopTheme.inkFaint)
            }
        }
        .frame(width: 76, height: 76)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(viewModel.isTimeUp ? "Tiempo agotado" : "Tiempo restante \(viewModel.timeRemaining) segundos")
    }

    private var bar: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule(style: .continuous)
                    .fill(TabletopTheme.hairline)
                Capsule(style: .continuous)
                    .fill(color)
                    .frame(width: max(proxy.size.width * viewModel.timerProgress, viewModel.timeRemaining > 0 ? 6 : 0))
            }
        }
        .frame(height: 6)
        .animation(.linear(duration: 0.3), value: viewModel.timerProgress)
    }
}

/// Keeps the time-up avatar ring in its own subview so the parent never observes timer ticks.
private struct SpeakingSpeakerAvatar: View {
    let viewModel: SpeakingViewModel
    let speaker: Player

    var body: some View {
        let isTimeUp = viewModel.isTimeUp
        ZStack {
            Circle()
                .fill(AvatarTone.forName(speaker.name).background)
                .frame(width: 94, height: 94)
            Circle()
                .strokeBorder(
                    isTimeUp ? TabletopTheme.crimson : TabletopTheme.ink.opacity(0.16),
                    lineWidth: isTimeUp ? 2.5 : 1.5
                )
                .frame(width: 94, height: 94)
            AvatarView(name: speaker.name, size: 82)
        }
        .accessibilityHidden(true)
        .animation(.snappy(duration: 0.25), value: isTimeUp)
    }
}

/// Shows the time-up message without making the parent view track the per-second countdown.
private struct SpeakingTimeUpNotice: View {
    let viewModel: SpeakingViewModel

    var body: some View {
        Group {
            if viewModel.isTimeUp {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "hourglass.bottomhalf.filled")
                        .font(.tabletopLabel(12, weight: .bold))
                    Text("Tiempo agotado. Da tu pista y pasa el turno.")
                        .font(.tabletopBody(13, weight: .semibold))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(TabletopTheme.crimsonText)
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(TabletopTheme.crimsonSoft))
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .animation(.snappy(duration: 0.25), value: viewModel.isTimeUp)
    }
}
