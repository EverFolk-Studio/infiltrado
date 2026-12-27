import Foundation
import Observation
import Infiltrado

/// Single source of truth for the table: roster, couples, decks, round assignments, turn order,
/// timer, secret votes, scoreboard and optional host-authoritative SharePlay sync.
@MainActor
@Observable
final class GameEngine {
    static let minClassicPlayers = 3
    static let maxClassicPlayers = 12
    static let minCouples = 2
    static let maxCouples = 6
    static let pointsForWin = 2
    static let nameMaxLength = 18

    // MARK: - Analytics

    /// Optional analytics tracker. Defaults to no‑op if nil, preserving `NSPrivacyTracking: false`.
    @ObservationIgnored let analytics: AnalyticsTracking

    // MARK: - Custom deck store

    /// Optional custom deck store for erasing all user data. Defaults to no‑op if nil.
    @ObservationIgnored let customDeckStore: CustomDeckStore?

    // MARK: Roster & configuration

    private(set) var players: [Player]
    private(set) var couples: [CouplePair]
    private(set) var mode: GameMode
    private(set) var connectionMode: ConnectionMode = .local
    var impostorCount: Int = 1
    var impostorClueMode: ImpostorClueMode = .similarWord
    private(set) var decks: [WordDeck]
    private(set) var selectedDeckID: String
    private(set) var validationMessage: String?
    /// Pairs already dealt from the current deck. Resets only once every pair has been played.
    private(set) var usedPairIds: Set<UUID> = []

    // MARK: Round state

    private(set) var phase: GamePhase = .lobby
    private(set) var assignments: [RoleAssignment] = []
    private(set) var currentRevealIndex = 0
    private(set) var currentSpeakerIndex = 0
    private(set) var votes: [Vote] = []
    private(set) var currentVoterIndex = 0
    private(set) var roundOutcome: RoundOutcome?
    private(set) var roundNumber = 0
    private(set) var roundWordPair: WordPair?

    // MARK: Turn timer

    var isTimerEnabled = true
    private(set) var turnDurationSeconds = 45
    private(set) var turnTimeRemaining = 45
    @ObservationIgnored private var timerTask: Task<Void, Never>?

    // MARK: SharePlay

    @ObservationIgnored let sharePlay: SharePlayService
    @ObservationIgnored let cloudKit: CloudKitDeckService

    @ObservationIgnored private var lastWordPairID: UUID?
    @ObservationIgnored private var revision = 0
    @ObservationIgnored private var pendingSelectedDeckID: String?

    // MARK: Init

    init(
        sharePlay: SharePlayService? = nil,
        cloudKit: CloudKitDeckService? = nil,
        decks: [WordDeck] = WordDeck.builtInDecks,
        turnDurationSeconds: Int = 45,
        analytics: AnalyticsTracking = NoOpAnalyticsTracker(),
        customDeckStore: CustomDeckStore? = nil
    ) {
        let service = sharePlay ?? SharePlayService()
        self.sharePlay = service
        self.cloudKit = cloudKit ?? CloudKitDeckService()
        let availableDecks = decks.isEmpty ? WordDeck.builtInDecks : decks
        self.decks = availableDecks
        self.selectedDeckID = availableDecks[0].id

        let roster = SampleTable.makeRoster()
        self.players = roster.players
        self.couples = roster.couples
        self.mode = .classic
        let resolvedTurnDuration = max(turnDurationSeconds, 1)
        self.turnDurationSeconds = resolvedTurnDuration
        self.turnTimeRemaining = resolvedTurnDuration
        self.analytics = analytics
        self.customDeckStore = customDeckStore

        service.onMessage = { [weak self] message, participantId in
            self?.handleSharePlayMessage(message, from: participantId)
        }
        service.onSessionReady = { [weak self] in
            self?.handleSharePlaySessionReady()
        }
    }

    // MARK: Derived state

    var selectedDeck: WordDeck {
        decks.first(where: { $0.id == selectedDeckID }) ?? decks[0]
    }

    var hasAccumulatedScores: Bool {
        players.contains { $0.score > 0 }
    }

    var canStartRound: Bool {
        (phase == .lobby || phase == .result) && rosterValidationMessage == nil && !selectedDeck.pairs.isEmpty
    }

