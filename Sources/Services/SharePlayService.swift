import Combine
import Foundation
import GroupActivities
import Observation

// MARK: - SharePlay activity

struct InfiltradoActivity: GroupActivity, Sendable {
    static var activityIdentifier: String {
        "\(Bundle.main.bundleIdentifier ?? "com.everfolkstudio.infiltrado").shareplay"
    }

    var metadata: GroupActivityMetadata {
        get async {
            var metadata = GroupActivityMetadata()
            metadata.type = .playTogether
            metadata.title = "Infiltrado"
            metadata.subtitle = "Palabras secretas y un infiltrado en la mesa"
            return metadata
        }
    }
}

// MARK: - Wire messages

enum GameAction: Codable, Sendable, Equatable {
    case startRound
    case advanceReveal
    case advanceSpeaker
    case goToVoting
    case castVote(targetId: UUID)
    case returnToLobby
    case setImpostorClueMode(ImpostorClueMode)
    case setVotingEnabled(Bool)
    case skipVotingToResult
    case playAgainSameTable
    case resetScores
}

struct GameSnapshot: Codable, Sendable, Equatable {
    let mode: GameMode
    let players: [Player]
    let couples: [CouplePair]
    let selectedDeckId: String
    let impostorCount: Int
    let impostorClueMode: ImpostorClueMode
    let phase: GamePhase
    let assignments: [RoleAssignment]
    let currentRevealIndex: Int
    let currentSpeakerIndex: Int
    let votes: [Vote]
    let currentVoterIndex: Int
    let roundOutcome: RoundOutcome?
    let roundNumber: Int
    let roundWordPair: WordPair?
    let usedPairIds: Set<UUID>
    let turnDurationSeconds: Int
    let isTimerEnabled: Bool
    let isVotingEnabled: Bool
    let turnTimeRemaining: Int
    let revision: Int

    init(
        mode: GameMode,
        players: [Player],
        couples: [CouplePair],
        selectedDeckId: String,
        impostorCount: Int,
        impostorClueMode: ImpostorClueMode,
        phase: GamePhase,
        assignments: [RoleAssignment],
        currentRevealIndex: Int,
        currentSpeakerIndex: Int,
        votes: [Vote],
        currentVoterIndex: Int,
        roundOutcome: RoundOutcome?,
        roundNumber: Int,
        roundWordPair: WordPair?,
        usedPairIds: Set<UUID>,
        turnDurationSeconds: Int,
        isTimerEnabled: Bool,
        isVotingEnabled: Bool = true,
        turnTimeRemaining: Int,
        revision: Int
    ) {
        self.mode = mode
        self.players = players
        self.couples = couples
        self.selectedDeckId = selectedDeckId
        self.impostorCount = impostorCount
        self.impostorClueMode = impostorClueMode
        self.phase = phase
        self.assignments = assignments
        self.currentRevealIndex = currentRevealIndex
        self.currentSpeakerIndex = currentSpeakerIndex
        self.votes = votes
        self.currentVoterIndex = currentVoterIndex
        self.roundOutcome = roundOutcome
        self.roundNumber = roundNumber
        self.roundWordPair = roundWordPair
        self.usedPairIds = usedPairIds
        self.turnDurationSeconds = turnDurationSeconds
        self.isTimerEnabled = isTimerEnabled
        self.isVotingEnabled = isVotingEnabled
        self.turnTimeRemaining = turnTimeRemaining
        self.revision = revision
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        mode = try c.decode(GameMode.self, forKey: .mode)
        players = try c.decode([Player].self, forKey: .players)
        couples = try c.decode([CouplePair].self, forKey: .couples)
        selectedDeckId = try c.decode(String.self, forKey: .selectedDeckId)
        impostorCount = try c.decode(Int.self, forKey: .impostorCount)
        impostorClueMode = try c.decode(ImpostorClueMode.self, forKey: .impostorClueMode)
        phase = try c.decode(GamePhase.self, forKey: .phase)
        assignments = try c.decode([RoleAssignment].self, forKey: .assignments)
        currentRevealIndex = try c.decode(Int.self, forKey: .currentRevealIndex)
        currentSpeakerIndex = try c.decode(Int.self, forKey: .currentSpeakerIndex)
        votes = try c.decode([Vote].self, forKey: .votes)
        currentVoterIndex = try c.decode(Int.self, forKey: .currentVoterIndex)
        roundOutcome = try c.decodeIfPresent(RoundOutcome.self, forKey: .roundOutcome)
        roundNumber = try c.decode(Int.self, forKey: .roundNumber)
        roundWordPair = try c.decodeIfPresent(WordPair.self, forKey: .roundWordPair)
        usedPairIds = try c.decode(Set<UUID>.self, forKey: .usedPairIds)
        turnDurationSeconds = try c.decode(Int.self, forKey: .turnDurationSeconds)
        isTimerEnabled = try c.decode(Bool.self, forKey: .isTimerEnabled)
        isVotingEnabled = try c.decodeIfPresent(Bool.self, forKey: .isVotingEnabled) ?? true
        turnTimeRemaining = try c.decode(Int.self, forKey: .turnTimeRemaining)
        revision = try c.decode(Int.self, forKey: .revision)
    }
}

