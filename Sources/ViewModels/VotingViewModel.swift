import Foundation
import Observation

@MainActor
@Observable
final class VotingViewModel {
    let engine: GameEngine

    private(set) var selectedTargetId: UUID?
    private(set) var selectionPulse = 0
    private(set) var confirmationPulse = 0

    /// Cached candidate list and O(1) ID set, invalidated only when the voter or table changes.
    @ObservationIgnored private var candidatesCache: CandidateCache?

    private struct CandidateCache {
        let voterID: UUID?
        let voterIndex: Int
        let mode: GameMode
        let players: [Player]
        let couples: [CouplePair]
        let targets: [VoteTarget]
        let ids: Set<UUID>
    }

    init(engine: GameEngine) {
        self.engine = engine
    }

    private func resolvedCandidateCache() -> CandidateCache {
        let voter = engine.currentVoter
        let voterIndex = engine.currentVoterIndex
        let mode = engine.mode
        let players = engine.players
        let couples = engine.couples
        if let cache = candidatesCache,
           cache.voterID == voter?.id,
           cache.voterIndex == voterIndex,
           cache.mode == mode,
           cache.players == players,
           cache.couples == couples {
            return cache
        }
        let targets = engine.currentVoteTargets
        let cache = CandidateCache(
            voterID: voter?.id,
            voterIndex: voterIndex,
            mode: mode,
            players: players,
            couples: couples,
            targets: targets,
            ids: Set(targets.map(\.id))
        )
        candidatesCache = cache
        return cache
    }

    // MARK: Derived state

    var voter: Player? {
        engine.currentVoter
    }

    var voterName: String {
        voter?.name ?? "Jugador"
    }

    var candidates: [VoteTarget] {
        resolvedCandidateCache().targets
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
        return resolvedCandidateCache().ids.contains(selectedTargetId)
    }

    // MARK: Actions

    func select(_ candidate: VoteTarget) {
        guard resolvedCandidateCache().ids.contains(candidate.id) else { return }
        selectedTargetId = candidate.id
        selectionPulse += 1
    }

    @discardableResult
    func confirmVote() -> Bool {
        guard let selectedTargetId,
              resolvedCandidateCache().ids.contains(selectedTargetId)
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