    var rosterValidationMessage: String? {
        switch mode {
        case .classic:
            if players.count < Self.minClassicPlayers {
                return "Añade al menos \(Self.minClassicPlayers) jugadores para repartir."
            }
            if players.count > Self.maxClassicPlayers {
                return "Máximo \(Self.maxClassicPlayers) jugadores en Clásico."
            }
        case .couples:
            if couples.count < Self.minCouples {
                return "Añade al menos \(Self.minCouples) parejas para jugar."
            }
            if couples.count > Self.maxCouples {
                return "Máximo \(Self.maxCouples) parejas en Pareja Infiltrada."
            }
            if !couplesAreValid {
                return "Empareja a todos los jugadores antes de repartir."
            }
        }
        return nil
    }

    var maxImpostors: Int {
        guard mode == .classic else { return 1 }
        return players.count >= 5 ? 2 : 1
    }

    var effectiveImpostorCount: Int {
        guard mode == .classic else { return 1 }
        return min(max(impostorCount, 1), maxImpostors)
    }

    var couplesAreValid: Bool {
        guard !couples.isEmpty else { return false }
        var seenCoupleIds = Set<UUID>()
        var seenPlayerIds = Set<UUID>()
        for couple in couples {
            guard seenCoupleIds.insert(couple.id).inserted else { return false }
            guard couple.playerAId != couple.playerBId else { return false }
            guard let a = player(with: couple.playerAId),
                  let b = player(with: couple.playerBId),
                  a.coupleId == couple.id,
                  b.coupleId == couple.id
            else { return false }
            guard seenPlayerIds.insert(a.id).inserted, seenPlayerIds.insert(b.id).inserted else { return false }
        }
        return seenPlayerIds.count == players.count && players.allSatisfy { $0.coupleId != nil }
    }

    var currentRevealAssignment: RoleAssignment? {
        assignments[safe: currentRevealIndex]
    }

    var currentSpeakerAssignment: RoleAssignment? {
        assignments[safe: currentSpeakerIndex]
    }

    var currentSpeaker: Player? {
        guard let id = currentSpeakerAssignment?.playerId else { return nil }
        return player(with: id)
    }

    var nextSpeaker: Player? {
        guard let id = assignments[safe: currentSpeakerIndex + 1]?.playerId else { return nil }
        return player(with: id)
    }

    var isLastReveal: Bool {
        !assignments.isEmpty && currentRevealIndex >= assignments.count - 1
    }

    var isLastSpeaker: Bool {
        !assignments.isEmpty && currentSpeakerIndex >= assignments.count - 1
    }

    var currentVoter: Player? {
        players[safe: currentVoterIndex]
    }

    var isLastVoter: Bool {
        !players.isEmpty && currentVoterIndex >= players.count - 1
    }

    var currentVoteTargets: [VoteTarget] {
        validVoteTargets(for: currentVoter)
    }

    /// Players in the round's shuffled reveal/speaking order.
    var roundPlayers: [Player] {
        assignments.compactMap { player(with: $0.playerId) }
    }

    var sharePlayIsHost: Bool {
        !sharePlay.isConnected || sharePlay.isHost
    }

    // MARK: Lookup

    func player(with id: UUID) -> Player? {
        players.first(where: { $0.id == id })
    }

    func couple(with id: UUID) -> CouplePair? {
        couples.first(where: { $0.id == id })
    }

    func couple(forPlayer id: UUID) -> CouplePair? {
        couples.first(where: { $0.contains(id) })
    }

    func assignment(for playerId: UUID) -> RoleAssignment? {
        assignments.first(where: { $0.playerId == playerId })
    }

    func partner(of player: Player) -> Player? {
        guard let couple = couple(forPlayer: player.id), let partnerId = couple.partnerId(of: player.id) else {
            return nil
        }
        return self.player(with: partnerId)
    }

    // MARK: Lobby configuration

    func setMode(_ newMode: GameMode) {
        guard phase == .lobby, newMode != mode else { return }
        if newMode == .couples {
            pruneUnpairedPlayers()
        }
        mode = newMode
        clampImpostorCount()
        validationMessage = nil
    }

    func setConnectionMode(_ newMode: ConnectionMode) {
        guard phase == .lobby, newMode != connectionMode else { return }
        if newMode == .local {
            sharePlay.disconnect()
        }
        connectionMode = newMode
        validationMessage = nil
    }