enum SharePlayMessage: Codable, Sendable, Equatable {
    case syncDeck(WordDeck)
    case syncRound(GameSnapshot)
    case action(GameAction)
    case requestSnapshot
}

// MARK: - SharePlay transport

/// Owns the `GroupSession` + `GroupSessionMessenger` pair.
/// In Local mode, or on a Simulator without an active FaceTime call, activation fails softly and
/// exposes `.unavailable` so the game continues locally without throwing or blocking play.
@MainActor
@Observable
final class SharePlayService {
    enum Status: Equatable {
        case idle
        case activating
        case waiting
        case connected(participantCount: Int)
        case unavailable(String)

        var isConnected: Bool {
            if case .connected = self { return true }
            return false
        }

        var participantCount: Int {
            if case .connected(let count) = self { return max(count, 1) }
            return 1
        }
    }

    private(set) var status: Status = .idle
    private(set) var isHost: Bool = true
    var shouldPresentSharingSheet: Bool = false

    @ObservationIgnored private var session: GroupSession<InfiltradoActivity>?
    @ObservationIgnored private var messenger: GroupSessionMessenger?
    @ObservationIgnored private var sessionTask: Task<Void, Never>?
    @ObservationIgnored private var messageTask: Task<Void, Never>?
    @ObservationIgnored private var sessionCancellables: Set<AnyCancellable> = []

    @ObservationIgnored var onMessage: ((SharePlayMessage, UUID) -> Void)?
    @ObservationIgnored var onSessionReady: (() -> Void)?
    /// Optional seam used by tests to observe outgoing messages without a live GroupSession.
    @ObservationIgnored var broadcastHandler: (@MainActor (SharePlayMessage) async -> Void)?

    var isConnected: Bool { status.isConnected }
    var participantCount: Int { status.participantCount }

    /// Test seam: puts the transport into a connected state without a live FaceTime session.
    func simulateConnection(isHost: Bool, participantCount: Int = 2) {
        status = .connected(participantCount: max(participantCount, 1))
        self.isHost = isHost
    }

    // MARK: Activation

    func startObservingIfNeeded() {
        beginObservingSessions()
    }

    func activate() async {
        guard !isConnected, status != .activating else { return }
        status = .activating
        beginObservingSessions()

        let activity = InfiltradoActivity()
        let preference = await activity.prepareForActivation()

        switch preference {
        case .activationPreferred:
            do {
                let started = try await activity.activate()
                if started {
                    if !isConnected { status = .waiting }
                } else {
                    status = .unavailable("SharePlay no pudo iniciar la llamada. Puedes jugar en modo local.")
                }
            } catch {
                status = .unavailable("No se pudo iniciar SharePlay. Puedes jugar en modo local.")
            }
        case .activationDisabled:
            // Not currently in an active FaceTime call: present Apple's SharePlay invite sheet.
            #if targetEnvironment(simulator)
            status = .unavailable("En el Simulador no hay FaceTime activo. Puedes probar en modo local.")
            #else
            status = .waiting
            shouldPresentSharingSheet = true
            #endif
        case .cancelled:
            status = .unavailable("Se canceló la llamada de FaceTime. Puedes jugar en modo local.")
        @unknown default:
            status = .unavailable("SharePlay no está disponible ahora mismo. Puedes jugar en modo local.")
        }
    }

