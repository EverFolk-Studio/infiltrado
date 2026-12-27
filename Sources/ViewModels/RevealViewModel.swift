import Foundation
import Observation

@MainActor
@Observable
final class RevealViewModel {
    let engine: GameEngine

    private(set) var isPressing = false
    private(set) var isRevealed = false
    private(set) var revealCount = 0

    init(engine: GameEngine) {
        self.engine = engine
    }

    // MARK: Derived state

    var assignment: RoleAssignment? {
        engine.currentRevealAssignment
    }

    var currentPlayer: Player? {
        guard let playerId = assignment?.playerId else { return nil }
        return engine.player(with: playerId)
    }

    var roundPlayers: [Player] {
        engine.roundPlayers
    }

    var currentIndex: Int {
        engine.currentRevealIndex
    }

    var totalCount: Int {
        engine.assignments.count
    }

    var isLastPlayer: Bool {
        engine.isLastReveal
    }

    var isCouplesMode: Bool {
        engine.mode == .couples
    }

    var currentCoupleId: UUID? {
        guard let playerId = currentPlayer?.id else { return nil }
        return engine.couple(forPlayer: playerId)?.id
    }

    var partnerName: String? {
        assignment?.partnerName
    }

    var ctaTitle: String {
        isLastPlayer ? "Empezar ronda de voz" : "Siguiente jugador"
    }

    var ctaIcon: String {
        isLastPlayer ? "mic.fill" : "arrow.right"
    }

    // MARK: Press-and-hold

    func setPressing(_ pressing: Bool) {
        isPressing = pressing
        if !pressing {
            isRevealed = false
        }
    }

    func reveal() {
        guard !isRevealed else { return }
        isRevealed = true
        revealCount += 1
    }

    func conceal() {
        isPressing = false
        isRevealed = false
    }

    func resetForNewPlayer() {
        conceal()
    }

    func advance() {
        conceal()
        _ = engine.advanceReveal()
    }
}