    func setImpostorCount(_ count: Int) {
        guard phase == .lobby, mode == .classic else { return }
        impostorCount = min(max(count, 1), maxImpostors)
    }

    func selectDeck(id: String) {
        guard phase == .lobby, decks.contains(where: { $0.id == id }) else { return }
        if selectedDeckID != id {
            usedPairIds.removeAll()
            lastWordPairID = nil
            selectedDeckID = id
        }
        validationMessage = nil
        publishSnapshotIfHost()
    }

    func setImpostorClueMode(_ newMode: ImpostorClueMode) {
        guard phase == .lobby else { return }
        if forwardToHost(.setImpostorClueMode(newMode)) { return }
        guard newMode != impostorClueMode else { return }
        impostorClueMode = newMode
        validationMessage = nil
        publishSnapshotIfHost()
    }

    /// Adds (or updates) a user-created deck and makes it the active deck.
    @discardableResult
    func addCustomDeck(_ deck: WordDeck) -> Bool {
        guard phase == .lobby,
              deck.isCustom,
              !deck.title.isEmpty,
              deck.pairs.count >= CustomDeckDraft.minimumPairs
        else {
            return false
        }
        if let index = decks.firstIndex(where: { $0.id == deck.id }) {
            decks[index] = deck
        } else {
            decks.append(deck)
        }
        if selectedDeckID != deck.id {
            selectedDeckID = deck.id
            usedPairIds.removeAll()
            lastWordPairID = nil
        }
        validationMessage = nil
        publishSnapshotIfHost()
        return true
    }

    /// Inserts or updates a deck received from another SharePlay participant, keyed by `id`.
    /// Keeps `decks` free of duplicates so every player in the room gets the same custom deck.
    @discardableResult
    func receiveSyncedDeck(_ deck: WordDeck) -> Bool {
        guard Self.isValidSyncedDeck(deck) else { return false }
        if let index = decks.firstIndex(where: { $0.id == deck.id }) {
            decks[index] = deck
        } else {
            decks.append(deck)
        }
        if pendingSelectedDeckID == deck.id {
            pendingSelectedDeckID = nil
            selectedDeckID = deck.id
            usedPairIds.removeAll()
            lastWordPairID = nil
        }
        validationMessage = nil
        return true
    }

    /// SharePlay payload bounds: rejects empty/oversized decks from remote participants.
    static func isValidSyncedDeck(_ deck: WordDeck) -> Bool {
        guard !deck.id.isEmpty else { return false }
        let titleLength = deck.title.trimmingCharacters(in: .whitespacesAndNewlines).count
        guard (1...80).contains(titleLength) else { return false }
        guard (1...200).contains(deck.pairs.count) else { return false }
        return deck.pairs.allSatisfy { pair in
            pair.civilianWord.count <= 60
                && pair.impostorWord.count <= 60
                && pair.hint.count <= 120
        }
    }

    /// Removes a user-created deck. Built-in and community decks cannot be deleted.
    @discardableResult
    func removeCustomDeck(id: String) -> Bool {
        guard phase == .lobby, let deck = decks.first(where: { $0.id == id }), deck.isCustom else {
            return false
        }
        decks.removeAll { $0.id == id }
        if selectedDeckID == id {
            selectedDeckID = (decks.first(where: \.isBuiltIn) ?? decks.first)?.id ?? ""
            usedPairIds.removeAll()
            lastWordPairID = nil
        }
        validationMessage = nil
        publishSnapshotIfHost()
        return true
    }

    /// Clears the session scoreboard while keeping players, couples and the current deck.
    @discardableResult
    func resetScores() -> Bool {
        guard phase == .lobby || phase == .result else { return false }
        if forwardToHost(.resetScores) { return true }
        guard hasAccumulatedScores else { return false }
        for index in players.indices {
            players[index].score = 0
        }
        publishSnapshotIfHost()
        return true
    }

    func mergeCommunityDecks(_ newDecks: [WordDeck]) {
        var added = false
        for deck in newDecks where !deck.id.isEmpty && !deck.title.isEmpty && !deck.pairs.isEmpty {
            if !decks.contains(where: { $0.id == deck.id }) {
                decks.append(deck)
                added = true
            }
        }
        if added, phase == .lobby {
            publishSnapshotIfHost()
        }
    }

