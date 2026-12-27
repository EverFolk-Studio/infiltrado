import Foundation
import Observation

@MainActor
@Observable
final class LobbyViewModel {
    let engine: GameEngine
    let cloudKit: CloudKitDeckService
    let customDeckStore: CustomDeckStore

    var selectedMode: GameMode
    var newPlayerName = ""
    var newPartnerA = ""
    var newPartnerB = ""
    private(set) var validationMessage: String?

    @ObservationIgnored private var didLoadCommunityDecks = false
    /// Last fire-and-forget CloudKit mirror; exposed so tests can await the silent sync.
    @ObservationIgnored private(set) var pendingCloudSync: Task<Void, Never>?

    init(
        engine: GameEngine,
        cloudKit: CloudKitDeckService? = nil,
        customDeckStore: CustomDeckStore? = nil
    ) {
        self.engine = engine
        self.cloudKit = cloudKit ?? CloudKitDeckService()
        let store = customDeckStore ?? CustomDeckStore()
        self.customDeckStore = store
        self.selectedMode = engine.mode
        engine.mergeCommunityDecks(store.decks)
    }

    // MARK: Derived state

    var canEditTable: Bool {
        engine.sharePlayIsHost
    }

    var canStart: Bool {
        engine.canStartRound
    }

    var displayedValidationMessage: String? {
        validationMessage ?? engine.rosterValidationMessage
    }

    var canAddPlayer: Bool {
        engine.players.count < GameEngine.maxClassicPlayers
    }

    var canAddCouple: Bool {
        engine.couples.count < GameEngine.maxCouples
    }

    var communityDecksState: CloudKitDeckService.LoadState {
        cloudKit.state
    }

    var sharePlayStatus: SharePlayService.Status {
        engine.sharePlay.status
    }

    var sharePlayIsHost: Bool {
        engine.sharePlayIsHost
    }

    var hasAccumulatedScores: Bool {
        engine.hasAccumulatedScores
    }

    // MARK: Lobby actions

    func selectMode(_ mode: GameMode) {
        guard canEditTable else { return }
        selectedMode = mode
        validationMessage = nil
        engine.setMode(mode)
    }

    func syncModeFromEngine() {
        if selectedMode != engine.mode {
            selectedMode = engine.mode
        }
    }

    func selectConnection(_ mode: ConnectionMode) {
        validationMessage = nil
        engine.setConnectionMode(mode)
    }

    func selectDeck(_ id: String) {
        guard canEditTable else { return }
        validationMessage = nil
        engine.selectDeck(id: id)
        guard engine.sharePlay.isConnected,
              let deck = engine.decks.first(where: { $0.id == id })
        else { return }
        broadcastDeck(deck)
    }

    func selectImpostorCount(_ count: Int) {
        guard canEditTable else { return }
        engine.setImpostorCount(count)
    }

    func selectImpostorClueMode(_ mode: ImpostorClueMode) {
        guard canEditTable else { return }
        validationMessage = nil
        engine.setImpostorClueMode(mode)
    }

    /// Stores the custom deck on-device, adds it to the table, mirrors it to iCloud and
    /// broadcasts it to the SharePlay room so every participant receives it automatically.
    @discardableResult
    func addCustomDeck(_ deck: WordDeck) -> Bool {
        guard engine.addCustomDeck(deck) else { return false }
        _ = customDeckStore.add(deck)
        validationMessage = nil
        let service = cloudKit
        pendingCloudSync = Task { _ = await service.saveCustomDeck(deck) }
        if engine.sharePlay.isConnected {
            broadcastDeck(deck)
        }
        return true
    }

    /// Backwards-compatible alias for `addCustomDeck(_:)`.
    @discardableResult
    func saveCustomDeck(_ deck: WordDeck) -> Bool {
        addCustomDeck(deck)
    }

    private func broadcastDeck(_ deck: WordDeck) {
        let sharePlay = engine.sharePlay
        Task { await sharePlay.broadcastDeck(deck) }
    }

    func deleteCustomDeck(_ id: String) {
        guard canEditTable, engine.removeCustomDeck(id: id) else { return }
        _ = customDeckStore.remove(id: id)
        validationMessage = nil
    }

    func resetScores() {
        guard canEditTable else { return }
        _ = engine.resetScores()
        validationMessage = nil
    }

    func addPlayer() {
        guard canEditTable else { return }
        if engine.addPlayer(named: newPlayerName) {
            newPlayerName = ""
            validationMessage = nil
        } else {
            validationMessage = engine.validationMessage
        }
    }

    func removePlayer(_ id: UUID) {
        guard canEditTable else { return }
        _ = engine.removePlayer(id: id)
        validationMessage = nil
    }

    func addCouple() {
        guard canEditTable else { return }
        if engine.addCouple(playerA: newPartnerA, playerB: newPartnerB) {
            newPartnerA = ""
            newPartnerB = ""
            validationMessage = nil
        } else {
            validationMessage = engine.validationMessage
        }
    }

    func removeCouple(_ id: UUID) {
        guard canEditTable else { return }
        _ = engine.removeCouple(id: id)
        validationMessage = nil
    }

    func resetSampleTable() {
        guard canEditTable else { return }
        engine.resetRosterToSample()
        selectedMode = engine.mode
        newPlayerName = ""
        newPartnerA = ""
        newPartnerB = ""
        validationMessage = nil
    }

    func startRound() {
        validationMessage = nil
        if !engine.startRound() {
            validationMessage = engine.validationMessage ?? engine.rosterValidationMessage ?? "No se pudo repartir las cartas."
        }
    }

    // MARK: SharePlay

    func activateSharePlay() async {
        guard canEditTable else { return }
        validationMessage = nil
        await engine.activateSharePlay()
    }

    // MARK: CloudKit community decks

    func loadCommunityDecksIfNeeded() async {
        guard !didLoadCommunityDecks else { return }
        didLoadCommunityDecks = true
        let decks = await cloudKit.fetchCommunityDecks()
        engine.mergeCommunityDecks(decks)
    }
}
