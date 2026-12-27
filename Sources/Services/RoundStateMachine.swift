import Foundation

/// Pure, UI-agnostic `Sendable` state-machine helpers for dealing roles/words,
/// selecting unused word pairs, and resolving secret votes.
enum RoundStateMachine: Sendable {
    static func pickWordPair(
        from deck: WordDeck,
        usedPairIds: Set<UUID>,
        lastWordPairID: UUID?
    ) -> (pair: WordPair, updatedUsedPairIds: Set<UUID>)? {
        let deckPairIds = Set(deck.pairs.map(\.id))
        var nextUsed = usedPairIds.intersection(deckPairIds)
        var availablePairs = deck.pairs.filter { !nextUsed.contains($0.id) }
        if availablePairs.isEmpty {
            nextUsed.removeAll()
            availablePairs = deck.pairs
        }
        let pool = availablePairs.count > 1
            ? availablePairs.filter { $0.id != lastWordPairID }
            : availablePairs
        guard let pair = (pool.isEmpty ? availablePairs : pool).randomElement() else {
            return nil
        }
        nextUsed.insert(pair.id)
        return (pair, nextUsed)
    }

    static func dealAssignments(
        mode: GameMode,
        impostorClueMode: ImpostorClueMode,
        effectiveImpostorCount: Int,
        players: [Player],
        couples: [CouplePair],
        couplesAreValid: Bool,
        pair: WordPair,
        partnerNameLookup: (Player) -> String?
    ) -> [RoleAssignment]? {
        let isBlindMode = impostorClueMode == .blind
        let shuffledPlayers = players.shuffled()

        switch mode {
        case .classic:
            let impostorIds = Set(shuffledPlayers.shuffled().prefix(effectiveImpostorCount).map(\.id))
            return shuffledPlayers.map { player in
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
                return nil
            }
            return shuffledPlayers.map { player in
                let isImpostor = player.coupleId == infiltratedCouple.id
                return RoleAssignment(
                    playerId: player.id,
                    isImpostor: isImpostor,
                    word: isImpostor ? (isBlindMode ? "" : pair.impostorWord) : pair.civilianWord,
                    partnerName: partnerNameLookup(player),
                    isBlind: isImpostor && isBlindMode
                )
            }
        }
    }

    static func resolveVoting(
        targets: [VoteTarget],
        assignments: [RoleAssignment],
        votes: [Vote],
        pointsForWin: Int
    ) -> (outcome: RoundOutcome, scoringSet: Set<UUID>)? {
        let counts = Dictionary(grouping: votes, by: \.targetId).mapValues(\.count)
        let maxVotes = counts.values.max() ?? 0
        let leaders = targets.filter { (counts[$0.id] ?? 0) == maxVotes && maxVotes > 0 }
        guard let eliminated = leaders.first else {
            return nil
        }

        let eliminatedIds = eliminated.memberIds
        let eliminatedAssignments = assignments.filter { eliminatedIds.contains($0.playerId) }
        let wasInfiltrator = !eliminatedAssignments.isEmpty && eliminatedAssignments.allSatisfy(\.isImpostor)
        let winner: GameFaction = wasInfiltrator ? .innocents : .infiltrators
        let scoringPlayerIds = assignments
            .filter { wasInfiltrator ? !$0.isImpostor : $0.isImpostor }
            .map(\.playerId)
        let scoringSet = Set(scoringPlayerIds)

        let unsorted = targets.map { target in
            VoteTally(targetId: target.id, targetName: target.title, votes: counts[target.id] ?? 0)
        }
        let tallies = unsorted.enumerated()
            .sorted { lhs, rhs in
                lhs.element.votes == rhs.element.votes ? lhs.offset < rhs.offset : lhs.element.votes > rhs.element.votes
            }
            .map(\.element)

        let outcome = RoundOutcome(
            eliminatedTargetId: eliminated.id,
            eliminatedPlayerIds: eliminatedIds,
            targetWasInfiltrator: wasInfiltrator,
            winner: winner,
            pointsAwarded: pointsForWin,
            scoringPlayerIds: scoringPlayerIds,
            tallies: tallies,
            wasTie: leaders.count > 1
        )
        return (outcome, scoringSet)
    }
}