    @discardableResult
    func addPlayer(named rawName: String) -> Bool {
        guard phase == .lobby, mode == .classic else { return false }
        let name = normalizedName(rawName)
        guard !name.isEmpty else {
            validationMessage = "Escribe un nombre para añadir a la mesa."
            return false
        }
        guard players.count < Self.maxClassicPlayers else {
            validationMessage = "La mesa ya tiene \(Self.maxClassicPlayers) jugadores."
            return false
        }
        guard !containsPlayer(named: name) else {
            validationMessage = "Ese nombre ya está en la mesa."
            return false
        }
        players.append(Player(name: name))
        validationMessage = nil
        clampImpostorCount()
        return true
    }

    @discardableResult
    func removePlayer(id: UUID) -> Bool {
        guard phase == .lobby, players.contains(where: { $0.id == id }) else { return false }
        if mode == .couples, let pair = couple(forPlayer: id) {
            return removeCouple(id: pair.id)
        }
        players.removeAll(where: { $0.id == id })
        couples.removeAll(where: { $0.contains(id) })
        validationMessage = nil
        clampImpostorCount()
        return true
    }

    @discardableResult
    func addCouple(playerA rawA: String, playerB rawB: String) -> Bool {
        guard phase == .lobby, mode == .couples else { return false }
        let nameA = normalizedName(rawA)
        let nameB = normalizedName(rawB)
        guard !nameA.isEmpty, !nameB.isEmpty else {
            validationMessage = "Escribe los dos nombres de la pareja."
            return false
        }
        guard nameA.localizedCaseInsensitiveCompare(nameB) != .orderedSame else {
            validationMessage = "Cada pareja necesita dos nombres distintos."
            return false
        }
        guard couples.count < Self.maxCouples, players.count + 2 <= Self.maxClassicPlayers else {
            validationMessage = "La mesa ya tiene \(Self.maxCouples) parejas."
            return false
        }
        guard !containsPlayer(named: nameA), !containsPlayer(named: nameB) else {
            validationMessage = "Uno de esos nombres ya está en la mesa."
            return false
        }

        let pair = CouplePair(name: "\(nameA) & \(nameB)", playerAId: UUID(), playerBId: UUID())
        players.append(Player(id: pair.playerAId, name: nameA, coupleId: pair.id))
        players.append(Player(id: pair.playerBId, name: nameB, coupleId: pair.id))
        couples.append(pair)
        validationMessage = nil
        return true
    }

    @discardableResult
    func removeCouple(id: UUID) -> Bool {
        guard phase == .lobby, let pair = couple(with: id) else { return false }
        players.removeAll(where: { $0.id == pair.playerAId || $0.id == pair.playerBId })
        couples.removeAll(where: { $0.id == id })
        validationMessage = nil
        return true
    }

    func resetRosterToSample() {
        guard phase == .lobby else { return }
        let roster = SampleTable.makeRoster()
        players = roster.players
        couples = roster.couples
        impostorCount = 1
        validationMessage = nil
    }

    // MARK: SharePlay activation

    func activateSharePlay() async {
        guard phase == .lobby else { return }
        if connectionMode != .sharePlay {
            setConnectionMode(.sharePlay)
        }
        await sharePlay.activate()
    }

    // MARK: Round flow (public, host-aware)

    @discardableResult
    func startRound() -> Bool {
        analytics.track(.roundStarted, metadata: ["roundNumber": "\(roundNumber + 1)"])
        guard phase == .lobby || phase == .result else { return false }
        if forwardToHost(.startRound) { return true }
        let started = performStartRound()
        if started { publishSnapshotIfHost() }
        return started
    }

    /// Rematch on the same table: keeps players, couples and accumulated scores, deals an unused
    /// pair from the current deck and jumps straight to the reveal phase.
    @discardableResult
    func playAgainSameTable() -> Bool {
        guard phase == .result else { return false }
        if forwardToHost(.playAgainSameTable) { return true }
        let started = performStartRound()
        if started { publishSnapshotIfHost() }
        return started
    }

