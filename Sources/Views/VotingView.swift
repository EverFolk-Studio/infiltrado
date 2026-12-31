import SwiftUI

struct VotingView: View {
    let engine: GameEngine
    @State private var viewModel: VotingViewModel
    @State private var showExitConfirmation = false

    init(engine: GameEngine) {
        self.engine = engine
        _viewModel = State(initialValue: VotingViewModel(engine: engine))
    }

    private let gridColumns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                RoundTopBar(
                    eyebrow: "Ronda \(engine.roundNumber) · Votación",
                    title: "Voto secreto",
                    onExit: { showExitConfirmation = true }
                )

                ballotProgress

                voterCard

                candidatesSection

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
        .confirmationDialog("¿Salir de la votación?", isPresented: $showExitConfirmation, titleVisibility: .visible) {
            Button("Volver al lobby", role: .destructive) {
                viewModel.resetSelection()
                engine.returnToLobby()
            }
            Button("Seguir votando", role: .cancel) {}
        } message: {
            Text("Se perderán los votos emitidos en esta ronda.")
        }
        .sensoryFeedback(.selection, trigger: viewModel.selectionPulse)
        .sensoryFeedback(.impact(weight: .medium, intensity: 0.8), trigger: viewModel.confirmationPulse)
        .onChange(of: engine.currentVoterIndex) { _, _ in
            viewModel.resetSelection()
        }
        .onChange(of: engine.votes.count) { _, _ in
            viewModel.resetSelection()
        }
    }

    // MARK: Ballot progress

    private var ballotProgress: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                EyebrowLabel(text: "Votos emitidos")
                Spacer()
                Text("\(viewModel.castVoteCount) / \(viewModel.voterCount)")
                    .font(.tabletopLabel(12, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(TabletopTheme.inkSoft)
            }

            HStack(spacing: 5) {
                ForEach(0..<max(viewModel.voterCount, 1), id: \.self) { index in
                    Capsule(style: .continuous)
                        .fill(segmentColor(for: index))
                        .frame(height: 6)
                }
            }
            .animation(.snappy(duration: 0.3), value: viewModel.castVoteCount)
            .animation(.snappy(duration: 0.3), value: engine.currentVoterIndex)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 11)
        .background {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(TabletopTheme.card.opacity(0.72))
        }
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(TabletopTheme.hairline, lineWidth: 1)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Voto \(viewModel.voterNumber) de \(viewModel.voterCount). \(viewModel.castVoteCount) votos emitidos.")
    }

    private func segmentColor(for index: Int) -> Color {
        if index < viewModel.castVoteCount {
            return TabletopTheme.crimson
        }
        if index == engine.currentVoterIndex {
            return TabletopTheme.crimson.opacity(0.32)
        }
        return TabletopTheme.ink.opacity(0.12)
    }

    // MARK: Current voter

    private var voterCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                EyebrowLabel(text: "Voto secreto de", color: TabletopTheme.crimsonText)
                Spacer()
                StatusBadge(
                    text: "SECRETO",
                    systemImage: "lock.fill",
                    color: TabletopTheme.inkSoft,
                    background: TabletopTheme.paperDeep
                )
            }

            HStack(alignment: .center, spacing: 14) {
                ZStack {
                    Circle()
                        .fill(AvatarTone.forName(viewModel.voterName).background)
                        .frame(width: 84, height: 84)
                    Circle()
                        .strokeBorder(TabletopTheme.ink.opacity(0.14), lineWidth: 1.5)
                        .frame(width: 84, height: 84)
                    AvatarView(name: viewModel.voterName, size: 72)
                }
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 4) {
                    Text(viewModel.voterName)
                        .font(.tabletopDisplay(32, weight: .black))
                        .foregroundStyle(TabletopTheme.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.65)
                        .accessibilityIdentifier("voting.voterName")

                    if let coupleName = viewModel.voterCoupleName {
                        HStack(spacing: 5) {
                            Image(systemName: "heart.fill")
                                .font(.tabletopLabel(9, weight: .bold))
                            Text("Pareja \(coupleName)")
                                .font(.tabletopBody(13, weight: .medium))
                                .lineLimit(1)
                        }
                        .foregroundStyle(TabletopTheme.forestText)
                    }

                    Text(viewModel.isCouplesMode
                         ? "Elige la pareja que crees infiltrada. No puedes votar a la tuya."
                         : "Elige al jugador que crees infiltrado. No puedes votarte a ti.")
                        .font(.tabletopBody(13))
                        .foregroundStyle(TabletopTheme.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 2)
                }
                Spacer(minLength: 0)
            }
        }
        .tactileCard(padding: 16, cornerRadius: 20, fill: TabletopTheme.cardRaised, elevation: 0.95)
    }

    // MARK: Candidates

    private var candidatesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(
                eyebrow: viewModel.isCouplesMode ? "Parejas candidatas" : "Jugadores candidatos",
                title: viewModel.isCouplesMode ? "¿Qué pareja es la infiltrada?" : "¿Quién es el infiltrado?"
            )

            if viewModel.candidates.isEmpty {
                Text("No hay objetivos disponibles para este voto.")
                    .font(.tabletopBody(14))
                    .foregroundStyle(TabletopTheme.inkSoft)
                    .tactileCard(padding: 16, cornerRadius: 18, elevation: 0.5)
            } else if viewModel.isCouplesMode {
                VStack(spacing: 12) {
                    ForEach(viewModel.candidates) { candidate in
                        VoteCoupleCard(
                            candidate: candidate,
                            isSelected: viewModel.isSelected(candidate),
                            onTap: { select(candidate) }
                        )
                    }
                }
            } else {
                LazyVGrid(columns: gridColumns, spacing: 12) {
                    ForEach(viewModel.candidates) { candidate in
                        VotePlayerCard(
                            candidate: candidate,
                            isSelected: viewModel.isSelected(candidate),
                            onTap: { select(candidate) }
                        )
                    }
                }
            }

            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "lock.shield.fill")
                    .font(.tabletopLabel(12, weight: .bold))
                    .foregroundStyle(TabletopTheme.inkFaint)
                    .padding(.top, 1)
                Text("Tu elección es secreta. Solo se mostrará el recuento final de votos cuando hayáis votado todos.")
                    .font(.tabletopBody(13))
                    .foregroundStyle(TabletopTheme.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 4)
        }
    }

    private func select(_ candidate: VoteTarget) {
        withAnimation(.snappy(duration: 0.22)) {
            viewModel.select(candidate)
        }
    }

    // MARK: CTA

    private var helperText: String {
        if !viewModel.hasSelection {
            return viewModel.isCouplesMode ? "Toca una pareja para marcar tu voto." : "Toca un jugador para marcar tu voto."
        }
        if viewModel.isLastVoter {
            return "Voto listo. Al confirmar se revelará el veredicto."
        }
        let nextIndex = engine.currentVoterIndex + 1
        if engine.players.indices.contains(nextIndex) {
            return "Voto listo. Después, pasa el móvil a \(engine.players[nextIndex].name)."
        }
        return "Voto listo para confirmar."
    }

    private var bottomCTA: some View {
        VStack(spacing: 8) {
            if !engine.sharePlayIsHost {
                Text("Tu voto viaja al anfitrión de la llamada.")
                    .font(.tabletopLabel(12, weight: .semibold))
                    .foregroundStyle(TabletopTheme.goldText)
            } else {
                Text(helperText)
                    .font(.tabletopBody(13, weight: .medium))
                    .foregroundStyle(viewModel.hasSelection ? TabletopTheme.inkSoft : TabletopTheme.inkFaint)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .animation(.snappy(duration: 0.2), value: viewModel.hasSelection)
            }

            TabletopPrimaryButton(
                title: "Confirmar voto",
                systemImage: "checkmark.seal.fill",
                iconLeading: true,
                tint: TabletopTheme.crimson,
                isEnabled: viewModel.hasSelection
            ) {
                withAnimation(.snappy(duration: 0.35)) {
                    _ = viewModel.confirmVote()
                }
            }

            if engine.sharePlayIsHost {
                Button {
                    withAnimation(.snappy(duration: 0.35)) {
                        _ = engine.skipVotingToResult()
                    }
                } label: {
                    Text("Revelar sin votar")
                        .font(.tabletopLabel(12, weight: .semibold))
                        .foregroundStyle(TabletopTheme.inkSoft)
                        .frame(minHeight: 40)
                        .padding(.horizontal, 12)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("voting.skipToResult")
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
        .animation(.snappy(duration: 0.22), value: viewModel.selectionPulse)
    }
}

// MARK: - Classic candidate card

private struct VotePlayerCard: View {
    let candidate: VoteTarget
    let isSelected: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 10) {
                ZStack(alignment: .topTrailing) {
                    ZStack {
                        Circle()
                            .fill(AvatarTone.forName(candidate.title).background)
                            .frame(width: 74, height: 74)
                        AvatarView(name: candidate.title, size: 64, isActive: isSelected)
                    }
                    .frame(maxWidth: .infinity)

                    selectionMark
                        .offset(x: 4, y: -4)
                }
                .padding(.horizontal, 10)

                Text(candidate.title)
                    .font(.tabletopDisplay(19, weight: .bold))
                    .foregroundStyle(TabletopTheme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)
                    .multilineTextAlignment(.center)

                Text(isSelected ? "SELECCIONADO" : "JUGADOR")
                    .font(.tabletopLabel(9, weight: .bold))
                    .tracking(1.0)
                    .foregroundStyle(isSelected ? TabletopTheme.crimsonText : TabletopTheme.inkFaint)
            }
            .frame(maxWidth: .infinity, minHeight: 142)
            .padding(.horizontal, 10)
            .padding(.vertical, 14)
            .background {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(isSelected ? TabletopTheme.crimsonSoft : TabletopTheme.card)
                    .shadow(color: TabletopTheme.shadow.opacity(isSelected ? 0.08 : 0.13), radius: isSelected ? 6 : 10, x: 0, y: isSelected ? 3 : 6)
            }
            .overlay {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(isSelected ? TabletopTheme.crimson : TabletopTheme.border, lineWidth: isSelected ? 2.5 : 1.5)
            }
            .scaleEffect(isSelected ? 1.015 : 1)
            .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Votar a \(candidate.title)")
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    private var selectionMark: some View {
        ZStack {
            Circle()
                .fill(isSelected ? TabletopTheme.crimson : TabletopTheme.paperDeep)
                .frame(width: 26, height: 26)
            if isSelected {
                Image(systemName: "checkmark")
                    .font(.tabletopLabel(11, weight: .black))
                    .foregroundStyle(.white)
            } else {
                Circle()
                    .strokeBorder(TabletopTheme.ink.opacity(0.22), lineWidth: 1.5)
                    .frame(width: 22, height: 22)
            }
        }
    }
}

// MARK: - Couples candidate card

private struct VoteCoupleCard: View {
    let candidate: VoteTarget
    let isSelected: Bool
    let onTap: () -> Void

    private var names: [String] {
        if candidate.memberNames.count >= 2 { return Array(candidate.memberNames.prefix(2)) }
        return candidate.memberNames
    }

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                ZStack {
                    if names.count >= 2 {
                        AvatarView(name: names[0], size: 42, isActive: isSelected)
                            .offset(x: -10)
                            .overlay(Circle().strokeBorder(TabletopTheme.card, lineWidth: 2).offset(x: -10))
                        AvatarView(name: names[1], size: 42, isActive: isSelected)
                            .offset(x: 10)
                            .overlay(Circle().strokeBorder(TabletopTheme.card, lineWidth: 2).offset(x: 10))
                    } else {
                        AvatarView(name: candidate.title, size: 42, isActive: isSelected)
                    }
                }
                .frame(width: 66, height: 50)
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 4) {
                    Text(candidate.title)
                        .font(.tabletopDisplay(21, weight: .bold))
                        .foregroundStyle(TabletopTheme.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.68)
                    HStack(spacing: 5) {
                        Image(systemName: "heart.fill")
                            .font(.tabletopLabel(9, weight: .bold))
                        Text(isSelected ? "PAREJA SELECCIONADA" : "PAREJA · 2 JUGADORES")
                            .font(.tabletopLabel(10, weight: .bold))
                            .tracking(0.8)
                    }
                    .foregroundStyle(isSelected ? TabletopTheme.crimsonText : TabletopTheme.forestText)
                }

                Spacer(minLength: 6)

                ZStack {
                    Circle()
                        .fill(isSelected ? TabletopTheme.crimson : TabletopTheme.paperDeep)
                        .frame(width: 30, height: 30)
                    if isSelected {
                        Image(systemName: "checkmark")
                            .font(.tabletopLabel(12, weight: .black))
                            .foregroundStyle(.white)
                    } else {
                        Circle()
                            .strokeBorder(TabletopTheme.ink.opacity(0.22), lineWidth: 1.5)
                            .frame(width: 25, height: 25)
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 13)
            .frame(maxWidth: .infinity, minHeight: 86, alignment: .leading)
            .background {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(isSelected ? TabletopTheme.crimsonSoft : TabletopTheme.card)
                    .shadow(color: TabletopTheme.shadow.opacity(isSelected ? 0.08 : 0.13), radius: isSelected ? 6 : 11, x: 0, y: isSelected ? 3 : 7)
            }
            .overlay {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(isSelected ? TabletopTheme.crimson : TabletopTheme.border, lineWidth: isSelected ? 2.5 : 1.5)
            }
            .scaleEffect(isSelected ? 1.01 : 1)
            .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Votar a la pareja \(candidate.title)")
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}
