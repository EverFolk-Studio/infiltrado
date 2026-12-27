import SwiftUI

struct LobbyView: View {
    let engine: GameEngine
    @Environment(\.openURL) var openURL
    @State var viewModel: LobbyViewModel
    @State var showRulesSheet = false
    @State var showDeckEditor = false
    @State var deckPendingDeletion: WordDeck?

    init(
        engine: GameEngine,
        cloudKit: CloudKitDeckService? = nil,
        customDeckStore: CustomDeckStore? = nil,
        analytics: AnalyticsTracking? = nil
    ) {
        self.engine = engine
        _viewModel = State(
            initialValue: LobbyViewModel(
                engine: engine,
                cloudKit: cloudKit,
                customDeckStore: customDeckStore,
                analytics: analytics ?? NoOpAnalyticsTracker()
            )
        )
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
            engine.sharePlay.startObservingIfNeeded()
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
        .sheet(
            isPresented: Binding(
                get: { engine.sharePlay.shouldPresentSharingSheet },
                set: { engine.sharePlay.shouldPresentSharingSheet = $0 }
            )
        ) {
            SharePlaySharingSheet {
                engine.sharePlay.shouldPresentSharingSheet = false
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