    @discardableResult
    func advanceReveal() -> Bool {
        guard phase == .reveal else { return false }
        if forwardToHost(.advanceReveal) { return true }
        let advanced = performAdvanceReveal()
        if advanced { publishSnapshotIfHost() }
        return advanced
    }

    @discardableResult
    func advanceSpeaker() -> Bool {
        guard phase == .speaking else { return false }
        if forwardToHost(.advanceSpeaker) { return true }
        let advanced = performAdvanceSpeaker()
        if advanced { publishSnapshotIfHost() }
        return advanced
    }

    @discardableResult
    func goToVoting() -> Bool {
        guard phase == .speaking else { return false }
        if forwardToHost(.goToVoting) { return true }
        let moved = performGoToVoting()
        if moved { publishSnapshotIfHost() }
        return moved
    }

    @discardableResult
    func castVote(targetId: UUID) -> Bool {
        guard phase == .voting else { return false }
        if forwardToHost(.castVote(targetId: targetId)) { return true }
        let recorded = performCastVote(targetId: targetId)
        if recorded { publishSnapshotIfHost() }
        return recorded
    }

    func returnToLobby() {
        analytics.track(.roundAbandoned, metadata: ["roundNumber": "\(roundNumber)"])
        guard phase != .lobby else { return }
        if forwardToHost(.returnToLobby) { return }
        performReturnToLobby()
        publishSnapshotIfHost()
    }

    // MARK: - Complete data erasure

    /// erases all user-created data: custom decks, scoreboard, hidden community decks,
    /// and private CloudKit custom decks. Intended for a "Delete All Data" action.
    func eraseAllUserData() async {
        // 1. Remove custom decks from the engine (sync, but called from async context)
        let customDeckIDs = decks.filter { $0.isCustom }.map { $0.id }
        for id in customDeckIDs {
            _ = removeCustomDeck(id: id)
        }

        // 2. Reset selectedDeckID to first built-in deck
        selectedDeckID = WordDeck.builtInDecks.first?.id ?? ""

        // 3. Reset all player scores
        resetScores()

        // 4. Clear custom deck store locally (if available)
        if let store = customDeckStore {
            store.removeAll()
        }

        // 5. Remove hidden community deck IDs from UserDefaults
        UserDefaults.standard.removeObject(forKey: LobbyViewModel.hiddenCommunityDeckIdsKey)

        // 6. Delete private CloudKit custom decks
        for id in customDeckIDs {
            await cloudKit.deleteCustomDeck(id: id)
        }
    }

    // MARK: Round flow (private mutations)

    private func performStartRound() -> Bool {
        guard phase == .lobby || phase == .result else { return false }
        validationMessage = nil
        if let rosterValidationMessage {
            validationMessage = rosterValidationMessage
            return false
        }

        let deck = selectedDeck
        let deckPairIds = Set(deck.pairs.map(\.id))
        usedPairIds.formIntersection(deckPairIds)
        var availablePairs = deck.pairs.filter { !usedPairIds.contains($0.id) }
        if availablePairs.isEmpty {
            usedPairIds.removeAll()
            availablePairs = deck.pairs
        }
        let pool = availablePairs.count > 1 ? availablePairs.filter { $0.id != lastWordPairID } : availablePairs
        guard let pair = (pool.isEmpty ? availablePairs : pool).randomElement() else {
            validationMessage = "Este mazo todavía no tiene parejas de palabras."
            return false
        }

        let isBlindMode = impostorClueMode == .blind
        let shuffledPlayers = players.shuffled()
        var newAssignments: [RoleAssignment] = []

        switch mode {
        case .classic:
            let impostorIds = Set(shuffledPlayers.shuffled().prefix(effectiveImpostorCount).map(\.id))
            newAssignments = shuffledPlayers.map { player in
                let isImpostor = impostorIds.contains(player.id)
                return RoleAssignment(
                    playerId: player.id,
                    isImpostor: isImpostor,
                    word: isImpostor ? (isBlindMode ? "" : pair.impostorWord) : pair.civilianWord,
                    partnerName: nil,
                    isBlind: isImpostor && isBlindMode
                )
            }
        case .couples:
            guard couplesAreValid, let infiltratedCouple = couples.randomElement() else {
                validationMessage = "Empareja a todos los jugadores antes de repartir."
                return false
            }
            newAssignments = shuffledPlayers.map { player in
                let isImpostor = player.coupleId == infiltratedCouple.id
                return RoleAssignment(
                    playerId: player.id,
                    isImpostor: isImpostor,
                    word: isImpostor ? (isBlindMode ? "" : pair.impostorWord) : pair.civilianWord,
                    partnerName: partner(of: player)?.name,
                    isBlind: isImpostor && isBlindMode
                )
            }
        }

        stopTimer()
        assignments = newAssignments
        roundWordPair = pair
        lastWordPairID = pair.id
        usedPairIds.insert(pair.id)
        currentRevealIndex = 0
        currentSpeakerIndex = 0
        currentVoterIndex = 0
        votes = []
        roundOutcome = nil
        roundNumber += 1
        turnTimeRemaining = turnDurationSeconds
        phase = .reveal
        return true
    }

