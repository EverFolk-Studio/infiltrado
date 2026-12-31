import SwiftUI

extension LobbyView {

    @ViewBuilder
    var rosterSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            votingToggleCard

            switch viewModel.selectedMode {
            case .classic:
                classicRosterSection
            case .couples:
                couplesRosterSection
            }
        }
    }

    private var votingToggleBinding: Binding<Bool> {
        Binding(
            get: { engine.isVotingEnabled },
            set: { engine.setVotingEnabled($0) }
        )
    }

    private var votingToggleCard: some View {
        Toggle(isOn: votingToggleBinding) {
            VStack(alignment: .leading, spacing: 3) {
                Text("Votación en la app")
                    .font(.tabletopBody(15, weight: .semibold))
                    .foregroundStyle(TabletopTheme.ink)
                Text(engine.isVotingEnabled
                     ? "Cada jugador vota en secreto desde el móvil."
                     : "Sin votación: al acabar las pistas se revela directo.")
                    .font(.tabletopBody(12))
                    .foregroundStyle(TabletopTheme.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .tint(TabletopTheme.crimson)
        .disabled(!viewModel.canEditTable)
        .tactileCard(padding: 16, cornerRadius: 18, elevation: 0.7)
        .accessibilityIdentifier("lobby.votingToggle")
    }

    private var impostorBinding: Binding<Int> {
        Binding(
            get: { engine.effectiveImpostorCount },
            set: { viewModel.selectImpostorCount($0) }
        )
    }

    private var classicRosterSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(eyebrow: "Jugadores", title: "La mesa", trailing: "\(engine.players.count)/\(GameEngine.maxClassicPlayers)")

            impostorConfigCard

            VStack(spacing: 0) {
                ForEach(Array(engine.players.enumerated()), id: \.element.id) { index, player in
                    PlayerRosterRow(
                        player: player,
                        subtitle: player.score > 0 ? "\(player.score) puntos en la sesión" : "En la mesa",
                        canRemove: viewModel.canEditTable,
                        onRemove: { viewModel.removePlayer(player.id) }
                    )
                    if index < engine.players.count - 1 {
                        Rectangle()
                            .fill(TabletopTheme.hairline)
                            .frame(height: 1)
                            .padding(.leading, 58)
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 4)
            .background {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(TabletopTheme.card)
                    .shadow(color: TabletopTheme.shadow.opacity(0.12), radius: 12, x: 0, y: 7)
            }
            .overlay {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(TabletopTheme.border, lineWidth: 1.5)
            }

            addPlayerField

            rosterFooterActions
        }
        .disabled(!viewModel.canEditTable)
    }

    private var clueModeBinding: Binding<ImpostorClueMode> {
        Binding(
            get: { engine.impostorClueMode },
            set: { viewModel.selectImpostorClueMode($0) }
        )
    }

    private var clueModePicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            EyebrowLabel(text: "Pista del infiltrado")
            TabletopSegmentedControl(
                options: ImpostorClueMode.allCases,
                selection: clueModeBinding,
                title: { $0.title },
                icon: { $0.iconName }
            )
            .accessibilityIdentifier("lobby.clueMode")
            Text(engine.impostorClueMode.detail)
                .font(.tabletopLabel(11, weight: .medium))
                .foregroundStyle(TabletopTheme.inkFaint)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("lobby.clueMode.detail")
        }
        .padding(.top, 2)
    }

    private var impostorConfigCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Infiltrados")
                        .font(.tabletopBody(16, weight: .bold))
                        .foregroundStyle(TabletopTheme.ink)
                    Text(engine.impostorClueMode == .blind
                         ? "Juegan sin palabra y deben improvisar."
                         : "Reciben una palabra parecida y deben disimular.")
                        .font(.tabletopBody(13))
                        .foregroundStyle(TabletopTheme.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 6)
                Text("\(engine.effectiveImpostorCount)")
                    .font(.tabletopDisplay(30, weight: .black))
                    .foregroundStyle(TabletopTheme.crimsonText)
                    .contentTransition(.numericText())
            }

            HStack(spacing: 8) {
                ForEach([1, 2], id: \.self) { count in
                    let isSelected = engine.effectiveImpostorCount == count
                    let isAvailable = count <= engine.maxImpostors
                    Button {
                        withAnimation(.snappy(duration: 0.25)) {
                            viewModel.selectImpostorCount(count)
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: count == 1 ? "person.fill" : "person.2.fill")
                                .font(.tabletopLabel(11, weight: .bold))
                            Text(count == 1 ? "1 infiltrado" : "2 infiltrados")
                                .font(.tabletopLabel(13, weight: .semibold))
                        }
                        .foregroundStyle(isSelected ? Color.white : TabletopTheme.ink)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background {
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(isSelected ? TabletopTheme.crimson : TabletopTheme.paperDeep)
                        }
                        .overlay {
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(isSelected ? Color.clear : TabletopTheme.border, lineWidth: 1.5)
                        }
                    }
                    .buttonStyle(.plain)
                    .disabled(!isAvailable)
                    .opacity(isAvailable ? 1 : 0.4)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }

            if engine.maxImpostors < 2 {
                Text("Con menos de 5 jugadores solo puede haber 1 infiltrado.")
                    .font(.tabletopLabel(11, weight: .medium))
                    .foregroundStyle(TabletopTheme.inkFaint)
            }

            Rectangle()
                .fill(TabletopTheme.hairline)
                .frame(height: 1)

            clueModePicker
        }
        .tactileCard(padding: 16, cornerRadius: 18, elevation: 0.7)
        .animation(.snappy(duration: 0.25), value: engine.impostorClueMode)
    }

    private var addPlayerField: some View {
        HStack(spacing: 8) {
            Image(systemName: "person.badge.plus")
                .font(.tabletopBody(16, weight: .semibold))
                .foregroundStyle(TabletopTheme.inkFaint)
                .padding(.leading, 10)

            TextField("Añadir jugador", text: $viewModel.newPlayerName)
                .font(.tabletopBody(16))
                .foregroundStyle(TabletopTheme.ink)
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .onSubmit { viewModel.addPlayer() }

            Button {
                viewModel.addPlayer()
            } label: {
                Image(systemName: "plus")
                    .font(.tabletopBody(17, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(viewModel.canAddPlayer ? TabletopTheme.crimson : TabletopTheme.inkFaint))
                    .frame(width: 50, height: 50)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!viewModel.canAddPlayer)
            .accessibilityLabel("Añadir jugador")
        }
        .background {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(TabletopTheme.card)
        }
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(TabletopTheme.border, lineWidth: 1.5)
        }
    }

    private var couplesRosterSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(eyebrow: "Parejas", title: "La mesa", trailing: "\(engine.couples.count)/\(GameEngine.maxCouples)")

            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "heart.fill")
                    .font(.tabletopLabel(12, weight: .bold))
                    .foregroundStyle(TabletopTheme.forestText)
                    .padding(.top, 2)
                Text(engine.impostorClueMode == .blind
                     ? "Una pareja entera será la infiltrada. Esta ronda juega a ciegas: no recibe palabra y debe improvisar escuchando a los demás."
                     : "Una pareja entera será la infiltrada. Ambos reciben la misma palabra falsa y sabrán que su pareja también lo es.")
                    .font(.tabletopBody(13, weight: .medium))
                    .foregroundStyle(TabletopTheme.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .tactileCard(padding: 14, cornerRadius: 16, fill: TabletopTheme.forestSoft, borderColor: TabletopTheme.forest.opacity(0.25), elevation: 0.4)

            clueModePicker
                .tactileCard(padding: 14, cornerRadius: 18, elevation: 0.55)
                .animation(.snappy(duration: 0.25), value: engine.impostorClueMode)

            VStack(spacing: 10) {
                ForEach(engine.couples) { couple in
                    CoupleRosterRow(
                        couple: couple,
                        playerA: engine.player(with: couple.playerAId),
                        playerB: engine.player(with: couple.playerBId),
                        canRemove: viewModel.canEditTable,
                        onRemove: { viewModel.removeCouple(couple.id) }
                    )
                }
            }

            addCoupleField

            rosterFooterActions
        }
        .disabled(!viewModel.canEditTable)
    }

    private var addCoupleField: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                coupleNameField("Persona A", text: $viewModel.newPartnerA, submit: false)
                coupleNameField("Persona B", text: $viewModel.newPartnerB, submit: true)

                Button {
                    viewModel.addCouple()
                } label: {
                    Image(systemName: "plus")
                        .font(.tabletopBody(17, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 46, height: 46)
                        .background(Circle().fill(viewModel.canAddCouple ? TabletopTheme.forest : TabletopTheme.inkFaint))
                        .frame(width: 50, height: 50)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!viewModel.canAddCouple)
                .accessibilityLabel("Añadir pareja")
            }

            HStack(spacing: 6) {
                Image(systemName: "heart.fill")
                    .font(.tabletopLabel(9, weight: .bold))
                Text("Se guardarán como una pareja: Nombre A & Nombre B.")
                    .font(.tabletopLabel(11, weight: .medium))
            }
            .foregroundStyle(TabletopTheme.inkFaint)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(10)
        .background {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(TabletopTheme.card)
        }
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(TabletopTheme.border, lineWidth: 1.5)
        }
    }

    private func coupleNameField(_ prompt: String, text: Binding<String>, submit: Bool) -> some View {
        TextField(prompt, text: text)
            .font(.tabletopBody(15))
            .foregroundStyle(TabletopTheme.ink)
            .textInputAutocapitalization(.words)
            .autocorrectionDisabled()
            .submitLabel(submit ? .done : .next)
            .onSubmit {
                if submit { viewModel.addCouple() }
            }
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity, minHeight: 46)
            .background {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(TabletopTheme.paperDeep)
            }
    }

    private var rosterFooterActions: some View {
        VStack(spacing: 0) {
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
                .accessibilityLabel("Reiniciar marcador de la sesión")
                .accessibilityHint("Pone a cero los puntos de todos los jugadores sin cambiar la mesa.")
                .accessibilityIdentifier("lobby.resetScores")
                .transition(.opacity)
            }

            Button {
                withAnimation(.snappy(duration: 0.3)) {
                    viewModel.resetSampleTable()
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.tabletopLabel(11, weight: .bold))
                    Text("Restaurar mesa de ejemplo")
                        .font(.tabletopLabel(12, weight: .semibold))
                }
                .foregroundStyle(TabletopTheme.inkFaint)
                .frame(minHeight: 44)
                .padding(.horizontal, 8)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!viewModel.canEditTable)
        }
        .frame(maxWidth: .infinity)
        .animation(.snappy(duration: 0.25), value: viewModel.hasAccumulatedScores)
    }

    // MARK: Bottom CTA
}
