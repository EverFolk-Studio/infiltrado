import Foundation
import Testing
@testable import Infiltrado

@MainActor
struct InfiltradoTests {

    // MARK: Classic

    @Test("Clásico reparte exactamente 1 infiltrado y palabras coherentes")
    func classicSingleImpostor() throws {
        let engine = GameEngine()
        engine.setImpostorCount(1)

        #expect(engine.startRound())
        #expect(engine.phase == .reveal)
        #expect(engine.assignments.count == engine.players.count)

        let pair = try #require(engine.roundWordPair)
        let impostors = engine.assignments.filter(\.isImpostor)
        let civilians = engine.assignments.filter { !$0.isImpostor }

        #expect(impostors.count == 1)
        #expect(impostors.first?.word == pair.impostorWord)
        #expect(civilians.count == engine.players.count - 1)
        #expect(civilians.allSatisfy { $0.word == pair.civilianWord })
        #expect(civilians.allSatisfy { $0.partnerName == nil })
    }

    @Test("Clásico con 2 infiltrados configura dos roles distintos")
    func classicTwoImpostors() throws {
        let engine = GameEngine()
        engine.setImpostorCount(2)

        #expect(engine.effectiveImpostorCount == 2)
        #expect(engine.startRound())

        let pair = try #require(engine.roundWordPair)
        let impostors = engine.assignments.filter(\.isImpostor)
        let civilians = engine.assignments.filter { !$0.isImpostor }

        #expect(impostors.count == 2)
        #expect(Set(impostors.map(\.playerId)).count == 2)
        #expect(impostors.allSatisfy { $0.word == pair.impostorWord })
        #expect(civilians.count == engine.players.count - 2)
        #expect(civilians.allSatisfy { $0.word == pair.civilianWord })
    }

    // MARK: Couples