    private func performAdvanceReveal() -> Bool {
        guard phase == .reveal, !assignments.isEmpty else { return false }
        if currentRevealIndex < assignments.count - 1 {
            currentRevealIndex += 1
        } else {
            beginSpeakingPhase()
        }
        return true
    }

    private func beginSpeakingPhase() {
        phase = .speaking
        currentSpeakerIndex = 0
        votes = []
        currentVoterIndex = 0
        turnTimeRemaining = turnDurationSeconds
        startTimer()
    }

    private func performAdvanceSpeaker() -> Bool {
        guard phase == .speaking, !assignments.isEmpty else { return false }
        if currentSpeakerIndex < assignments.count - 1 {
            currentSpeakerIndex += 1
            resetTurnTimer()
        } else {
            _ = performGoToVoting()
        }
        return true
    }

    @discardableResult
    private func performGoToVoting() -> Bool {
        guard phase == .speaking else { return false }
        stopTimer()
        votes = []
        currentVoterIndex = 0
        phase = .voting
        return true
    }

    private func performCastVote(targetId: UUID) -> Bool {
        guard phase == .voting, let voter = currentVoter else { return false }
        guard validVoteTargets(for: voter).contains(where: { $0.id == targetId }) else { return false }

        votes.append(Vote(voterId: voter.id, targetId: targetId))
        if currentVoterIndex < players.count - 1 {
            currentVoterIndex += 1
        } else {
            resolveVoting()
        }
        return true
    }

    private func performReturnToLobby() {
        stopTimer()
        phase = .lobby
        assignments = []
        currentRevealIndex = 0
        currentSpeakerIndex = 0
        votes = []
        currentVoterIndex = 0
        roundOutcome = nil
        roundWordPair = nil
        turnTimeRemaining = turnDurationSeconds
        validationMessage = nil
    }

    // MARK: Voting helpers

    func validVoteTargets(for voter: Player?) -> [VoteTarget] {
        guard let voter else { return [] }
        switch mode {
        case .classic:
            return players
                .filter { $0.id != voter.id }
                .map { player in
                    VoteTarget(
                        id: player.id,
                        title: player.name,
                        memberIds: [player.id],
                        memberNames: [player.name],
                        isCouple: false
                    )
                }
        case .couples:
            return couples.compactMap { couple -> VoteTarget? in
                guard couple.id != voter.coupleId else { return nil }
                let members = [couple.playerAId, couple.playerBId].compactMap { player(with: $0) }
                guard !members.isEmpty else { return nil }
                return VoteTarget(
                    id: couple.id,
                    title: couple.name,
                    memberIds: members.map(\.id),
                    memberNames: members.map(\.name),
                    isCouple: true
                )
            }
        }
    }

    private func tallyTargets() -> [VoteTarget] {
        switch mode {
        case .classic:
            return players.map { player in
                VoteTarget(id: player.id, title: player.name, memberIds: [player.id], memberNames: [player.name], isCouple: false)
            }
        case .couples:
            return couples.map { couple in
                let members = [couple.playerAId, couple.playerBId].compactMap { player(with: $0) }
                return VoteTarget(
                    id: couple.id,
                    title: couple.name,
                    memberIds: members.map(\.id),
                    memberNames: members.map(\.name),
                    isCouple: true
                )
            }
        }
    }

