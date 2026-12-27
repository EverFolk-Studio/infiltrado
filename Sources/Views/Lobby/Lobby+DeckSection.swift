import SwiftUI

extension LobbyView {
    // MARK: Decks

    var deckSection: some View {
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
}
