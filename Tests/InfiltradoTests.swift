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

    // MARK: Phase 2B — Timer & turn progression

    @Test("El temporizador de turno cuenta atrás hasta 0 y se reinicia al avanzar de hablante")
    func timerCountsDownExpiresAndResetsOnSpeakerAdvance() async throws {
        let engine = GameEngine(turnDurationSeconds: 1)
        #expect(engine.isTimerEnabled)
        #expect(engine.turnDurationSeconds == 1)
        #expect(engine.turnTimeRemaining == 1)
        advanceToSpeaking(engine)
        #expect(engine.turnTimeRemaining == 1)
        #expect(engine.currentSpeakerIndex == 0)

        await waitUntil { engine.turnTimeRemaining == 0 }
        #expect(engine.turnTimeRemaining == 0)
        #expect(engine.phase == .speaking)
        #expect(engine.currentSpeakerIndex == 0)

        #expect(engine.advanceSpeaker())
        #expect(engine.currentSpeakerIndex == 1)
        #expect(engine.turnTimeRemaining == 1)

        await waitUntil { engine.turnTimeRemaining == 0 }
        #expect(engine.turnTimeRemaining == 0)
        #expect(engine.phase == .speaking)
        #expect(engine.currentSpeakerIndex == 1)
    }

    @Test("El temporizador no corre si está desactivado y se detiene al entrar en votación")
    func timerRespectsDisabledFlagAndStopsInVoting() async throws {
        let disabled = GameEngine(turnDurationSeconds: 1)
        disabled.isTimerEnabled = false
        advanceToSpeaking(disabled)
        try? await Task.sleep(for: .milliseconds(1_200))
        #expect(disabled.turnTimeRemaining == 1)
        #expect(disabled.phase == .speaking)
        let disabledViewModel = SpeakingViewModel(engine: disabled)
        #expect(!disabledViewModel.showTimer)
        #expect(!disabledViewModel.isTimeUp)

        let engine = GameEngine(turnDurationSeconds: 1)
        advanceToSpeaking(engine)
        #expect(engine.goToVoting())
        #expect(engine.phase == .voting)
        let frozenRemaining = engine.turnTimeRemaining
        try? await Task.sleep(for: .milliseconds(1_200))
        #expect(engine.turnTimeRemaining == frozenRemaining)
        #expect(engine.turnTimeRemaining == 1)
    }

    // MARK: Phase 2B — Tie voting

    @Test("Un empate clásico marca wasTie y elimina por orden de mesa")
    func classicTieVoteMarksTieAndEliminatesByTableOrder() throws {
        let engine = GameEngine()
        engine.setImpostorCount(1)
        #expect(engine.startRound())
        advanceToVoting(engine)

        let players = engine.players
        #expect(players.count == 6)
        // Ana↔Luis tied at 2 votes; the rest split their votes.
        let targets = [
            players[1].id, // Ana -> Luis
            players[0].id, // Luis -> Ana
            players[0].id, // Marta -> Ana
            players[1].id, // Carlos -> Luis
            players[5].id, // Sofía -> Diego
            players[4].id  // Diego -> Sofía
        ]
        for (index, targetId) in targets.enumerated() {
            #expect(engine.currentVoter?.id == players[index].id)
            #expect(targetId != engine.currentVoter?.id)
            #expect(engine.castVote(targetId: targetId))
        }

        #expect(engine.phase == .result)
        let outcome = try #require(engine.roundOutcome)
        #expect(outcome.wasTie)
        #expect(outcome.eliminatedTargetId == players[0].id)
        #expect(outcome.eliminatedPlayerIds == [players[0].id])
        #expect(outcome.tallies.prefix(2).map(\.targetId) == [players[0].id, players[1].id])
        #expect(outcome.tallies[0].votes == 2 && outcome.tallies[1].votes == 2)
        #expect(outcome.tallies.suffix(2).allSatisfy { $0.votes == 0 })

        let eliminatedIsInfiltrator = try #require(engine.assignment(for: players[0].id)?.isImpostor)
        #expect(outcome.targetWasInfiltrator == eliminatedIsInfiltrator)
        #expect(outcome.winner == (eliminatedIsInfiltrator ? .innocents : .infiltrators))
        for player in engine.players {
            let assignment = try #require(engine.assignment(for: player.id))
            let shouldScore = eliminatedIsInfiltrator ? !assignment.isImpostor : assignment.isImpostor
            #expect(player.score == (shouldScore ? GameEngine.pointsForWin : 0))
        }
    }

    @Test("Un empate en Parejas elimina a la primera pareja por orden de mesa")
    func couplesTieVoteEliminatesWholePairByTableOrder() throws {
        let engine = GameEngine()
        engine.setMode(.couples)
        #expect(engine.startRound())
        advanceToVoting(engine)

        let couples = engine.couples
        let players = engine.players
        #expect(couples.count == 3)
        // Couples 0 and 1 tie at 3 votes each; eliminate couple 0 (table order).
        let couple0 = couples[0].id
        let couple1 = couples[1].id
        let targets: [UUID] = [
            couple1, // Ana (couple0) -> couple1
            couple1, // Luis (couple0) -> couple1
            couple0, // Marta (couple1) -> couple0
            couple0, // Carlos (couple1) -> couple0
            couple0, // Sofía (couple2) -> couple0
            couple1  // Diego (couple2) -> couple1
        ]
        for (index, targetId) in targets.enumerated() {
            #expect(engine.currentVoter?.id == players[index].id)
            #expect(engine.validVoteTargets(for: engine.currentVoter).contains { $0.id == targetId })
            #expect(engine.castVote(targetId: targetId))
        }

        let outcome = try #require(engine.roundOutcome)
        #expect(outcome.wasTie)
        #expect(outcome.eliminatedTargetId == couple0)
        #expect(Set(outcome.eliminatedPlayerIds) == Set([couples[0].playerAId, couples[0].playerBId]))
        #expect(outcome.eliminatedPlayerIds.count == 2)
        #expect(outcome.tallies.prefix(2).map(\.targetId) == [couple0, couple1])
    }

    // MARK: Phase 2B — Multi-round progression

    @Test("Tres rondas con revancha acumulan marcador y rotan parejas sin repetir")
    func multiRoundRematchesAccumulateScoresAndRotatePairs() throws {
        let engine = GameEngine()
        engine.setImpostorCount(1)
        let deck = engine.selectedDeck
        let deckPairIds = Set(deck.pairs.map(\.id))
        var dealtPairIds = Set<UUID>()
        var expectedScores = Dictionary(uniqueKeysWithValues: engine.players.map { ($0.id, 0) })

        for roundIndex in 0..<3 {
            if roundIndex == 0 {
                #expect(engine.startRound())
            } else {
                #expect(engine.playAgainSameTable())
            }
            #expect(engine.phase == .reveal)
            #expect(engine.roundNumber == roundIndex + 1)
            #expect(engine.assignments.count == engine.players.count)
            #expect(engine.votes.isEmpty)
            #expect(engine.roundOutcome == nil)

            let pair = try #require(engine.roundWordPair)
            #expect(deckPairIds.contains(pair.id))
            #expect(dealtPairIds.insert(pair.id).inserted)
            #expect(engine.usedPairIds == dealtPairIds)

            for player in engine.players {
                #expect(player.score == expectedScores[player.id])
            }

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

            let outcome = try #require(engine.roundOutcome)
            #expect(engine.phase == .result)
            #expect(outcome.targetWasInfiltrator)
            #expect(outcome.winner == .innocents)
            #expect(outcome.scoringPlayerIds.count == engine.players.count - 1)
            for id in outcome.scoringPlayerIds {
                expectedScores[id, default: 0] += GameEngine.pointsForWin
            }
            for player in engine.players {
                #expect(player.score == expectedScores[player.id])
            }
            let expectedTotal = (roundIndex + 1) * GameEngine.pointsForWin * (engine.players.count - 1)
            #expect(engine.players.reduce(0) { $0 + $1.score } == expectedTotal)
        }

        #expect(engine.usedPairIds.count == 3)
        #expect(engine.hasAccumulatedScores)
        #expect(engine.roundNumber == 3)
    }

    // MARK: Phase 2B — ViewModels

    @Test("RevealViewModel gestiona pulsación, revelado único, avance y fin de reparto")
    func revealViewModelStateTransitions() throws {
        let engine = GameEngine()
        engine.isTimerEnabled = false
        #expect(engine.startRound())
        let viewModel = RevealViewModel(engine: engine)
        #expect(viewModel.totalCount == engine.assignments.count)
        #expect(viewModel.currentIndex == 0)
        #expect(viewModel.assignment == engine.currentRevealAssignment)
        #expect(viewModel.currentPlayer?.id == engine.currentRevealAssignment?.playerId)
        #expect(viewModel.roundPlayers.map(\.id) == engine.assignments.map(\.playerId))
        #expect(!viewModel.isCouplesMode)
        #expect(viewModel.partnerName == nil)
        #expect(!viewModel.isPressing && !viewModel.isRevealed)
        #expect(viewModel.revealCount == 0)
        #expect(viewModel.ctaTitle == "Siguiente jugador")
        #expect(viewModel.ctaIcon == "arrow.right")

        viewModel.setPressing(true)
        #expect(viewModel.isPressing)
        viewModel.reveal()
        viewModel.reveal()
        #expect(viewModel.isRevealed)
        #expect(viewModel.revealCount == 1)

        viewModel.setPressing(false)
        #expect(!viewModel.isPressing)
        #expect(!viewModel.isRevealed)
        #expect(viewModel.revealCount == 1)

        for _ in 0..<(engine.assignments.count - 1) {
            viewModel.setPressing(true)
            viewModel.reveal()
            let previousIndex = viewModel.currentIndex
            viewModel.advance()
            #expect(viewModel.currentIndex == previousIndex + 1)
            #expect(!viewModel.isPressing)
            #expect(!viewModel.isRevealed)
            #expect(viewModel.currentPlayer?.id == engine.assignments[previousIndex + 1].playerId)
        }

        #expect(viewModel.isLastPlayer)
        #expect(viewModel.ctaTitle == "Empezar ronda de voz")
        #expect(viewModel.ctaIcon == "mic.fill")
        viewModel.advance()
        #expect(engine.phase == .speaking)
    }

    @Test("RevealViewModel expone pareja y compañero en modo Parejas")
    func revealViewModelCouplesContext() throws {
        let engine = GameEngine()
        engine.isTimerEnabled = false
        engine.setMode(.couples)
        #expect(engine.startRound())
        let viewModel = RevealViewModel(engine: engine)
        let player = try #require(viewModel.currentPlayer)
        #expect(viewModel.isCouplesMode)
        #expect(viewModel.currentCoupleId == engine.couple(forPlayer: player.id)?.id)
        #expect(viewModel.partnerName == engine.currentRevealAssignment?.partnerName)
        #expect(viewModel.partnerName != nil)
    }

    @Test("SpeakingViewModel refleja turno, progreso, formato y acciones de avance")
    func speakingViewModelStateTransitions() throws {
        let engine = GameEngine()
        engine.isTimerEnabled = false
        #expect(engine.startRound())
        for _ in engine.assignments { #expect(engine.advanceReveal()) }
        #expect(engine.phase == .speaking)

        let viewModel = SpeakingViewModel(engine: engine)
        let firstSpeakerId = try #require(engine.assignments.first?.playerId)
        let expectedNextName = engine.nextSpeaker?.name
        #expect(viewModel.currentSpeaker?.id == firstSpeakerId)
        #expect(viewModel.nextSpeakerName == expectedNextName)
        #expect(viewModel.nextSpeakerName != nil)
        #expect(viewModel.currentIndex == 0)
        #expect(!viewModel.isLastSpeaker)
        #expect(viewModel.roundPlayers.map(\.id) == engine.assignments.map(\.playerId))
        #expect(!viewModel.isCouplesMode)
        #expect(viewModel.currentCoupleName == engine.couple(forPlayer: firstSpeakerId)?.name)
        #expect(!viewModel.showTimer)
        #expect(!viewModel.isTimeUp)
        #expect(viewModel.timeRemaining == 45)
        #expect(viewModel.turnDuration == 45)
        #expect(viewModel.timerProgress == 1)
        #expect(viewModel.formattedTime == "00:45")
        #expect(!viewModel.isSharePlayConnected)
        #expect(viewModel.participantCount == 1)
        #expect(viewModel.connectionMode == .local)

        for _ in 0..<(engine.assignments.count - 1) {
            let previousIndex = viewModel.currentIndex
            viewModel.advanceTurn()
            #expect(viewModel.currentIndex == previousIndex + 1)
        }
        #expect(viewModel.isLastSpeaker)
        #expect(viewModel.nextSpeakerName == nil)
        viewModel.goToVoting()
        #expect(engine.phase == .voting)
    }

    @Test("SpeakingViewModel muestra la pareja del hablante en modo Parejas")
    func speakingViewModelCouplesName() throws {
        let engine = GameEngine()
        engine.isTimerEnabled = false
        engine.setMode(.couples)
        #expect(engine.startRound())
        for _ in engine.assignments { #expect(engine.advanceReveal()) }
        let viewModel = SpeakingViewModel(engine: engine)
        let speaker = try #require(viewModel.currentSpeaker)
        #expect(viewModel.isCouplesMode)
        #expect(viewModel.currentCoupleName == engine.couple(forPlayer: speaker.id)?.name)
        #expect(viewModel.currentCoupleName != nil)
    }

    @Test("VotingViewModel cachea candidatos, rechaza selecciones inválidas y confirma votos")
    func votingViewModelSelectionAndTransitions() throws {
        let engine = GameEngine()
        engine.isTimerEnabled = false
        #expect(engine.startRound())
        advanceToVoting(engine)
        let viewModel = VotingViewModel(engine: engine)
        let player = try #require(viewModel.voter)
        #expect(viewModel.voterName == player.name)
        #expect(viewModel.voterNumber == 1)
        #expect(viewModel.voterCount == engine.players.count)
        #expect(viewModel.castVoteCount == 0)
        #expect(!viewModel.isCouplesMode)
        #expect(!viewModel.hasSelection)
        #expect(viewModel.selectedTargetId == nil)

        let candidates = viewModel.candidates
        #expect(candidates.count == engine.players.count - 1)
        #expect(!candidates.contains { $0.id == player.id })
        #expect(viewModel.candidates == candidates)
        #expect(viewModel.candidates.map(\.id) == candidates.map(\.id))

        let selfTarget = VoteTarget(
            id: player.id,
            title: player.name,
            memberIds: [player.id],
            memberNames: [player.name],
            isCouple: false
        )
        let initialPulse = viewModel.selectionPulse
        viewModel.select(selfTarget)
        #expect(viewModel.selectedTargetId == nil)
        #expect(!viewModel.hasSelection)
        #expect(viewModel.selectionPulse == initialPulse)
        #expect(!viewModel.confirmVote())
        #expect(viewModel.castVoteCount == 0)
        #expect(viewModel.confirmationPulse == 0)

        let nextVoterId = engine.players[1].id
        let target = try #require(candidates.first { $0.id == nextVoterId })
        viewModel.select(target)
        #expect(viewModel.selectedTargetId == target.id)
        #expect(viewModel.isSelected(target))
        #expect(viewModel.hasSelection)
        #expect(viewModel.selectionPulse == initialPulse + 1)
        viewModel.select(target)
        #expect(viewModel.selectionPulse == initialPulse + 2)

        #expect(viewModel.confirmVote())
        #expect(viewModel.castVoteCount == 1)
        #expect(viewModel.confirmationPulse == 1)
        #expect(viewModel.selectedTargetId == nil)
        #expect(!viewModel.hasSelection)
        #expect(viewModel.voter?.id == nextVoterId)
        #expect(viewModel.voterNumber == 2)

        // Cache invalidation: the new voter cannot select themselves (the previous target).
        let pulseAfterVote = viewModel.selectionPulse
        viewModel.select(target)
        #expect(viewModel.selectedTargetId == nil)
        #expect(!viewModel.hasSelection)
        #expect(viewModel.selectionPulse == pulseAfterVote)
        #expect(viewModel.candidates.count == engine.players.count - 1)
        #expect(viewModel.candidates != candidates)
        #expect(!viewModel.candidates.contains { $0.id == nextVoterId })
    }

    @Test("VotingViewModel en Parejas excluye la propia pareja y valida el objetivo")
    func votingViewModelCouplesCandidates() throws {
        let engine = GameEngine()
        engine.isTimerEnabled = false
        engine.setMode(.couples)
        #expect(engine.startRound())
        advanceToVoting(engine)
        let viewModel = VotingViewModel(engine: engine)
        let voter = try #require(viewModel.voter)
        let ownCouple = try #require(engine.couple(forPlayer: voter.id))
        #expect(viewModel.isCouplesMode)
        #expect(viewModel.voterCoupleName == ownCouple.name)
        #expect(viewModel.candidates.count == engine.couples.count - 1)
        #expect(viewModel.candidates.allSatisfy { $0.isCouple })
        #expect(!viewModel.candidates.contains { $0.id == ownCouple.id })

        let ownTarget = VoteTarget(
            id: ownCouple.id,
            title: ownCouple.name,
            memberIds: [ownCouple.playerAId, ownCouple.playerBId],
            memberNames: [],
            isCouple: true
        )
        viewModel.select(ownTarget)
        #expect(viewModel.selectedTargetId == nil)
        #expect(!viewModel.hasSelection)

        let validTarget = try #require(viewModel.candidates.first)
        viewModel.select(validTarget)
        #expect(viewModel.hasSelection)
        #expect(viewModel.isSelected(validTarget))
        #expect(viewModel.confirmVote())
        #expect(viewModel.castVoteCount == 1)
        #expect(viewModel.confirmationPulse == 1)
        #expect(viewModel.selectedTargetId == nil)
    }

    @Test("ResultViewModel ordena el marcador, resuelve didScore y revela tras la pausa")
    func resultViewModelScoreboardAndStateTransitions() async throws {
        let engine = GameEngine()
        #expect(engine.startRound())
        let outcome = try voteOutInfiltrator(engine)
        let viewModel = ResultViewModel(engine: engine)

        #expect(viewModel.outcome == outcome)
        #expect(viewModel.roundNumber == 1)
        #expect(!viewModel.isCouplesMode)
        #expect(viewModel.wasInfiltrator)
        #expect(!viewModel.infiltratorsWon)
        #expect(viewModel.pointsAwarded == GameEngine.pointsForWin)
        #expect(viewModel.headline == "¡Infiltrado descubierto!")
        #expect(viewModel.stampText == "ERA INFILTRADO")
        #expect(viewModel.civilianWord == engine.roundWordPair?.civilianWord)
        #expect(viewModel.impostorWord == engine.roundWordPair?.impostorWord)
        #expect(viewModel.tallies == outcome.tallies)
        #expect(viewModel.maxTallyVotes == (outcome.tallies.map(\.votes).max() ?? 1))
        #expect(!viewModel.wasTie)
        #expect(viewModel.eliminatedTitle == engine.player(with: outcome.eliminatedTargetId)?.name)

        let scoringIDs = Set(outcome.scoringPlayerIds)
        let expectedOrder = engine.players.sorted { lhs, rhs in
            if lhs.score == rhs.score {
                return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
            }
            return lhs.score > rhs.score
        }
        let scoreboard = viewModel.scoreboard
        #expect(scoreboard == expectedOrder)
        #expect(viewModel.scoreboard == scoreboard)
        for player in scoreboard {
            #expect(viewModel.didScore(player) == scoringIDs.contains(player.id))
        }
        #expect(scoreboard.first?.score == GameEngine.pointsForWin)
        #expect(scoreboard.last?.score == 0)
        let nonScorer = try #require(engine.players.first { !scoringIDs.contains($0.id) })
        #expect(!viewModel.didScore(nonScorer))

        #expect(!viewModel.isRevealed)
        await viewModel.revealAfterBeat()
        #expect(viewModel.isRevealed)
        await viewModel.revealAfterBeat()
        #expect(viewModel.isRevealed)

        let scoresBeforeRematch = engine.players.map(\.score)
        viewModel.playAgainSameTable()
        #expect(engine.phase == .reveal)
        #expect(engine.roundNumber == 2)
        #expect(engine.players.map(\.score) == scoresBeforeRematch)

        viewModel.returnToLobby()
        #expect(engine.phase == .lobby)
        #expect(viewModel.hasAccumulatedScores)
        viewModel.resetScores()
        #expect(!viewModel.hasAccumulatedScores)
        #expect(engine.players.allSatisfy { $0.score == 0 })
        let alphabetical = engine.players.sorted {
            $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
        #expect(viewModel.scoreboard == alphabetical)
    }

    @Test("ResultViewModel en Parejas presenta a la pareja eliminada y su titular")
    func resultViewModelCouplesPresentation() throws {
        let engine = GameEngine()
        engine.isTimerEnabled = false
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

        let viewModel = ResultViewModel(engine: engine)
        #expect(viewModel.isCouplesMode)
        #expect(viewModel.wasInfiltrator)
        #expect(viewModel.headline == "¡Pareja infiltrada descubierta!")
        #expect(viewModel.stampText == "ERA PAREJA INFILTRADA")
        #expect(viewModel.eliminatedCaption == "PAREJA ELIMINADA")
        #expect(viewModel.eliminatedNames.count == 2)
        #expect(viewModel.eliminatedTitle == infiltratedCouple.name)
        let firstPlayer = try #require(engine.players.first)
        #expect(viewModel.coupleName(for: firstPlayer) == engine.couple(forPlayer: firstPlayer.id)?.name)
    }

    // MARK: Phase 2B — SharePlay round snapshot sync

    @Test("SharePlayMessage.syncRound codifica y decodifica una instantánea completa")
    func sharePlayMessageSyncRoundRoundTrip() throws {
        let host = GameEngine()
        host.isTimerEnabled = false
        #expect(host.startRound())
        let pair = try #require(host.roundWordPair)
        let snapshot = makeSnapshot(
            mode: host.mode,
            players: host.players,
            couples: host.couples,
            selectedDeckId: host.selectedDeckID,
            impostorCount: host.impostorCount,
            impostorClueMode: host.impostorClueMode,
            phase: host.phase,
            assignments: host.assignments,
            currentRevealIndex: host.currentRevealIndex,
            currentSpeakerIndex: host.currentSpeakerIndex,
            votes: host.votes,
            currentVoterIndex: host.currentVoterIndex,
            roundOutcome: host.roundOutcome,
            roundNumber: host.roundNumber,
            roundWordPair: pair,
            usedPairIds: host.usedPairIds,
            turnDurationSeconds: host.turnDurationSeconds,
            isTimerEnabled: host.isTimerEnabled,
            turnTimeRemaining: host.turnTimeRemaining,
            revision: 7
        )
        let message = SharePlayMessage.syncRound(snapshot)
        let encoded = try JSONEncoder().encode(message)
        let decoded = try JSONDecoder().decode(SharePlayMessage.self, from: encoded)
        #expect(decoded == message)
        guard case .syncRound(let decodedSnapshot) = decoded else {
            Issue.record("Se esperaba un mensaje .syncRound tras decodificar.")
            return
        }
        #expect(decodedSnapshot == snapshot)
        #expect(decodedSnapshot.phase == .reveal)
        #expect(decodedSnapshot.roundWordPair == pair)
        #expect(decodedSnapshot.usedPairIds == host.usedPairIds)
        #expect(decodedSnapshot.revision == 7)
    }

    @Test("El anfitrión difunde .syncRound tras mutar e ignora instantáneas entrantes")
    func hostBroadcastsRoundSnapshotAndIgnoresIncomingSync() async throws {
        let service = SharePlayService()
        let engine = GameEngine(sharePlay: service)
        engine.isTimerEnabled = false
        service.simulateConnection(isHost: true, participantCount: 2)
        let recorder = SnapshotRecorder()
        service.broadcastHandler = { message in
            recorder.messages.append(message)
        }

        #expect(engine.startRound())
        await waitUntil { !recorder.messages.isEmpty }
        let firstMessage = try #require(recorder.messages.first)
        guard case .syncRound(let snapshot) = firstMessage else {
            Issue.record("Se esperaba .syncRound tras iniciar la ronda.")
            return
        }
        #expect(snapshot.phase == .reveal)
        #expect(snapshot.roundNumber == 1)
        #expect(snapshot.usedPairIds == engine.usedPairIds)
        #expect(snapshot.roundWordPair == engine.roundWordPair)
        #expect(snapshot.revision == 1)

        engine.returnToLobby()
        #expect(engine.phase == .lobby)
        await waitUntil { recorder.messages.count >= 2 }
        #expect(recorder.messages.count == 2)
        guard case .syncRound(let lobbySnapshot) = recorder.messages[1] else {
            Issue.record("Se esperaba .syncRound al volver al lobby.")
            return
        }
        #expect(lobbySnapshot.phase == .lobby)
        #expect(lobbySnapshot.revision == 2)

        service.onMessage?(.syncRound(snapshot), UUID())
        #expect(engine.phase == .lobby)
        #expect(engine.roundNumber == lobbySnapshot.roundNumber)
    }

    @Test("El cliente aplica GameSnapshot, resuelve mazo pendiente y reinicia el temporizador")
    func clientAppliesRoundSnapshotAndResolvesPendingDeck() async throws {
        let service = SharePlayService()
        let client = GameEngine(sharePlay: service)
        let deck = try makeSampleCustomDeck()
        let players = client.players
        let eliminatedPlayer = try #require(players.last)
        let pair = WordPair(civilianWord: "Avión", impostorWord: "Tren", hint: "Viaje")
        let assignments = players.enumerated().map { index, player in
            RoleAssignment(
                playerId: player.id,
                isImpostor: index == players.count - 1,
                word: index == players.count - 1 ? pair.impostorWord : pair.civilianWord,
                partnerName: nil
            )
        }
        let scoredPlayers = players.enumerated().map { index, player in
            var updated = player
            if index < players.count - 1 {
                updated.score = GameEngine.pointsForWin
            }
            return updated
        }
        let scoringIds = scoredPlayers.dropLast().map(\.id)
        let outcome = RoundOutcome(
            eliminatedTargetId: eliminatedPlayer.id,
            eliminatedPlayerIds: [eliminatedPlayer.id],
            targetWasInfiltrator: true,
            winner: .innocents,
            pointsAwarded: GameEngine.pointsForWin,
            scoringPlayerIds: scoringIds,
            tallies: [
                VoteTally(targetId: eliminatedPlayer.id, targetName: eliminatedPlayer.name, votes: 5)
            ],
            wasTie: false
        )
        let resultSnapshot = makeSnapshot(
            mode: .classic,
            players: scoredPlayers,
            couples: client.couples,
            selectedDeckId: deck.id,
            impostorClueMode: .blind,
            phase: .result,
            assignments: assignments,
            currentRevealIndex: 3,
            currentSpeakerIndex: 2,
            votes: [Vote(voterId: players[0].id, targetId: eliminatedPlayer.id)],
            currentVoterIndex: 4,
            roundOutcome: outcome,
            roundNumber: 3,
            roundWordPair: pair,
            usedPairIds: [pair.id],
            turnDurationSeconds: 30,
            isTimerEnabled: true,
            turnTimeRemaining: 99,
            revision: 9
        )

        // Disconnected clients ignore snapshots entirely.
        client.apply(resultSnapshot)
        #expect(client.phase == .lobby)
        #expect(client.roundNumber == 0)

        service.simulateConnection(isHost: false, participantCount: 2)
        service.onMessage?(.syncRound(resultSnapshot), UUID())
        #expect(client.phase == .result)
        #expect(client.players == scoredPlayers)
        #expect(client.assignments == assignments)
        #expect(client.roundOutcome == outcome)
        #expect(client.impostorClueMode == .blind)
        #expect(client.roundNumber == 3)
        #expect(client.roundWordPair == pair)
        #expect(client.usedPairIds == [pair.id])
        #expect(client.votes == resultSnapshot.votes)
        #expect(client.currentVoterIndex == 4)
        #expect(client.currentRevealIndex == 3)
        #expect(client.currentSpeakerIndex == 2)
        #expect(client.turnDurationSeconds == 30)
        #expect(client.turnTimeRemaining == 30)
        #expect(client.selectedDeckID != deck.id)
        #expect(!client.decks.contains(deck))

        service.onMessage?(.syncDeck(deck), UUID())
        #expect(client.selectedDeckID == deck.id)
        #expect(client.decks.contains(deck))

        // A speaking snapshot restarts the host-driven timer on the client.
        let speakingSnapshot = makeSnapshot(
            mode: .classic,
            players: scoredPlayers,
            couples: client.couples,
            selectedDeckId: deck.id,
            phase: .speaking,
            assignments: assignments,
            currentRevealIndex: 0,
            currentSpeakerIndex: 0,
            roundNumber: 4,
            roundWordPair: pair,
            turnDurationSeconds: 1,
            isTimerEnabled: true,
            turnTimeRemaining: 1,
            revision: 10
        )
        client.apply(speakingSnapshot)
        #expect(client.phase == .speaking)
        #expect(client.turnTimeRemaining == 1)
        await waitUntil { client.turnTimeRemaining == 0 }
        #expect(client.turnTimeRemaining == 0)
        #expect(client.phase == .speaking)
    }

    // MARK: Phase 2B — CloudKit pagination & off-main persistence

    @Test("CloudKitDeckService pagina hasta 500 mazos comunitarios y corta en el tope de páginas")
    func cloudKitCommunityDecksScalesToFiveHundredDecks() async throws {
        var requestedPages: [Int] = []
        let service = CloudKitDeckService(fetchPageHandler: { pageIndex in
            requestedPages.append(pageIndex)
            let decks = (0..<CloudKitDeckService.communityPageSize).map { offset in
                let number = pageIndex * CloudKitDeckService.communityPageSize + offset
                return WordDeck(
                    id: String(format: "community.%03d", number),
                    title: String(format: "Mazo %03d", number),
                    subtitle: "",
                    iconName: "square.grid.2x2.fill",
                    pairs: [WordPair(civilianWord: "Uno", impostorWord: "Dos", hint: "Número")]
                )
            }
            return CloudKitDeckService.CommunityDeckPage(decks: decks, hasMore: true)
        })

        let decks = await service.fetchCommunityDecks()
        #expect(CloudKitDeckService.communityPageSize == 50)
        #expect(CloudKitDeckService.maxCommunityPages == 10)
        #expect(requestedPages == Array(0..<10))
        #expect(decks.count == 500)
        #expect(Set(decks.map(\.id)).count == 500)
        #expect(service.state == .loaded(500))
        #expect(decks.first?.id == "community.000")
        #expect(decks.last?.id == "community.499")
    }

    @Test("CustomDeckStore coalesce mutaciones, vacía la cola al hacer flush y tolera JSON corrupto")
    func customDeckStoreFlushHandlesRapidMutationsAndCorruption() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("infiltrado-tests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let fileURL = directory.appendingPathComponent("custom-decks.json")

        let store = CustomDeckStore(fileURL: fileURL)
        let base = try makeSampleCustomDeck()
        let decks = (0..<8).map { index in
            WordDeck(
                id: "custom.\(index)",
                title: "Mazo \(index)",
                subtitle: "",
                iconName: "square.and.pencil",
                pairs: base.pairs
            )
        }
        for deck in decks {
            #expect(store.add(deck))
        }
        let updated = WordDeck(
            id: decks[0].id,
            title: "Mazo 0 actualizado",
            subtitle: "",
            iconName: "square.and.pencil",
            pairs: base.pairs
        )
        #expect(store.add(updated))
        #expect(store.remove(id: decks[7].id))
        let invalid = WordDeck(id: "custom.invalid", title: "", subtitle: "", iconName: "", pairs: base.pairs)
        #expect(!store.add(invalid))
        #expect(!store.remove(id: "custom.unknown"))

        await store.flushPendingWrites()
        await store.flushPendingWrites()
        let expected = [updated] + Array(decks[1..<7])
        #expect(store.decks == expected)
        let reloaded = CustomDeckStore(fileURL: fileURL)
        #expect(reloaded.decks == expected)

        try Data("{ not json".utf8).write(to: fileURL)
        let corrupted = CustomDeckStore(fileURL: fileURL)
        #expect(corrupted.decks.isEmpty)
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

    private func advanceToSpeaking(_ engine: GameEngine) {
        #expect(engine.startRound())
        #expect(engine.phase == .reveal)
        for _ in engine.assignments {
            #expect(engine.advanceReveal())
        }
        #expect(engine.phase == .speaking)
    }

    @discardableResult
    private func voteOutInfiltrator(_ engine: GameEngine) throws -> RoundOutcome {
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
        return try #require(engine.roundOutcome)
    }

    private func waitUntil(
        timeout: TimeInterval = 3,
        condition: @MainActor () -> Bool
    ) async {
        let deadline = Date().addingTimeInterval(timeout)
        while !condition(), Date() < deadline {
            try? await Task.sleep(for: .milliseconds(20))
        }
    }

    private func makeSnapshot(
        mode: GameMode = .classic,
        players: [Player],
        couples: [CouplePair],
        selectedDeckId: String,
        impostorCount: Int = 1,
        impostorClueMode: ImpostorClueMode = .similarWord,
        phase: GamePhase,
        assignments: [RoleAssignment],
        currentRevealIndex: Int = 0,
        currentSpeakerIndex: Int = 0,
        votes: [Vote] = [],
        currentVoterIndex: Int = 0,
        roundOutcome: RoundOutcome? = nil,
        roundNumber: Int = 1,
        roundWordPair: WordPair? = nil,
        usedPairIds: Set<UUID> = [],
        turnDurationSeconds: Int = 45,
        isTimerEnabled: Bool = false,
        turnTimeRemaining: Int = 45,
        revision: Int = 1
    ) -> GameSnapshot {
        GameSnapshot(
            mode: mode,
            players: players,
            couples: couples,
            selectedDeckId: selectedDeckId,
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
}

@MainActor
private final class SnapshotRecorder {
    var messages: [SharePlayMessage] = []
}