    private func resolveVoting() {
        stopTimer()
        let targets = tallyTargets()
        let counts = Dictionary(grouping: votes, by: \.targetId).mapValues(\.count)
        let maxVotes = counts.values.max() ?? 0
        let leaders = targets.filter { (counts[$0.id] ?? 0) == maxVotes && maxVotes > 0 }
        guard let eliminated = leaders.first else {
            phase = .result
            return
        }

        let eliminatedIds = eliminated.memberIds
        let eliminatedAssignments = assignments.filter { eliminatedIds.contains($0.playerId) }
        let wasInfiltrator = !eliminatedAssignments.isEmpty && eliminatedAssignments.allSatisfy(\.isImpostor)
        let winner: GameFaction = wasInfiltrator ? .innocents : .infiltrators
        let scoringPlayerIds = assignments
            .filter { wasInfiltrator ? !$0.isImpostor : $0.isImpostor }
            .map(\.playerId)
        let scoringSet = Set(scoringPlayerIds)

        for index in players.indices where scoringSet.contains(players[index].id) {
            players[index].score += Self.pointsForWin
        }

        let unsorted = targets.map { target in
            VoteTally(targetId: target.id, targetName: target.title, votes: counts[target.id] ?? 0)
        }
        let tallies = unsorted.enumerated()
            .sorted { lhs, rhs in
                lhs.element.votes == rhs.element.votes ? lhs.offset < rhs.offset : lhs.element.votes > rhs.element.votes
            }
            .map(\.element)

        roundOutcome = RoundOutcome(
            eliminatedTargetId: eliminated.id,
            eliminatedPlayerIds: eliminatedIds,
            targetWasInfiltrator: wasInfiltrator,
            winner: winner,
            pointsAwarded: Self.pointsForWin,
            scoringPlayerIds: scoringPlayerIds,
            tallies: tallies,
            wasTie: leaders.count > 1
        )
        analytics.track(.roundCompleted, metadata: ["roundNumber": "\(roundNumber)"])
        phase = .result
    }

    // MARK: Turn timer

    private func resetTurnTimer() {
        stopTimer()
        turnTimeRemaining = turnDurationSeconds
        startTimer()
    }

