import SwiftUI

struct LobbyView: View {
    let engine: GameEngine
    @Environment(\.openURL) private var openURL
    @State private var viewModel: LobbyViewModel
    @State private var showRulesSheet = false
    @State private var showDeckEditor = false
    @State private var deckPendingDeletion: WordDeck?

    init(engine: GameEngine) {
        self.engine = engine
        _viewModel = State(initialValue: LobbyViewModel(engine: engine))
        let arguments = ProcessInfo.processInfo.arguments
        _showRulesSheet = State(initialValue: arguments.contains("-uiPreviewRules"))
        _showDeckEditor = State(initialValue: arguments.contains("-uiPreviewNewDeck"))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                masthead
                connectionSection
                modeSection
                deckSection
                rosterSection
                Color.clear.frame(height: 4)
            }
            .padding(.horizontal, 20)
            .padding(.top, 10)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            bottomCTA
        }
        .task {
            await viewModel.loadCommunityDecksIfNeeded()
        }
        .onChange(of: engine.mode) { _, _ in
            viewModel.syncModeFromEngine()
        }
        .sensoryFeedback(.selection, trigger: engine.mode)
        .sensoryFeedback(.selection, trigger: engine.connectionMode)
        .sheet(isPresented: $showRulesSheet) {
            RulesAndPrivacySheet(customDeckStore: viewModel.customDeckStore, engine: engine)
        }
        .sheet(isPresented: $showDeckEditor) {
            CustomDeckEditorSheet { deck in
                viewModel.addCustomDeck(deck)
            }
        }
        .confirmationDialog(
            "¿Eliminar mazo?",
            isPresented: Binding(
                get: { deckPendingDeletion != nil },
                set: { if !$0 { deckPendingDeletion = nil } }
            ),
            titleVisibility: .visible,
            presenting: deckPendingDeletion
        ) { deck in
            Button("Eliminar «\(deck.title)»", role: .destructive) {
                withAnimation(.snappy(duration: 0.3)) {
                    viewModel.deleteCustomDeck(deck.id)
                }
                deckPendingDeletion = nil
            }
            Button("Cancelar", role: .cancel) {
                deckPendingDeletion = nil
            }
        } message: { _ in
            Text("Se borrará este mazo de tu dispositivo. Los mazos incluidos no se modifican.")
        }
    }

    // MARK: Masthead

    private var masthead: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 8) {
                EyebrowLabel(text: "Juego de deducción · Mesa táctil", color: TabletopTheme.crimsonText)
                Spacer(minLength: 8)
                Button {
                    showRulesSheet = true
                } label: {
                    Image(systemName: "questionmark")
                        .font(.tabletopBody(17, weight: .black))
                        .foregroundStyle(TabletopTheme.crimsonText)
                        .frame(width: 44, height: 44)
                        .background(Circle().fill(TabletopTheme.card.opacity(0.85)))
                        .overlay(Circle().strokeBorder(TabletopTheme.border, lineWidth: 1.5))
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Reglas y privacidad")
                .accessibilityHint("Abre la guía de modos, voz en vivo, modo local y privacidad.")
                .accessibilityIdentifier("lobby.rulesButton")
            }

            HStack(alignment: .center, spacing: 12) {
                Text("Infiltrado")
                    .font(.tabletopDisplay(46, weight: .black))
                    .tracking(-0.8)
                    .foregroundStyle(TabletopTheme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Spacer(minLength: 8)
                WaxSealMark(size: 62)
            }

            Text("Todos conocen la palabra. Todos menos uno.")
                .font(.tabletopBody(16, weight: .medium))
                .foregroundStyle(TabletopTheme.inkSoft)
                .fixedSize(horizontal: false, vertical: true)

            EditorialRule()
        }
    }

    // MARK: Connection

    private var connectionBinding: Binding<ConnectionMode> {
        Binding(
            get: { engine.connectionMode },
            set: { viewModel.selectConnection($0) }
        )
    }

    private var connectionSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(eyebrow: "Conexión", title: "Cómo se juega esta mesa")

            TabletopSegmentedControl(
                options: ConnectionMode.allCases,
                selection: connectionBinding,
                title: { $0.title },
                icon: { $0.iconName }
            )

            if engine.connectionMode == .sharePlay {
                SharePlayStatusCard(
                    status: viewModel.sharePlayStatus,
                    isHost: viewModel.sharePlayIsHost,
                    onActivate: {
                        Task { await viewModel.activateSharePlay() }
                    },
                    onDisconnect: {
                        viewModel.selectConnection(.local)
                    }
                )
                .transition(.opacity.combined(with: .move(edge: .top)))
            } else {
                Text("Pasa el móvil en cada turno. La voz y la votación se resuelven en persona.")
                    .font(.tabletopBody(13))
                    .foregroundStyle(TabletopTheme.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if engine.sharePlay.isConnected, !engine.sharePlayIsHost {
                HStack(spacing: 8) {
                    Image(systemName: "lock.fill")
                        .font(.tabletopLabel(11, weight: .bold))
                    Text("Solo el anfitrión cambia la mesa. Tú revelarás tu carta y votarás en tu turno.")
                        .font(.tabletopBody(12, weight: .medium))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(TabletopTheme.goldText)
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(TabletopTheme.goldSoft))
            }
        }
        .animation(.snappy(duration: 0.3), value: engine.connectionMode)
        .animation(.snappy(duration: 0.3), value: viewModel.sharePlayStatus)
    }

    // MARK: Mode carousel

    private var modeBinding: Binding<GameMode> {
        Binding(
            get: { viewModel.selectedMode },
            set: { viewModel.selectMode($0) }
        )
    }

    private var modeSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            SectionHeader(eyebrow: "Modo de juego", title: "Elige cómo se infiltra la mesa")

            TabView(selection: modeBinding) {
                ForEach(GameMode.allCases) { mode in
                    ModeCard(mode: mode, isSelected: viewModel.selectedMode == mode)
                        .padding(.horizontal, 2)
                        .padding(.bottom, 12)
                        .tag(mode)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .frame(height: 206)

            HStack(spacing: 8) {
                ForEach(GameMode.allCases) { mode in
                    let isSelected = viewModel.selectedMode == mode
                    Button {
                        withAnimation(.snappy(duration: 0.3)) {
                            viewModel.selectMode(mode)
                        }
                    } label: {
                        Capsule(style: .continuous)
                            .fill(isSelected ? TabletopTheme.crimson : TabletopTheme.ink.opacity(0.18))
                            .frame(width: isSelected ? 30 : 10, height: 6)
                            .frame(minWidth: 28, minHeight: 32)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(mode.title)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
                Spacer()
                Text("Desliza la tarjeta para cambiar de modo")
                    .font(.tabletopLabel(11, weight: .medium))
                    .foregroundStyle(TabletopTheme.inkFaint)
            }
        }
        .disabled(!viewModel.canEditTable)
    }

    // MARK: Decks

    private var deckSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(eyebrow: "Mazo de palabras", title: "Elige el terreno", trailing: "\(viewModel.visibleDecks.count) mazos")

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 12) {
                    ForEach(viewModel.visibleDecks) { deck in
                        let isCommunity = LobbyViewModel.isCommunityDeck(deck)
                        DeckCard(
                            deck: deck,
                            isSelected: deck.id == engine.selectedDeckID,
                            onTap: { viewModel.selectDeck(deck.id) },
                            onDelete: deck.isCustom ? { deckPendingDeletion = deck } : nil,
                            onHide: isCommunity ? {
                                withAnimation(.snappy(duration: 0.25)) {
                                    viewModel.hideCommunityDeck(deck.id)
                                }
                            } : nil,
                            onReport: isCommunity ? {
                                if let url = viewModel.reportURL(for: deck) {
                                    openURL(url)
                                }
                            } : nil
                        )
                    }

                    NewDeckCard {
                        showDeckEditor = true
                    }
                }
                .padding(.horizontal, 2)
                .padding(.top, 2)
                .padding(.bottom, 12)
            }
            .scrollClipDisabled()

            cloudDecksStatus
        }
        .disabled(!viewModel.canEditTable)
    }

    @ViewBuilder
    private var cloudDecksStatus: some View {
        let state = viewModel.communityDecksState
        HStack(alignment: .top, spacing: 7) {
            switch state {
            case .idle, .loading:
                ProgressView()
                    .controlSize(.mini)
                    .tint(TabletopTheme.inkFaint)
                Text("Buscando mazos de la comunidad en iCloud…")
            case .loaded(let count):
                Image(systemName: "icloud.fill")
                    .font(.tabletopLabel(11, weight: .bold))
                Text(count > 0
                     ? "\(count) \(count == 1 ? "mazo añadido" : "mazos añadidos") desde iCloud. Los incluidos siguen disponibles sin conexión."
                     : "Sin mazos nuevos en la comunidad. Los mazos incluidos funcionan sin conexión.")
            case .unavailable(let message):
                Image(systemName: "icloud.slash.fill")
                    .font(.tabletopLabel(11, weight: .bold))
                Text(message)
            }
        }
        .font(.tabletopLabel(11, weight: .medium))
        .foregroundStyle(TabletopTheme.inkFaint)
        .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: Roster

    @ViewBuilder
    private var rosterSection: some View {
        switch viewModel.selectedMode {
        case .classic:
            classicRosterSection
        case .couples:
            couplesRosterSection
        }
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

    private var bottomCTA: some View {
        VStack(spacing: 8) {
            if !viewModel.sharePlayIsHost {
                Text("El anfitrión repartirá las cartas en la llamada.")
                    .font(.tabletopLabel(12, weight: .semibold))
                    .foregroundStyle(TabletopTheme.goldText)
            } else if let message = viewModel.displayedValidationMessage {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Image(systemName: "exclamationmark.circle.fill")
                        .font(.tabletopLabel(12, weight: .bold))
                    Text(message)
                        .font(.tabletopBody(13, weight: .medium))
                        .multilineTextAlignment(.center)
                }
                .foregroundStyle(TabletopTheme.crimsonText)
                .transition(.opacity)
            }

            TabletopPrimaryButton(
                title: "Repartir cartas",
                systemImage: "rectangle.portrait.and.arrow.forward.fill",
                isEnabled: viewModel.canStart && viewModel.canEditTable
            ) {
                withAnimation(.snappy(duration: 0.3)) {
                    viewModel.startRound()
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 14)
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
        .animation(.snappy(duration: 0.25), value: viewModel.displayedValidationMessage)
    }
}

// MARK: - Mode card

private struct ModeCard: View {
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

private struct SharePlayStatusCard: View {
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

private struct DeckCard: View {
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

private struct NewDeckCard: View {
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

private struct PlayerRosterRow: View {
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

private struct CoupleRosterRow: View {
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
