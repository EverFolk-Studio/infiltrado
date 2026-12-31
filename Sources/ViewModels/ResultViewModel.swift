import Foundation
import Observation

@MainActor
@Observable
final class ResultViewModel {
    let engine: GameEngine

    private(set) var isRevealed = false
    @ObservationIgnored private var didScheduleReveal = false
    /// Cached sorted scoreboard, invalidated only when the roster/scores change.
    @ObservationIgnored private var scoreboardCache: (players: [Player], sorted: [Player])?
    /// Cached O(1) lookup for players who scored in the current round outcome.
    @ObservationIgnored private var scoringIDsCache: (outcome: RoundOutcome?, ids: Set<UUID>) = (nil, [])

    init(engine: GameEngine) {
        self.engine = engine
    }

    // MARK: Derived state

    var outcome: RoundOutcome? {
        engine.roundOutcome
    }

    var isCouplesMode: Bool {
        engine.mode == .couples
    }

    var roundNumber: Int {
        engine.roundNumber
    }

    var eliminatedNames: [String] {
        (outcome?.eliminatedPlayerIds ?? []).compactMap { engine.player(with: $0)?.name }
    }

    var hasVotingOutcome: Bool {
        outcome != nil
    }

    var infiltratorNames: [String] {
        engine.assignments
            .filter(\.isImpostor)
            .compactMap { engine.player(with: $0.playerId)?.name }
    }

    var eliminatedTitle: String {
        guard hasVotingOutcome else {
            let names = infiltratorNames
            return names.isEmpty ? "Mesa sin veredicto" : names.joined(separator: " & ")
        }
        let names = eliminatedNames
        return names.isEmpty ? "Mesa sin veredicto" : names.joined(separator: " & ")
    }

    var wasInfiltrator: Bool {
        guard hasVotingOutcome else { return true }
        return outcome?.targetWasInfiltrator ?? false
    }

    var infiltratorsWon: Bool {
        outcome?.winner == .infiltrators
    }

    var pointsAwarded: Int {
        outcome?.pointsAwarded ?? GameEngine.pointsForWin
    }

    var headline: String {
        guard hasVotingOutcome else {
            return "Ronda sin votación"
        }
        if wasInfiltrator {
            return isCouplesMode ? "¡Pareja infiltrada descubierta!" : "¡Infiltrado descubierto!"
        }
        return isCouplesMode ? "¡La pareja infiltrada se escapó!" : "¡El infiltrado se escapó!"
    }

    var subheadline: String {
        guard hasVotingOutcome else {
            return "Habéis debatido en voz alta sin votar en la app. Aquí tenéis las identidades y las palabras de la ronda."
        }
        if wasInfiltrator {
            return isCouplesMode
                ? "La mesa leyó a la pareja a la perfección. Cada pareja inocente suma \(pointsAwarded) puntos."
                : "La mesa leyó las pistas a la perfección. Cada inocente suma \(pointsAwarded) puntos."
        }
        return isCouplesMode
            ? "La mesa se equivocó de pareja. Las dos personas infiltradas suman \(pointsAwarded) puntos."
            : "La mesa se equivocó de objetivo. Cada infiltrado suma \(pointsAwarded) puntos."
    }

    var stampText: String {
        guard hasVotingOutcome else {
            return isCouplesMode ? "PAREJA INFILTRADA" : "INFILTRADO DE LA RONDA"
        }
        if wasInfiltrator {
            return isCouplesMode ? "ERA PAREJA INFILTRADA" : "ERA INFILTRADO"
        }
        return isCouplesMode ? "ERA PAREJA INOCENTE" : "ERA INOCENTE"
    }

    var stampIcon: String {
        wasInfiltrator ? "eye.slash.fill" : "checkmark.seal.fill"
    }

    var eliminatedCaption: String {
        guard hasVotingOutcome else {
            return "REVELACIÓN DIRECTA"
        }
        return isCouplesMode ? "PAREJA ELIMINADA" : "JUGADOR ELIMINADO"
    }

    var civilianWord: String? {
        engine.roundWordPair?.civilianWord
    }

    var impostorWord: String? {
        engine.roundWordPair?.impostorWord
    }

    var tallies: [VoteTally] {
        outcome?.tallies ?? []
    }

    var maxTallyVotes: Int {
        max(tallies.map(\.votes).max() ?? 1, 1)
    }

    var wasTie: Bool {
        outcome?.wasTie ?? false
    }

    var scoreboard: [Player] {
        let players = engine.players
        if let cache = scoreboardCache, cache.players == players {
            return cache.sorted
        }
        let sorted = players.sorted { lhs, rhs in
            if lhs.score == rhs.score {
                return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
            }
            return lhs.score > rhs.score
        }
        scoreboardCache = (players, sorted)
        return sorted
    }

    private var scoredPlayerIDs: Set<UUID> {
        let currentOutcome = outcome
        if scoringIDsCache.outcome == currentOutcome {
            return scoringIDsCache.ids
        }
        let ids = Set(currentOutcome?.scoringPlayerIds ?? [])
        scoringIDsCache = (currentOutcome, ids)
        return ids
    }

    var hasAccumulatedScores: Bool {
        engine.hasAccumulatedScores
    }

    func didScore(_ player: Player) -> Bool {
        guard player.score > 0 else { return false }
        return scoredPlayerIDs.contains(player.id)
    }

    func coupleName(for player: Player) -> String? {
        engine.couple(forPlayer: player.id)?.name
    }

    // MARK: Actions

    /// Lets the table hold its breath before the dramatic verdict appears.
    func revealAfterBeat() async {
        guard !didScheduleReveal else { return }
        didScheduleReveal = true
        try? await Task.sleep(for: .milliseconds(700))
        guard !Task.isCancelled else { return }
        isRevealed = true
    }

    func playAgainSameTable() {
        _ = engine.playAgainSameTable()
    }

    func resetScores() {
        _ = engine.resetScores()
    }

    func returnToLobby() {
        engine.returnToLobby()
    }
}
