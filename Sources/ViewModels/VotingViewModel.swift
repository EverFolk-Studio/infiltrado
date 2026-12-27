import Foundation
import Observation

@MainActor
@Observable
final class VotingViewModel {
    let engine: GameEngine

    private(set) var selectedTargetId: UUID?
    private(set) var selectionPulse = 0
    private(set) var confirmationPulse = 0

    init(engine: GameEngine) {
        self.engine = engine
    }

    // MARK: Derived state

    var voter: Player? {
        engine.currentVoter
    }

    var voterName: String {
        voter?.name ?? "Jugador"
    }

    var candidates: [VoteTarget] {
        engine.currentVoteTargets
    }

    var voterNumber: Int {
        min(engine.currentVoterIndex + 1, max(engine.players.count, 1))
    }

    var voterCount: Int {
        engine.players.count
    }

    var castVoteCount: Int {
        engine.votes.count
    }

    var isLastVoter: Bool {
        engine.isLastVoter
    }

    var isCouplesMode: Bool {
        engine.mode == .couples
    }

    var voterCoupleName: String? {
        guard let voterId = voter?.id else { return nil }
        return engine.couple(forPlayer: voterId)?.name
    }

    func isSelected(_ candidate: VoteTarget) -> Bool {
        selectedTargetId == candidate.id
    }

    var hasSelection: Bool {
        guard let selectedTargetId else { return false }
        return candidates.contains(where: { $0.id == selectedTargetId })
    }

    // MARK: Actions

    func select(_ candidate: VoteTarget) {
        guard candidates.contains(where: { $0.id == candidate.id }) else { return }
        selectedTargetId = candidate.id
        selectionPulse += 1
    }

    @discardableResult
    func confirmVote() -> Bool {
        guard let selectedTargetId,
              candidates.contains(where: { $0.id == selectedTargetId })
        else {
            return false
        }
        let recorded = engine.castVote(targetId: selectedTargetId)
        if recorded {
            confirmationPulse += 1
            self.selectedTargetId = nil
        }
        return recorded
    }

    func resetSelection() {
        selectedTargetId = nil
    }
}