    private func startTimer() {
        stopTimer()
        guard isTimerEnabled, phase == .speaking, turnTimeRemaining > 0 else { return }
        timerTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled, let self else { break }
                guard self.phase == .speaking, self.isTimerEnabled, self.turnTimeRemaining > 0 else { break }
                self.turnTimeRemaining -= 1
                if self.turnTimeRemaining == 0 { break }
            }
        }
    }

    private func stopTimer() {
        timerTask?.cancel()
        timerTask = nil
    }

    // MARK: SharePlay sync

    private func handleSharePlaySessionReady() {
        if sharePlay.isHost {
            publishSnapshotIfHost()
        }
    }

    private func handleSharePlayMessage(_ message: SharePlayMessage, from participantId: UUID) {
        guard sharePlay.isConnected else { return }
        switch message {
        case .syncDeck(let deck):
            receiveSyncedDeck(deck)
        case .syncRound(let snapshot):
            guard !sharePlay.isHost else { return }
            apply(snapshot)
        case .action(let action):
            guard sharePlay.isHost else { return }
            applyRemoteAction(action)
        case .requestSnapshot:
            guard sharePlay.isHost else { return }
            publishSnapshotIfHost()
        }
    }

    private func applyRemoteAction(_ action: GameAction) {
        switch action {
        case .startRound:
            if performStartRound() { publishSnapshotIfHost() }
        case .advanceReveal:
            if performAdvanceReveal() { publishSnapshotIfHost() }
        case .advanceSpeaker:
            if performAdvanceSpeaker() { publishSnapshotIfHost() }
        case .goToVoting:
            if performGoToVoting() { publishSnapshotIfHost() }
        case .castVote(let targetId):
            if performCastVote(targetId: targetId) { publishSnapshotIfHost() }
        case .returnToLobby:
            guard phase != .lobby else { return }
            performReturnToLobby()
            publishSnapshotIfHost()
        case .setImpostorClueMode(let mode):
            guard phase == .lobby else { return }
            impostorClueMode = mode
            publishSnapshotIfHost()
        case .playAgainSameTable:
            guard phase == .result else { return }
            if performStartRound() { publishSnapshotIfHost() }
        case .resetScores:
            guard phase == .lobby || phase == .result, hasAccumulatedScores else { return }
            for index in players.indices {
                players[index].score = 0
            }
            publishSnapshotIfHost()
        }
    }

    private func forwardToHost(_ action: GameAction) -> Bool {
        guard sharePlay.isConnected, !sharePlay.isHost else { return false }
        let service = sharePlay
        Task { await service.broadcast(.action(action)) }
        return true
    }

    private func makeSnapshot() -> GameSnapshot {
        GameSnapshot(
            mode: mode,
            players: players,
            couples: couples,
            selectedDeckId: selectedDeckID,
            impostorCount: impostorCount,
            impostorClueMode: impostorClueMode,
            phase: phase,
            assignments: assignments,
            currentRevealIndex: currentRevealIndex,
            currentSpeakerIndex: currentSpeakerIndex,
            votes: votes,
            currentVoterIndex: currentVoterIndex,
            roundOutcome: roundOutcome,
            roundNumber: roundNumber,
            roundWordPair: roundWordPair,
            usedPairIds: usedPairIds,
            turnDurationSeconds: turnDurationSeconds,
            isTimerEnabled: isTimerEnabled,
            turnTimeRemaining: turnTimeRemaining,
            revision: revision
        )
    }

    private func publishSnapshotIfHost() {
        guard sharePlay.isConnected, sharePlay.isHost else { return }
        revision += 1
        let snapshot = makeSnapshot()
        let service = sharePlay
        Task { await service.broadcast(.syncRound(snapshot)) }
    }

    /// Applies a host snapshot on a connected non-host client. Internal so tests can exercise
    /// snapshot application directly as well as through `SharePlayMessage.syncRound`.
    func apply(_ snapshot: GameSnapshot) {
        guard sharePlay.isConnected, !sharePlay.isHost else { return }
        stopTimer()

        mode = snapshot.mode
        players = snapshot.players
        couples = snapshot.couples
        if decks.contains(where: { $0.id == snapshot.selectedDeckId }) {
            selectedDeckID = snapshot.selectedDeckId
            pendingSelectedDeckID = nil
        } else {
            // The matching .syncDeck message may still be in flight.
            pendingSelectedDeckID = snapshot.selectedDeckId
        }
        impostorCount = snapshot.impostorCount
        impostorClueMode = snapshot.impostorClueMode
        phase = snapshot.phase
        assignments = snapshot.assignments
        currentRevealIndex = snapshot.currentRevealIndex
        currentSpeakerIndex = snapshot.currentSpeakerIndex
        votes = snapshot.votes
        currentVoterIndex = snapshot.currentVoterIndex
        roundOutcome = snapshot.roundOutcome
        roundNumber = snapshot.roundNumber
        roundWordPair = snapshot.roundWordPair
        usedPairIds = snapshot.usedPairIds
        if let pair = snapshot.roundWordPair { lastWordPairID = pair.id }
        turnDurationSeconds = max(snapshot.turnDurationSeconds, 1)
        isTimerEnabled = snapshot.isTimerEnabled
        turnTimeRemaining = min(max(snapshot.turnTimeRemaining, 0), turnDurationSeconds)
        revision = snapshot.revision
        validationMessage = nil

        if phase == .speaking, isTimerEnabled, turnTimeRemaining > 0 {
            startTimer()
        }
    }

    // MARK: Roster helpers

    private func normalizedName(_ raw: String) -> String {
        let collapsed = raw.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        return String(collapsed.prefix(Self.nameMaxLength))
    }

    private func containsPlayer(named name: String) -> Bool {
        players.contains { $0.name.localizedCaseInsensitiveCompare(name) == .orderedSame }
    }

    private func clampImpostorCount() {
        impostorCount = min(max(impostorCount, 1), maxImpostors)
    }

    private func pruneUnpairedPlayers() {
        let validCouples = couples.filter { couple in
            guard let a = player(with: couple.playerAId),
                  let b = player(with: couple.playerBId),
                  a.id != b.id
            else { return false }
            return a.coupleId == couple.id && b.coupleId == couple.id
        }
        let validIds = Set(validCouples.flatMap { [$0.playerAId, $0.playerBId] })
        players = players.filter { validIds.contains($0.id) }
        couples = validCouples
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
