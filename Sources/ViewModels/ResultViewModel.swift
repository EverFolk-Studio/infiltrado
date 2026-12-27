import Foundation
import Observation

@MainActor
@Observable
final class ResultViewModel {
    let engine: GameEngine

    private(set) var isRevealed = false
    @ObservationIgnored private var didScheduleReveal = false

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

    var eliminatedTitle: String {
        let names = eliminatedNames
        return names.isEmpty ? "Mesa sin veredicto" : names.joined(separator: " & ")
    }

    var wasInfiltrator: Bool {
        outcome?.targetWasInfiltrator ?? false
    }

    var infiltratorsWon: Bool {
        outcome?.winner == .infiltrators
    }

    var pointsAwarded: Int {
        outcome?.pointsAwarded ?? GameEngine.pointsForWin
    }

    var headline: String {
        if wasInfiltrator {
            return isCouplesMode ? "¡Pareja infiltrada descubierta!" : "¡Infiltrado descubierto!"
        }
        return isCouplesMode ? "¡La pareja infiltrada se escapó!" : "¡El infiltrado se escapó!"
    }

    var subheadline: String {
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
        if wasInfiltrator {
            return isCouplesMode ? "ERA PAREJA INFILTRADA" : "ERA INFILTRADO"
        }
        return isCouplesMode ? "ERA PAREJA INOCENTE" : "ERA INOCENTE"
    }

    var stampIcon: String {
        wasInfiltrator ? "eye.slash.fill" : "checkmark.seal.fill"
    }

    var eliminatedCaption: String {
        isCouplesMode ? "PAREJA ELIMINADA" : "JUGADOR ELIMINADO"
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
        engine.players.sorted { lhs, rhs in
            if lhs.score == rhs.score {
                return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
            }
            return lhs.score > rhs.score
        }
    }

    var hasAccumulatedScores: Bool {
        engine.hasAccumulatedScores
    }

    func didScore(_ player: Player) -> Bool {
        guard player.score > 0 else { return false }
        return outcome?.scoringPlayerIds.contains(player.id) ?? false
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