    @Test("Pareja Infiltrada asigna la pareja completa como infiltrada")
    func couplesInfiltratedPair() throws {
        let engine = GameEngine()
        engine.setMode(.couples)

        #expect(engine.mode == .couples)
        #expect(engine.couples.count == 3)
        #expect(engine.players.count == 6)
        #expect(engine.couplesAreValid)
        #expect(engine.startRound())

        let pair = try #require(engine.roundWordPair)
        let impostorAssignments = engine.assignments.filter(\.isImpostor)
        #expect(impostorAssignments.count == 2)

        let first = try #require(impostorAssignments.first)
        let second = try #require(impostorAssignments.first { assignment in
            assignment.playerId != first.playerId
                && assignment.partnerName == engine.player(with: first.playerId)?.name
        })

        // Both partners are infiltrators, share the impostor word and know each other's name.
        #expect(first.isImpostor && second.isImpostor)
        #expect(first.word == pair.impostorWord)
        #expect(second.word == pair.impostorWord)
        #expect(first.word == second.word)
        #expect(first.partnerName == engine.player(with: second.playerId)?.name)
        #expect(second.partnerName == engine.player(with: first.playerId)?.name)
        #expect(engine.couple(forPlayer: first.playerId)?.id == engine.couple(forPlayer: second.playerId)?.id)

        let impostorCoupleId = try #require(engine.couple(forPlayer: first.playerId)?.id)
        for civilian in engine.assignments.filter({ !$0.isImpostor }) {
            #expect(civilian.word == pair.civilianWord)
            #expect(civilian.partnerName != nil)
            #expect(engine.couple(forPlayer: civilian.playerId)?.id != impostorCoupleId)
        }
    }

    @Test("Pareja Infiltrada vota y elimina a la pareja completa")
    func couplesVotingEliminatesCouple() throws {
        let engine = GameEngine()
        engine.setMode(.couples)
        #expect(engine.startRound())

        let infiltrator = try #require(engine.assignments.first(where: { $0.isImpostor }))
        let infiltratedCouple = try #require(engine.couple(forPlayer: infiltrator.playerId))
        advanceToVoting(engine)

        let before = Dictionary(uniqueKeysWithValues: engine.players.map { ($0.id, $0.score) })
        var guardCounter = 0

        while engine.phase == .voting, guardCounter < 20 {
            let voter = try #require(engine.currentVoter)
            let targetId: UUID
            if engine.couple(forPlayer: voter.id)?.id == infiltratedCouple.id {
                targetId = try #require(engine.validVoteTargets(for: voter).first?.id)
            } else {
                targetId = infiltratedCouple.id
            }
            #expect(engine.castVote(targetId: targetId))
            guardCounter += 1
        }

        #expect(guardCounter == engine.players.count)
        let outcome = try #require(engine.roundOutcome)
        #expect(outcome.eliminatedTargetId == infiltratedCouple.id)
        #expect(Set(outcome.eliminatedPlayerIds) == Set([infiltratedCouple.playerAId, infiltratedCouple.playerBId]))
        #expect(outcome.targetWasInfiltrator)
        #expect(outcome.winner == .innocents)
        #expect(outcome.scoringPlayerIds.count == engine.players.count - 2)

        for player in engine.players {
            let initial = before[player.id] ?? 0
            if outcome.eliminatedPlayerIds.contains(player.id) {
                #expect(player.score == initial)
            } else {
                #expect(player.score == initial + GameEngine.pointsForWin)
            }
        }
    }

    // MARK: Voting & scoring

    @Test("Votar al infiltrado lo elimina y suma puntos a los inocentes")
    func votingEliminatesInfiltratorAndAwardsInnocents() throws {
        let engine = GameEngine()
        engine.setImpostorCount(1)
        #expect(engine.startRound())

        let infiltrator = try #require(engine.assignments.first(where: { $0.isImpostor }))
        advanceToVoting(engine)

        let before = Dictionary(uniqueKeysWithValues: engine.players.map { ($0.id, $0.score) })
        var guardCounter = 0

        while engine.phase == .voting, guardCounter < 20 {
            let voter = try #require(engine.currentVoter)
            let targetId: UUID
            if voter.id == infiltrator.playerId {
                targetId = try #require(engine.validVoteTargets(for: voter).first?.id)
            } else {
                targetId = infiltrator.playerId
            }
            #expect(engine.castVote(targetId: targetId))
            guardCounter += 1
        }

        #expect(guardCounter == engine.players.count)
        #expect(engine.phase == .result)

        let outcome = try #require(engine.roundOutcome)
        #expect(outcome.eliminatedPlayerIds == [infiltrator.playerId])
        #expect(outcome.targetWasInfiltrator)
        #expect(outcome.winner == .innocents)
        #expect(outcome.scoringPlayerIds.count == engine.players.count - 1)

        for player in engine.players {
            let initial = before[player.id] ?? 0
            if player.id == infiltrator.playerId {
                #expect(player.score == initial)
            } else {
                #expect(player.score == initial + GameEngine.pointsForWin)
            }
        }
    }

    @Test("Si cae un inocente, los infiltrados suman puntos")
    func votingInnocentAwardsInfiltrators() throws {
        let engine = GameEngine()
        engine.setImpostorCount(1)
        #expect(engine.startRound())

        let innocent = try #require(engine.assignments.first(where: { !$0.isImpostor }))
        let infiltratorIds = Set(engine.assignments.filter(\.isImpostor).map(\.playerId))
        advanceToVoting(engine)

        let before = Dictionary(uniqueKeysWithValues: engine.players.map { ($0.id, $0.score) })
        var guardCounter = 0

        while engine.phase == .voting, guardCounter < 20 {
            let voter = try #require(engine.currentVoter)
            let targetId: UUID
            if voter.id == innocent.playerId {
                targetId = try #require(engine.validVoteTargets(for: voter).first?.id)
            } else {
                targetId = innocent.playerId
            }
            #expect(engine.castVote(targetId: targetId))
            guardCounter += 1
        }

        #expect(engine.phase == .result)
        let outcome = try #require(engine.roundOutcome)
        #expect(outcome.eliminatedPlayerIds == [innocent.playerId])
        #expect(!outcome.targetWasInfiltrator)
        #expect(outcome.winner == .infiltrators)
        #expect(Set(outcome.scoringPlayerIds) == infiltratorIds)

        for player in engine.players {
            let initial = before[player.id] ?? 0
            if infiltratorIds.contains(player.id) {
                #expect(player.score == initial + GameEngine.pointsForWin)
            } else {
                #expect(player.score == initial)
            }
        }
    }

    @Test("Un voto inválido o auto-voto no se registra")
    func invalidVoteIsRejected() throws {
        let engine = GameEngine()
        #expect(engine.startRound())
        advanceToVoting(engine)

        let voter = try #require(engine.currentVoter)
        #expect(!engine.castVote(targetId: voter.id))
        #expect(engine.votes.isEmpty)
        #expect(engine.currentVoterIndex == 0)

        let validTarget = try #require(engine.currentVoteTargets.first)
        #expect(engine.castVote(targetId: validTarget.id))
        #expect(engine.votes.count == 1)
        #expect(engine.currentVoterIndex == 1)
    }

    // MARK: Impostor clue mode

    @Test("Modo a ciegas deja a los infiltrados sin palabra y con isBlind")
    func blindImpostorsGetNoWord() throws {
        let engine = GameEngine()
        engine.setImpostorCount(1)
        engine.setImpostorClueMode(.blind)
        #expect(engine.impostorClueMode == .blind)

        #expect(engine.startRound())
        let pair = try #require(engine.roundWordPair)
        let impostors = engine.assignments.filter(\.isImpostor)
        let civilians = engine.assignments.filter { !$0.isImpostor }

        #expect(impostors.count == 1)
        #expect(impostors.allSatisfy { $0.isImpostor && $0.isBlind && $0.word.isEmpty })
        #expect(civilians.count == engine.players.count - 1)
        #expect(civilians.allSatisfy { !$0.isBlind && !$0.word.isEmpty && $0.word == pair.civilianWord })
    }

    @Test("Modo a ciegas también aplica a la pareja infiltrada")
    func blindInfiltratedCoupleGetsNoWord() throws {
        let engine = GameEngine()
        engine.setMode(.couples)
        engine.setImpostorClueMode(.blind)
        #expect(engine.startRound())

        let pair = try #require(engine.roundWordPair)
        let impostors = engine.assignments.filter(\.isImpostor)
        let civilians = engine.assignments.filter { !$0.isImpostor }

        #expect(impostors.count == 2)
        #expect(impostors.allSatisfy { $0.isBlind && $0.word.isEmpty })
        #expect(civilians.count == engine.players.count - 2)
        #expect(civilians.allSatisfy { !$0.isBlind && $0.word == pair.civilianWord })
    }

    @Test("Modo palabra parecida mantiene isBlind en false y reparte la palabra infiltrada")
    func similarWordImpostorsAreNotBlind() throws {
        let engine = GameEngine()
        #expect(engine.impostorClueMode == .similarWord)
        #expect(engine.startRound())

        let pair = try #require(engine.roundWordPair)
        let impostors = engine.assignments.filter(\.isImpostor)
        #expect(!impostors.isEmpty)
        #expect(impostors.allSatisfy { !$0.isBlind && $0.word == pair.impostorWord })
        #expect(engine.assignments.filter { !$0.isImpostor }.allSatisfy { !$0.isBlind })
    }

    // MARK: Rematch & scoreboard

    @Test("playAgainSameTable conserva jugadores, parejas y marcador y elige otra pareja")
    func playAgainSameTableKeepsTableAndScores() throws {
        let engine = GameEngine()
        engine.setImpostorCount(1)
        #expect(engine.startRound())
        let firstPair = try #require(engine.roundWordPair)

        let infiltrator = try #require(engine.assignments.first(where: { $0.isImpostor }))
        advanceToVoting(engine)

        var guardCounter = 0
        while engine.phase == .voting, guardCounter < 20 {
            let voter = try #require(engine.currentVoter)
            let targetId: UUID
            if voter.id == infiltrator.playerId {
                targetId = try #require(engine.validVoteTargets(for: voter).first?.id)
            } else {
                targetId = infiltrator.playerId
            }
            #expect(engine.castVote(targetId: targetId))
            guardCounter += 1
        }

        #expect(engine.phase == .result)
        #expect(engine.players.contains { $0.score > 0 })
        #expect(engine.hasAccumulatedScores)

        let playersBefore = engine.players
        let couplesBefore = engine.couples
        let roundBefore = engine.roundNumber

        #expect(engine.playAgainSameTable())

        #expect(engine.phase == .reveal)
        #expect(engine.roundNumber == roundBefore + 1)
        #expect(engine.players == playersBefore)
        #expect(engine.couples == couplesBefore)
        #expect(engine.players.contains { $0.score > 0 })
        #expect(engine.assignments.count == engine.players.count)
        #expect(Set(engine.assignments.map(\.playerId)) == Set(engine.players.map(\.id)))
        #expect(engine.votes.isEmpty)
        #expect(engine.roundOutcome == nil)
        #expect(engine.currentRevealIndex == 0)
        #expect(engine.currentSpeakerIndex == 0)

        let secondPair = try #require(engine.roundWordPair)
        #expect(secondPair.id != firstPair.id)
        #expect(engine.usedPairIds == Set([firstPair.id, secondPair.id]))
    }

    @Test("El motor no repite pareja hasta agotar el mazo y solo entonces reinicia usedPairIds")
    func engineExhaustsDeckBeforeRepeating() throws {
        let engine = GameEngine()
        let deck = engine.selectedDeck
        #expect(deck.pairs.count >= 3)

        var seen = Set<UUID>()
        var lastPairId: UUID?
        for _ in 0..<deck.pairs.count {
            #expect(engine.startRound())
            let pair = try #require(engine.roundWordPair)
            seen.insert(pair.id)
            lastPairId = pair.id
            engine.returnToLobby()
        }

        #expect(seen == Set(deck.pairs.map(\.id)))
        #expect(engine.usedPairIds == seen)
        #expect(engine.players.allSatisfy { $0.score == 0 })

        let previousPairId = try #require(lastPairId)
        #expect(engine.startRound())
        let nextPair = try #require(engine.roundWordPair)
        #expect(nextPair.id != previousPairId)
        #expect(engine.usedPairIds == Set([nextPair.id]))
    }

    @Test("Reiniciar marcador pone los puntos a cero sin tocar jugadores ni parejas")
    func resetScoresClearsPointsOnly() throws {
        let engine = GameEngine()
        engine.setMode(.couples)
        #expect(engine.startRound())

        let infiltrator = try #require(engine.assignments.first(where: { $0.isImpostor }))
        let infiltratedCouple = try #require(engine.couple(forPlayer: infiltrator.playerId))
        advanceToVoting(engine)

        var guardCounter = 0
        while engine.phase == .voting, guardCounter < 20 {
            let voter = try #require(engine.currentVoter)
            let targetId: UUID
            if engine.couple(forPlayer: voter.id)?.id == infiltratedCouple.id {
                targetId = try #require(engine.validVoteTargets(for: voter).first?.id)
            } else {
                targetId = infiltratedCouple.id
            }
            #expect(engine.castVote(targetId: targetId))
            guardCounter += 1
        }

        #expect(engine.phase == .result)
        #expect(engine.hasAccumulatedScores)

        let namesBefore = engine.players.map(\.name)
        let couplesBefore = engine.couples
        #expect(engine.resetScores())

        #expect(!engine.hasAccumulatedScores)
        #expect(engine.players.allSatisfy { $0.score == 0 })
        #expect(engine.players.map(\.name) == namesBefore)
        #expect(engine.couples == couplesBefore)
        #expect(!engine.resetScores())
    }

    // MARK: Custom decks

    @Test("Crear un mazo propio con 3 parejas lo añade al motor y se puede seleccionar y borrar")
    func customDeckCreationAndEngineAddition() throws {
        var draft = CustomDeckDraft()
        draft.title = "  Nuestra   oficina  "
        draft.pairs[0].civilianWord = "Café"
        draft.pairs[0].impostorWord = "Té"
        draft.pairs[0].hint = "Bebida caliente"
        draft.pairs[1].civilianWord = "Reunión"
        draft.pairs[1].impostorWord = "Videollamada"
        draft.pairs[2].civilianWord = "  Jefe "
        draft.pairs[2].impostorWord = "Coordinador"

        let deck = try draft.build().get()
        #expect(deck.isCustom)
        #expect(deck.title == "Nuestra oficina")
        #expect(deck.pairs.count == 3)
        #expect(deck.pairs[0].hint == "Bebida caliente")
        #expect(deck.pairs[2].civilianWord == "Jefe")
        #expect(deck.pairs[2].hint == CustomDeckDraft.fallbackHint)

        let engine = GameEngine()
        let initialCount = engine.decks.count
        #expect(initialCount == WordDeck.builtInDecks.count)

        #expect(engine.addCustomDeck(deck))
        #expect(engine.decks.count == initialCount + 1)
        #expect(engine.decks.contains(deck))
        #expect(engine.selectedDeckID == deck.id)
        #expect(engine.selectedDeck == deck)
        #expect(engine.canStartRound)

        #expect(engine.startRound())
        let firstPair = try #require(engine.roundWordPair)
        #expect(deck.pairs.contains(firstPair))

        // Built-in decks cannot be removed; custom decks can.
        #expect(!engine.removeCustomDeck(id: WordDeck.builtInDecks[0].id))
        engine.returnToLobby()
        #expect(engine.removeCustomDeck(id: deck.id))
        #expect(engine.decks.count == initialCount)
        #expect(!engine.decks.contains(deck))
        #expect(engine.selectedDeckID == WordDeck.builtInDecks[0].id)
        #expect(!engine.removeCustomDeck(id: deck.id))
    }

    @Test("El borrador de mazo propio valida título, parejas incompletas y mínimo de 3")
    func customDeckDraftValidation() throws {
        var draft = CustomDeckDraft()
        #expect(draft.pairs.count == 3)
        #expect(draft.build() == .failure(.emptyTitle))

        draft.title = "Mazo corto"
        #expect(draft.build() == .failure(.notEnoughPairs(current: 0, minimum: 3)))

        draft.pairs[0].civilianWord = "Sol"
        #expect(draft.build() == .failure(.incompletePair(position: 1)))

        draft.pairs[0].impostorWord = "Luna"
        draft.pairs[1].civilianWord = "Playa"
        draft.pairs[1].impostorWord = "Piscina"
        #expect(draft.build() == .failure(.notEnoughPairs(current: 2, minimum: 3)))

        draft.pairs[2].civilianWord = "Perro"
        draft.pairs[2].impostorWord = "Gato"
        let deck = try draft.build().get()
        #expect(deck.pairs.count == 3)
        #expect(deck.pairs.allSatisfy { !$0.civilianWord.isEmpty && !$0.impostorWord.isEmpty })
    }

    @Test("Los mazos propios se guardan en disco y sobreviven al reinicio")
    func customDeckStorePersistsLocally() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("infiltrado-tests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let fileURL = directory.appendingPathComponent("custom-decks.json")

        let store = CustomDeckStore(fileURL: fileURL)
        #expect(store.decks.isEmpty)

        let deck = try makeSampleCustomDeck()
        #expect(store.add(deck))
        #expect(store.decks == [deck])
        await store.flushPendingWrites()
        #expect(FileManager.default.fileExists(atPath: fileURL.path))

        let reloaded = CustomDeckStore(fileURL: fileURL)
        #expect(reloaded.decks == [deck])

        #expect(reloaded.remove(id: deck.id))
        await reloaded.flushPendingWrites()
        let emptyReload = CustomDeckStore(fileURL: fileURL)
        #expect(emptyReload.decks.isEmpty)
    }

    @Test("CloudKitDeckService pagina por cursor hasta agotar páginas y deduplica por id")
    func cloudKitCommunityDecksPaginateByCursor() async throws {
        var requestedPages: [Int] = []
        let pages: [[WordDeck]] = [
            [WordDeck(id: "community.c", title: "Cocina", subtitle: "", iconName: "fork.knife", pairs: [WordPair(civilianWord: "Pan", impostorWord: "Bollo", hint: "Horno")])],
            [WordDeck(id: "community.a", title: "Aula", subtitle: "", iconName: "book.fill", pairs: [WordPair(civilianWord: "Libro", impostorWord: "Cuaderno", hint: "Papel")])],
            [WordDeck(id: "community.b", title: "Barco", subtitle: "", iconName: "sailboat.fill", pairs: [WordPair(civilianWord: "Timón", impostorWord: "Volante", hint: "Dirección")]),
             WordDeck(id: "community.a", title: "Aula", subtitle: "", iconName: "book.fill", pairs: [WordPair(civilianWord: "Libro", impostorWord: "Cuaderno", hint: "Papel")])]
        ]
        let service = CloudKitDeckService(fetchPageHandler: { pageIndex in
            requestedPages.append(pageIndex)
            let decks = pages[pageIndex]
            return CloudKitDeckService.CommunityDeckPage(decks: decks, hasMore: pageIndex < pages.count - 1)
        })

        let decks = await service.fetchCommunityDecks()
        #expect(requestedPages == [0, 1, 2])
        #expect(decks.map(\.id) == ["community.a", "community.b", "community.c"])
        #expect(service.state == .loaded(3))
    }

    @Test("CloudKitDeckService respeta el tope de páginas para no truncar ni desbordar")
    func cloudKitCommunityDecksStopsAtPageCap() async throws {
        var requestedPages: [Int] = []
        let service = CloudKitDeckService(fetchPageHandler: { pageIndex in
            requestedPages.append(pageIndex)
            let deck = WordDeck(
                id: "community.page.\(pageIndex)",
                title: "Página \(pageIndex)",
                subtitle: "",
                iconName: "square.grid.2x2.fill",
                pairs: [WordPair(civilianWord: "Uno", impostorWord: "Dos", hint: "Número")]
            )
            return CloudKitDeckService.CommunityDeckPage(decks: [deck], hasMore: true)
        })

        let decks = await service.fetchCommunityDecks()
        #expect(requestedPages.count == CloudKitDeckService.maxCommunityPages)
        #expect(requestedPages.first == 0)
        #expect(requestedPages.last == CloudKitDeckService.maxCommunityPages - 1)
        #expect(decks.count == CloudKitDeckService.maxCommunityPages)
        #expect(service.state == .loaded(CloudKitDeckService.maxCommunityPages))
    }

    @Test("CloudKitDeckService marca no disponible si la paginación falla")
    func cloudKitCommunityDecksFailureIsSoft() async throws {
        struct PaginationFailure: Error {}
        let service = CloudKitDeckService(fetchPageHandler: { _ in
            throw PaginationFailure()
        })
        let decks = await service.fetchCommunityDecks()
        #expect(decks.isEmpty)
        guard case .unavailable = service.state else {
            Issue.record("Se esperaba estado .unavailable tras un fallo de paginación.")
            return
        }
    }

    @Test("CustomDeckStore coalesce escrituras y conserva el orden de los mazos")
    func customDeckStoreFlushCoalescesWrites() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("infiltrado-tests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let fileURL = directory.appendingPathComponent("custom-decks.json")

        let store = CustomDeckStore(fileURL: fileURL)
        let deck = try makeSampleCustomDeck()
        var second = deck
        second = WordDeck(
            id: "custom.segundo",
            title: "Segundo",
            subtitle: "",
            iconName: "square.and.pencil",
            pairs: deck.pairs
        )

        #expect(store.add(deck))
        #expect(store.add(second))
        #expect(store.decks == [deck, second])

        await store.flushPendingWrites()
        let reloaded = CustomDeckStore(fileURL: fileURL)
        #expect(reloaded.decks == [deck, second])

        #expect(store.remove(id: deck.id))
        await store.flushPendingWrites()
        let afterRemove = CustomDeckStore(fileURL: fileURL)
        #expect(afterRemove.decks == [second])
    }

    @Test("CloudKitDeckService guarda en iCloud cuando está disponible y falla en silencio si no")
    func cloudKitCustomDeckSaveAndFallback() async throws {
        let deck = try makeSampleCustomDeck()

        let unavailable = CloudKitDeckService(saveHandler: { _ in false })
        #expect(await unavailable.saveCustomDeck(deck) == false)
        #expect(unavailable.state == .idle)

        var received: WordDeck?
        var calls = 0
        let available = CloudKitDeckService(saveHandler: { saved in
            calls += 1
            received = saved
            return true
        })
        #expect(await available.saveCustomDeck(deck))
        #expect(received == deck)
        #expect(calls == 1)

        let invalidDeck = WordDeck(
            id: "custom.invalid",
            title: "Sin parejas",
            subtitle: "",
            iconName: "square.and.pencil",
            pairs: []
        )
        #expect(await available.saveCustomDeck(invalidDeck) == false)
        #expect(calls == 1)

        let payload = try #require(CloudKitDeckService.encode(deck))
        let decoded = try JSONDecoder().decode(WordDeck.self, from: Data(payload.utf8))
        #expect(decoded == deck)
    }

    @Test("Guardar un mazo desde el lobby lo añade al motor, lo persiste y lo replica en iCloud")
    func lobbyViewModelSavesCustomDeckEverywhere() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("infiltrado-lobby-tests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let fileURL = directory.appendingPathComponent("custom-decks.json")

        let store = CustomDeckStore(fileURL: fileURL)
        var synced: [WordDeck] = []
        let cloudKit = CloudKitDeckService(saveHandler: { deck in
            synced.append(deck)
            return false // Simulator/offline: iCloud unavailable, fallback must stay silent
        })
        let engine = GameEngine()
        let viewModel = LobbyViewModel(engine: engine, cloudKit: cloudKit, customDeckStore: store)

        let deck = try makeSampleCustomDeck()
        #expect(viewModel.saveCustomDeck(deck))
        #expect(engine.decks.contains(deck))
        #expect(engine.selectedDeckID == deck.id)
        #expect(store.decks == [deck])

        await viewModel.pendingCloudSync?.value
        #expect(synced == [deck])
        #expect(cloudKit.state == .idle)

        await store.flushPendingWrites()
        let reloaded = CustomDeckStore(fileURL: fileURL)
        #expect(reloaded.decks == [deck])

        viewModel.deleteCustomDeck(deck.id)
        #expect(!engine.decks.contains(deck))
        #expect(engine.selectedDeckID == WordDeck.builtInDecks[0].id)
        #expect(store.decks.isEmpty)

        await store.flushPendingWrites()
        let afterDelete = CustomDeckStore(fileURL: fileURL)
        #expect(afterDelete.decks.isEmpty)
    }

    // MARK: SharePlay deck sync

    @Test("SharePlayMessage .syncDeck codifica y decodifica un mazo propio sin pérdidas")
    func sharePlayMessageSyncDeckRoundTrip() throws {
        let deck = try makeSampleCustomDeck()
        let message = SharePlayMessage.syncDeck(deck)

        let encoded = try JSONEncoder().encode(message)
        let decoded = try JSONDecoder().decode(SharePlayMessage.self, from: encoded)

        #expect(decoded == message)
        guard case .syncDeck(let syncedDeck) = decoded else {
            Issue.record("Se esperaba un mensaje .syncDeck tras decodificar.")
            return
        }
        #expect(syncedDeck == deck)
        #expect(syncedDeck.title == "Oficina")
        #expect(syncedDeck.pairs.count == 3)
        #expect(syncedDeck.isCustom)
    }

    @Test("receiveSyncedDeck añade el mazo una sola vez, lo actualiza por id y lo selecciona si toca")
    func receiveSyncedDeckAddsWithoutDuplicates() throws {
        let engine = GameEngine()
        let initialCount = engine.decks.count
        let deck = try makeSampleCustomDeck()

        #expect(engine.receiveSyncedDeck(deck))
        #expect(engine.decks.count == initialCount + 1)
        #expect(engine.decks.contains(deck))

        // Syncing the same deck again must not create duplicates.
        #expect(engine.receiveSyncedDeck(deck))
        #expect(engine.decks.count == initialCount + 1)
        #expect(engine.decks.filter { $0.id == deck.id }.count == 1)

        // Updating a deck with the same id replaces it in place.
        let updated = WordDeck(
            id: deck.id,
            title: "Oficina v2",
            subtitle: deck.subtitle,
            iconName: deck.iconName,
            pairs: deck.pairs + [WordPair(civilianWord: "Notify", impostorWord: "Recordatorio", hint: "Aviso")]
        )
        #expect(engine.receiveSyncedDeck(updated))
        #expect(engine.decks.count == initialCount + 1)
        #expect(engine.decks.filter { $0.id == deck.id }.count == 1)
        #expect(engine.decks.first(where: { $0.id == deck.id }) == updated)

        // Invalid decks are rejected cleanly.
        let invalid = WordDeck(id: "", title: "", subtitle: "", iconName: "", pairs: [])
        #expect(!engine.receiveSyncedDeck(invalid))
        #expect(engine.decks.count == initialCount + 1)

        // The synced deck can be selected and played.
        engine.selectDeck(id: updated.id)
        #expect(engine.selectedDeckID == updated.id)
        #expect(engine.selectedDeck == updated)
        #expect(engine.canStartRound)
    }

    @Test("LobbyViewModel.addCustomDeck añade el mazo, lo persiste y lo replica en iCloud")
    func lobbyViewModelAddCustomDeck() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("infiltrado-lobby-add-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let fileURL = directory.appendingPathComponent("custom-decks.json")

        let store = CustomDeckStore(fileURL: fileURL)
        var synced: [WordDeck] = []
        let cloudKit = CloudKitDeckService(saveHandler: { deck in
            synced.append(deck)
            return false
        })
        let engine = GameEngine()
        let viewModel = LobbyViewModel(engine: engine, cloudKit: cloudKit, customDeckStore: store)

        let deck = try makeSampleCustomDeck()
        #expect(viewModel.addCustomDeck(deck))
        #expect(engine.decks.contains(deck))
        #expect(engine.selectedDeckID == deck.id)
        #expect(store.decks == [deck])

        await viewModel.pendingCloudSync?.value
        #expect(synced == [deck])
    }

    // MARK: Phase 2 hardening

    @Test("deleteCustomDeck en el lobby borra también el mazo en CloudKit privado")
    func lobbyViewModelDeleteCustomDeckDeletesFromCloudKit() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("infiltrado-lobby-delete-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let fileURL = directory.appendingPathComponent("custom-decks.json")

        let store = CustomDeckStore(fileURL: fileURL)
        var deletedIDs: [String] = []
        let cloudKit = CloudKitDeckService(
            saveHandler: { _ in true },
            deleteHandler: { id in
                deletedIDs.append(id)
                return true
            }
        )
        let engine = GameEngine()
        let viewModel = LobbyViewModel(engine: engine, cloudKit: cloudKit, customDeckStore: store)

        let deck = try makeSampleCustomDeck()
        #expect(viewModel.addCustomDeck(deck))
        await viewModel.pendingCloudSync?.value

        viewModel.deleteCustomDeck(deck.id)
        await viewModel.pendingCloudDelete?.value

        #expect(deletedIDs == [deck.id])
        #expect(!engine.decks.contains(deck))
        #expect(store.decks.isEmpty)
    }

    @Test("Un mazo de CloudKit privado se borra y devuelve false en silencio si falla")
    func cloudKitCustomDeckDeleteAndFallback() async throws {
        var receivedIDs: [String] = []
        let available = CloudKitDeckService(deleteHandler: { id in
            receivedIDs.append(id)
            return true
        })
        #expect(await available.deleteCustomDeck(id: "custom.123"))
        #expect(receivedIDs == ["custom.123"])

        let unavailable = CloudKitDeckService(deleteHandler: { _ in false })
        #expect(await unavailable.deleteCustomDeck(id: "custom.456") == false)
        #expect(await unavailable.deleteCustomDeck(id: "") == false)
    }

    @Test("receiveSyncedDeck rechaza títulos mayores de 80 o más de 200 parejas")
    func receiveSyncedDeckRejectsOversizedDecks() throws {
        let engine = GameEngine()
        let initialCount = engine.decks.count
        let basePair = WordPair(civilianWord: "Café", impostorWord: "Té", hint: "Bebida")

        let longTitle = WordDeck(
            id: "community.long-title",
            title: String(repeating: "a", count: 81),
            subtitle: "",
            iconName: "square.and.pencil",
            pairs: [basePair]
        )
        #expect(!engine.receiveSyncedDeck(longTitle))

        let blankTitle = WordDeck(
            id: "community.blank-title",
            title: "   ",
            subtitle: "",
            iconName: "square.and.pencil",
            pairs: [basePair]
        )
        #expect(!engine.receiveSyncedDeck(blankTitle))

        let tooManyPairs = WordDeck(
            id: "community.too-many-pairs",
            title: "Mazo enorme",
            subtitle: "",
            iconName: "square.and.pencil",
            pairs: Array(repeating: basePair, count: 201)
        )
        #expect(!engine.receiveSyncedDeck(tooManyPairs))

        let longWord = WordDeck(
            id: "community.long-word",
            title: "Palabra larga",
            subtitle: "",
            iconName: "square.and.pencil",
            pairs: [WordPair(civilianWord: String(repeating: "x", count: 61), impostorWord: "Té", hint: "Pista")]
        )
        #expect(!engine.receiveSyncedDeck(longWord))

        let longHint = WordDeck(
            id: "community.long-hint",
            title: "Pista larga",
            subtitle: "",
            iconName: "square.and.pencil",
            pairs: [WordPair(civilianWord: "Café", impostorWord: "Té", hint: String(repeating: "h", count: 121))]
        )
        #expect(!engine.receiveSyncedDeck(longHint))

        #expect(engine.decks.count == initialCount)

        let valid = WordDeck(
            id: "community.valid",
            title: "Mazo válido de la comunidad",
            subtitle: "",
            iconName: "square.and.pencil",
            pairs: Array(repeating: basePair, count: 200)
        )
        #expect(engine.receiveSyncedDeck(valid))
        #expect(engine.decks.count == initialCount + 1)
    }

    @Test("hideCommunityDeck oculta el mazo comunitario de visibleDecks y persiste la ocultación")
    func hideCommunityDeckFiltersVisibleDecks() throws {
        let suiteName = "infiltrado-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let engine = GameEngine()
        let communityDeck = WordDeck(
            id: "community.oficina",
            title: "Oficina pública",
            subtitle: "Comunidad",
            iconName: "briefcase.fill",
            pairs: [
                WordPair(civilianWord: "Café", impostorWord: "Té", hint: "Bebida"),
                WordPair(civilianWord: "Jefe", impostorWord: "Coordinador", hint: "Manda")
            ]
        )
        #expect(engine.receiveSyncedDeck(communityDeck))

        let viewModel = LobbyViewModel(engine: engine, userDefaults: defaults)
        #expect(viewModel.visibleDecks.contains { $0.id == communityDeck.id })

        let reportURL = try #require(viewModel.reportURL(for: communityDeck))
        let reportString = reportURL.absoluteString
        #expect(reportString.hasPrefix("mailto:contact@everfolkstudio.es"))
        #expect(reportString.contains("community.oficina"))
        #expect(reportURL.absoluteString.contains("Oficina"))
        #expect(viewModel.reportURL(for: WordDeck.builtInDecks[0]) == nil)

        viewModel.selectDeck(communityDeck.id)
        #expect(engine.selectedDeckID == communityDeck.id)

        viewModel.hideCommunityDeck(communityDeck.id)
        #expect(!viewModel.visibleDecks.contains { $0.id == communityDeck.id })
        #expect(engine.decks.contains { $0.id == communityDeck.id })
        #expect(engine.selectedDeckID == WordDeck.builtInDecks[0].id)
        #expect(viewModel.hiddenCommunityDeckIDs.contains(communityDeck.id))

        let reloaded = LobbyViewModel(engine: engine, userDefaults: defaults)
        #expect(!reloaded.visibleDecks.contains { $0.id == communityDeck.id })
        #expect(reloaded.hiddenCommunityDeckIDs.contains(communityDeck.id))
    }

    // MARK: Helpers

    private func makeSampleCustomDeck() throws -> WordDeck {
        var draft = CustomDeckDraft()
        draft.title = "Oficina"
        draft.pairs[0].civilianWord = "Café"
        draft.pairs[0].impostorWord = "Té"
        draft.pairs[1].civilianWord = "Reunión"
        draft.pairs[1].impostorWord = "Videollamada"
        draft.pairs[2].civilianWord = "Jefe"
        draft.pairs[2].impostorWord = "Coordinador"
        return try draft.build().get()
    }

    private func advanceToVoting(_ engine: GameEngine) {
        #expect(engine.phase == .reveal)
        for _ in engine.assignments {
            #expect(engine.advanceReveal())
        }
        #expect(engine.phase == .speaking)
        for _ in engine.assignments {
            #expect(engine.advanceSpeaker())
        }
        #expect(engine.phase == .voting)
    }
}
