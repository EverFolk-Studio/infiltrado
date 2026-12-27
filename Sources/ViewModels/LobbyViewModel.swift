import Foundation
import Observation
import Infiltrado

@MainActor
@Observable
final class LobbyViewModel {
    let engine: GameEngine
    let cloudKit: CloudKitDeckService
    let customDeckStore: CustomDeckStore
    let analytics: AnalyticsTracking

    var selectedMode: GameMode
    var newPlayerName = ""
    var newPartnerA = ""
    var newPartnerB = ""
    private(set) var validationMessage: String?

    static let hiddenCommunityDeckIdsKey = "hiddenCommunityDeckIds"
    static let reportEmailAddress = "contact@everfolkstudio.es"

    private(set) var hiddenCommunityDeckIDs: Set<String>

    @ObservationIgnored private var didLoadCommunityDecks = false
    @ObservationIgnored private let userDefaults: UserDefaults
    /// Cache for `visibleDecks`; recomputed only when decks or hidden community IDs change.
    @ObservationIgnored private var visibleDecksCache: (source: [WordDeck], hidden: Set<String>, decks: [WordDeck])?
    /// Last fire-and-forget CloudKit mirror; exposed so tests can await the silent sync.
    @ObservationIgnored private(set) var pendingCloudSync: Task<Void, Never>?
    /// Last fire-and-forget CloudKit deletion; exposed so tests can await it.
    @ObservationIgnored private(set) var pendingCloudDelete: Task<Void, Never>?

    init(
        engine: GameEngine,
        cloudKit: CloudKitDeckService? = nil,
        customDeckStore: CustomDeckStore? = nil,
        analytics: AnalyticsTracking = NoOpAnalyticsTracker(),
        userDefaults: UserDefaults = .standard
    ) {
        self.engine = engine
        self.cloudKit = cloudKit ?? CloudKitDeckService()
        let store = customDeckStore ?? CustomDeckStore()
        self.customDeckStore = store
        self.analytics = analytics
        self.userDefaults = userDefaults
        let storedHidden = userDefaults.stringArray(forKey: Self.hiddenCommunityDeckIdsKey) ?? []
        self.hiddenCommunityDeckIDs = Set(storedHidden)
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

    /// Decks shown in the lobby: built-in, custom and community decks minus hidden community ones.
    /// Cached so repeated reads and body evaluations do not re-filter the whole list.
    var visibleDecks: [WordDeck] {
        let decks = engine.decks
        if let cache = visibleDecksCache,
           cache.source == decks,
           cache.hidden == hiddenCommunityDeckIDs {
            return cache.decks
        }
        let hidden = hiddenCommunityDeckIDs
        let filtered = decks.filter { deck in
            if Self.isCommunityDeck(deck) {
                return !hidden.contains(deck.id)
            }
            return true
        }
        visibleDecksCache = (decks, hidden, filtered)
        return filtered
    }

    static func isCommunityDeck(_ deck: WordDeck) -> Bool {
        !deck.isBuiltIn && !deck.isCustom
    }

    func reportURL(for deck: WordDeck) -> URL? {
        guard Self.isCommunityDeck(deck) else { return nil }
        var components = URLComponents()
        components.scheme = "mailto"
        components.path = Self.reportEmailAddress
        components.queryItems = [
            URLQueryItem(name: "subject", value: "Reportar mazo comunitario: \(deck.title)"),
            URLQueryItem(name: "body", value: "Mazo: \(deck.title)\nID: \(deck.id)\nMotivo: ")
        ]
        return components.url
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
        analytics.track(.customDeckCreated, metadata: ["deckTitle": deck.title, "deckID": deck.id])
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
        let service = cloudKit
        pendingCloudDelete = Task { _ = await service.deleteCustomDeck(id: id) }
    }

    /// Hides a community deck locally (persisted across launches) without deleting it remotely.
    func hideCommunityDeck(_ id: String) {
        guard let deck = engine.decks.first(where: { $0.id == id }),
              Self.isCommunityDeck(deck)
        else { return }
        hiddenCommunityDeckIDs.insert(id)
        userDefaults.set(hiddenCommunityDeckIDs.sorted(), forKey: Self.hiddenCommunityDeckIdsKey)
        if engine.selectedDeckID == id,
           let fallback = visibleDecks.first(where: \.isBuiltIn) ?? visibleDecks.first {
            engine.selectDeck(id: fallback.id)
        }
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
