import StoreKit
import SwiftUI

struct ResultView: View {
    let engine: GameEngine
    @State private var viewModel: ResultViewModel
    @Environment(\.requestReview) private var requestReview
    @State private var reviewPromptService = ReviewPromptService()

    init(engine: GameEngine, reviewPromptService: ReviewPromptService? = nil) {
        self.engine = engine
        _viewModel = State(initialValue: ResultViewModel(engine: engine))
        _reviewPromptService = State(initialValue: reviewPromptService ?? ReviewPromptService())
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                topBar

                if viewModel.isRevealed {
                    revealedContent
                        .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .top)))
                } else {
                    sealedVerdict
                        .transition(.opacity.combined(with: .scale(scale: 0.96)))
                }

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
        .task {
            await viewModel.revealAfterBeat()
            // Native review request after achievement with cooldown
            if reviewPromptService.recordCompletedRoundAndShouldRequestReview() {
                requestReview()
            }
        }
        .animation(.spring(response: 0.55, dampingFraction: 0.8), value: viewModel.isRevealed)
        .sensoryFeedback(.impact(weight: .heavy, intensity: 0.9), trigger: viewModel.isRevealed)
    }

    // MARK: Colors driven by the eliminated role

    private var accentFill: Color {
        viewModel.wasInfiltrator ? TabletopTheme.crimson : TabletopTheme.forest
    }

    private var accentText: Color {
        viewModel.wasInfiltrator ? TabletopTheme.crimsonText : TabletopTheme.forestText
    }

    private var accentSoft: Color {
        viewModel.wasInfiltrator ? TabletopTheme.crimsonSoft : TabletopTheme.forestSoft
    }

    // MARK: Top bar

    private var topBar: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    EyebrowLabel(text: "Ronda \(viewModel.roundNumber) · Resultado", color: TabletopTheme.crimsonText)
                    Text("El veredicto")
                        .font(.tabletopDisplay(32, weight: .black))
                        .foregroundStyle(TabletopTheme.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                Spacer(minLength: 8)
                WaxSealMark(size: 46)
            }
            EditorialRule()
        }
    }

    // MARK: Sealed state

    private var sealedVerdict: some View {
        VStack(spacing: 14) {
            WaxSealMark(size: 104)

            EyebrowLabel(text: "Recuento secreto", color: TabletopTheme.inkFaint, alignment: .center)

            Text("El veredicto está sellado")
                .font(.tabletopDisplay(27, weight: .bold))
                .foregroundStyle(TabletopTheme.ink)
                .multilineTextAlignment(.center)

            Text("La mesa contiene la respiración mientras se cuentan los últimos votos…")
                .font(.tabletopBody(14))
                .foregroundStyle(TabletopTheme.inkSoft)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            ProgressView()
                .tint(TabletopTheme.crimson)
                .padding(.top, 2)
        }
        .frame(maxWidth: .infinity, minHeight: 360)
        .tactileCard(padding: 24, cornerRadius: 24, fill: TabletopTheme.cardRaised, elevation: 1.1)
    }

    // MARK: Revealed content

    private var revealedContent: some View {
        VStack(alignment: .leading, spacing: 18) {
            verdictCard
            if viewModel.civilianWord != nil || viewModel.impostorWord != nil {
                wordsCard
            }
            if !viewModel.tallies.isEmpty {
                tallyCard
            }
            scoreboardCard
        }
    }

    private var verdictCard: some View {
        VStack(spacing: 12) {
            HStack {
                EyebrowLabel(text: "Veredicto de la mesa", color: accentText)
                Spacer()
                PaperTag(text: "RONDA \(viewModel.roundNumber)", color: TabletopTheme.inkSoft, background: TabletopTheme.paperDeep)
            }

            ZStack {
                Circle()
                    .fill(accentFill)
                    .frame(width: 86, height: 86)
                    .shadow(color: accentFill.opacity(0.3), radius: 10, x: 0, y: 6)
                Circle()
                    .strokeBorder(TabletopTheme.parchmentOnSeal.opacity(0.85), lineWidth: 2)
                    .frame(width: 72, height: 72)
                Image(systemName: viewModel.stampIcon)
                    .font(.tabletopBody(30, weight: .bold))
                    .foregroundStyle(TabletopTheme.parchmentOnSeal)
            }
            .padding(.top, 2)
            .accessibilityHidden(true)

            Text(viewModel.eliminatedCaption)
                .font(.tabletopLabel(10, weight: .bold))
                .tracking(1.9)
                .foregroundStyle(TabletopTheme.inkFaint)

            Text(viewModel.eliminatedTitle)
                .font(.tabletopDisplay(42, weight: .black))
                .foregroundStyle(TabletopTheme.ink)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.52)
                .accessibilityIdentifier("result.eliminated")

            HStack(spacing: 7) {
                Image(systemName: viewModel.stampIcon)
                    .font(.tabletopLabel(12, weight: .bold))
                Text(viewModel.stampText)
                    .font(.tabletopLabel(12, weight: .black))
                    .tracking(1.3)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(Capsule(style: .continuous).fill(accentFill))
            .overlay(Capsule(style: .continuous).strokeBorder(.white.opacity(0.22), lineWidth: 1))
            .rotationEffect(.degrees(-1.5))
            .padding(.vertical, 2)

            Text(viewModel.headline)
                .font(.tabletopDisplay(25, weight: .bold))
                .foregroundStyle(accentText)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.72)
                .padding(.top, 2)

            Text(viewModel.subheadline)
                .font(.tabletopBody(14))
                .foregroundStyle(TabletopTheme.inkSoft)
                .multilineTextAlignment(.center)
                .lineSpacing(1.5)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .tactileCard(
            padding: 20,
            cornerRadius: 24,
            fill: TabletopTheme.cardRaised,
            borderColor: accentFill.opacity(0.45),
            elevation: 1.15
        )
    }

    private var wordsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            EyebrowLabel(text: "Las palabras de la ronda")

            HStack(spacing: 10) {
                wordColumn(
                    label: "PALABRA INOCENTE",
                    word: viewModel.civilianWord ?? "—",
                    icon: "checkmark.seal.fill",
                    color: TabletopTheme.forestText,
                    background: TabletopTheme.forestSoft
                )
                wordColumn(
                    label: "PALABRA INFILTRADA",
                    word: viewModel.impostorWord ?? "—",
                    icon: "eye.slash.fill",
                    color: TabletopTheme.crimsonText,
                    background: TabletopTheme.crimsonSoft
                )
            }
        }
        .tactileCard(padding: 16, cornerRadius: 20, elevation: 0.65)
    }

    private func wordColumn(label: String, word: String, icon: String, color: Color, background: Color) -> some View {
        VStack(spacing: 7) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.tabletopLabel(9, weight: .bold))
                Text(label)
                    .font(.tabletopLabel(9, weight: .bold))
                    .tracking(0.8)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
            }
            .foregroundStyle(color)

            Text(word)
                .font(.tabletopDisplay(21, weight: .bold))
                .foregroundStyle(TabletopTheme.ink)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity, minHeight: 50, alignment: .center)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity)
        .background {
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .fill(background)
        }
        .overlay {
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .strokeBorder(color.opacity(0.22), lineWidth: 1.2)
        }
    }

    private var tallyCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                EyebrowLabel(text: "Recuento de votos")
                Spacer()
                Text(viewModel.isCouplesMode ? "Votos por pareja" : "Votos por jugador")
                    .font(.tabletopLabel(11, weight: .medium))
                    .foregroundStyle(TabletopTheme.inkFaint)
            }

            if viewModel.wasTie {
                HStack(spacing: 6) {
                    Image(systemName: "equal.circle.fill")
                        .font(.tabletopLabel(11, weight: .bold))
                    Text("Empate: se elimina la primera opción por orden de mesa.")
                        .font(.tabletopBody(12, weight: .medium))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(TabletopTheme.goldText)
                .padding(9)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(TabletopTheme.goldSoft))
            }

            VStack(spacing: 11) {
                ForEach(viewModel.tallies) { tally in
                    let isEliminated = tally.targetId == viewModel.outcome?.eliminatedTargetId
                    VStack(spacing: 5) {
                        HStack(spacing: 6) {
                            if isEliminated {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.tabletopLabel(11, weight: .bold))
                                    .foregroundStyle(TabletopTheme.crimsonText)
                            }
                            Text(tally.targetName)
                                .font(.tabletopBody(14, weight: isEliminated ? .bold : .medium))
                                .foregroundStyle(isEliminated ? TabletopTheme.ink : TabletopTheme.inkSoft)
                                .lineLimit(1)
                            Spacer(minLength: 6)
                            Text("\(tally.votes) \(tally.votes == 1 ? "voto" : "votos")")
                                .font(.tabletopLabel(12, weight: .bold))
                                .monospacedDigit()
                                .foregroundStyle(isEliminated ? TabletopTheme.crimsonText : TabletopTheme.inkSoft)
                        }

                        GeometryReader { proxy in
                            let ratio = CGFloat(tally.votes) / CGFloat(viewModel.maxTallyVotes)
                            ZStack(alignment: .leading) {
                                Capsule(style: .continuous)
                                    .fill(TabletopTheme.hairline)
                                Capsule(style: .continuous)
                                    .fill(isEliminated ? TabletopTheme.crimson : TabletopTheme.ink.opacity(0.28))
                                    .frame(width: max(proxy.size.width * ratio, tally.votes > 0 ? 8 : 0))
                            }
                        }
                        .frame(height: 7)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(tally.targetName): \(tally.votes) \(tally.votes == 1 ? "voto" : "votos")\(isEliminated ? ", eliminado" : "")")
                }
            }
        }
        .tactileCard(padding: 16, cornerRadius: 20, elevation: 0.65)
    }

    private var scoreboardCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 8) {
                EyebrowLabel(text: "Marcador de la sesión")
                Spacer(minLength: 4)
                PaperTag(
                    text: "+\(viewModel.pointsAwarded) a ganadores",
                    color: TabletopTheme.goldText,
                    background: TabletopTheme.goldSoft,
                    icon: "star.fill"
                )
            }

            VStack(spacing: 0) {
                ForEach(Array(viewModel.scoreboard.enumerated()), id: \.element.id) { index, player in
                    scoreRow(player: player, rank: index + 1)
                    if index < viewModel.scoreboard.count - 1 {
                        Rectangle()
                            .fill(TabletopTheme.hairline)
                            .frame(height: 1)
                            .padding(.leading, 66)
                    }
                }
            }

            if viewModel.hasAccumulatedScores {
                Button {
                    withAnimation(.snappy(duration: 0.3)) {
                        viewModel.resetScores()
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.counterclockwise.circle.fill")
                            .font(.tabletopLabel(11, weight: .bold))
                        Text("Reiniciar marcador")
                            .font(.tabletopLabel(12, weight: .semibold))
                    }
                    .foregroundStyle(TabletopTheme.goldText)
                    .frame(minHeight: 44)
                    .padding(.horizontal, 8)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .accessibilityLabel("Reiniciar marcador de la sesión")
                .accessibilityHint("Pone a cero los puntos de todos los jugadores sin cambiar la mesa.")
                .accessibilityIdentifier("result.resetScores")
                .transition(.opacity)
            }
        }
        .tactileCard(padding: 16, cornerRadius: 22, elevation: 0.85)
        .animation(.snappy(duration: 0.25), value: viewModel.hasAccumulatedScores)
    }

    private func scoreRow(player: Player, rank: Int) -> some View {
        let scored = viewModel.didScore(player)
        return HStack(spacing: 9) {
            Text("\(rank)")
                .font(.tabletopDisplay(18, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(rank == 1 ? TabletopTheme.goldText : TabletopTheme.inkFaint)
                .frame(width: 20, alignment: .leading)

            AvatarView(name: player.name, size: 38)

            VStack(alignment: .leading, spacing: 2) {
                Text(player.name)
                    .font(.tabletopBody(15, weight: .semibold))
                    .foregroundStyle(TabletopTheme.ink)
                    .lineLimit(1)
                if viewModel.isCouplesMode, let coupleName = viewModel.coupleName(for: player) {
                    Text(coupleName)
                        .font(.tabletopLabel(11, weight: .medium))
                        .foregroundStyle(TabletopTheme.forestText)
                        .lineLimit(1)
                } else {
                    Text("Jugador")
                        .font(.tabletopLabel(11, weight: .medium))
                        .foregroundStyle(TabletopTheme.inkFaint)
                }
            }

            Spacer(minLength: 4)

            if scored {
                Text("+\(viewModel.pointsAwarded)")
                    .font(.tabletopLabel(11, weight: .bold))
                    .foregroundStyle(TabletopTheme.goldText)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 4)
                    .background(Capsule(style: .continuous).fill(TabletopTheme.goldSoft))
                    .accessibilityLabel("Suma \(viewModel.pointsAwarded) puntos")
            }

            Text("\(player.score)")
                .font(.tabletopDisplay(24, weight: .black))
                .monospacedDigit()
                .foregroundStyle(TabletopTheme.ink)
                .frame(minWidth: 26, alignment: .trailing)

            Text("pts")
                .font(.tabletopLabel(10, weight: .semibold))
                .foregroundStyle(TabletopTheme.inkFaint)
        }
        .frame(minHeight: 52)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Puesto \(rank), \(player.name), \(player.score) puntos\(scored ? ", suma \(viewModel.pointsAwarded) esta ronda" : "")")
    }

    // MARK: CTA

    private var bottomCTA: some View {
        VStack(spacing: 10) {
            if !engine.sharePlayIsHost {
                Text("Las decisiones se sincronizan con el anfitrión de la llamada.")
                    .font(.tabletopLabel(12, weight: .semibold))
                    .foregroundStyle(TabletopTheme.goldText)
            }

            TabletopPrimaryButton(
                title: "Nueva ronda — misma mesa",
                systemImage: "arrow.clockwise",
                tint: TabletopTheme.crimson,
                isEnabled: viewModel.isRevealed
            ) {
                withAnimation(.snappy(duration: 0.35)) {
                    viewModel.playAgainSameTable()
                }
            }

            TabletopSecondaryButton(
                title: "Volver al lobby",
                systemImage: "house.fill",
                isEnabled: viewModel.isRevealed
            ) {
                withAnimation(.snappy(duration: 0.35)) {
                    viewModel.returnToLobby()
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
    }
}