    func disconnect() {
        messageTask?.cancel()
        messageTask = nil
        sessionTask?.cancel()
        sessionTask = nil
        sessionCancellables.removeAll()

        let currentSession = session
        session = nil
        messenger = nil
        currentSession?.leave()

        status = .idle
        isHost = true
    }

    // MARK: Session lifecycle

    private func beginObservingSessions() {
        guard sessionTask == nil else { return }
        sessionTask = Task { @MainActor [weak self] in
            for await newSession in InfiltradoActivity.sessions() {
                guard let self else { break }
                self.adopt(newSession)
            }
        }
    }

    private func adopt(_ newSession: GroupSession<InfiltradoActivity>) {
        if let current = session, current.id == newSession.id { return }

        sessionCancellables.removeAll()
        let previous = session
        session = newSession
        previous?.leave()

        newSession.join()
        messenger = GroupSessionMessenger(session: newSession, deliveryMode: .reliable)

        refreshHost(using: newSession.activeParticipants)
        status = .connected(participantCount: max(newSession.activeParticipants.count, 1))

        observe(newSession)
        startReceivingMessages()

        if !isHost {
            let service = self
            Task { await service.broadcast(.requestSnapshot) }
        }
        onSessionReady?()
    }

    private func observe(_ session: GroupSession<InfiltradoActivity>) {
        session.$activeParticipants
            .sink { [weak self] participants in
                let ids = Set(participants.map(\.id))
                Task { @MainActor [weak self] in
                    self?.participantsDidChange(ids)
                }
            }
            .store(in: &sessionCancellables)

        session.$state
            .sink { [weak self] state in
                guard case .invalidated = state else { return }
                Task { @MainActor [weak self] in
                    self?.sessionWasInvalidated()
                }
            }
            .store(in: &sessionCancellables)
    }

    private func participantsDidChange(_ ids: Set<UUID>) {
        guard let session, status.isConnected else { return }
        let wasHost = isHost
        refreshHost(using: ids, localParticipantId: session.localParticipant.id)
        status = .connected(participantCount: max(ids.count, 1))
        if !wasHost, isHost {
            onSessionReady?()
        }
    }

    private func refreshHost(using participants: Set<Participant>) {
        guard let session else {
            isHost = true
            return
        }
        refreshHost(using: Set(participants.map(\.id)), localParticipantId: session.localParticipant.id)
    }

    private func refreshHost(using ids: Set<UUID>, localParticipantId: UUID) {
        guard let lowest = ids.min(by: { $0.uuidString < $1.uuidString }) else {
            isHost = true
            return
        }
        isHost = lowest == localParticipantId
    }

    private func sessionWasInvalidated() {
        messageTask?.cancel()
        messageTask = nil
        sessionCancellables.removeAll()
        session = nil
        messenger = nil
        isHost = true
        status = .unavailable("La sesión de SharePlay finalizó. El juego continúa en modo local.")
    }

    // MARK: Messaging

    private func startReceivingMessages() {
        messageTask?.cancel()
        guard let messenger else { return }
        messageTask = Task { @MainActor [weak self] in
            for await (message, context) in messenger.messages(of: SharePlayMessage.self) {
                guard let self else { break }
                self.onMessage?(message, context.source.id)
            }
        }
    }

    func broadcast(_ message: SharePlayMessage) async {
        if let broadcastHandler {
            await broadcastHandler(message)
            return
        }
        guard let messenger else { return }
        try? await messenger.send(message)
    }

    /// Broadcasts a deck to the room when a SharePlay session is active.
    func broadcastDeck(_ deck: WordDeck) async {
        guard isConnected else { return }
        await broadcast(.syncDeck(deck))
    }
}
