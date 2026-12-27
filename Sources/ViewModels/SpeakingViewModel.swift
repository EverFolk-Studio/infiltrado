import Foundation
import Observation

@MainActor
@Observable
final class SpeakingViewModel {
    let engine: GameEngine

    init(engine: GameEngine) {
        self.engine = engine
    }

    // MARK: Derived state

    var currentSpeaker: Player? {
        engine.currentSpeaker
    }

    var nextSpeakerName: String? {
        engine.nextSpeaker?.name
    }

    var roundPlayers: [Player] {
        engine.roundPlayers
    }

    var currentIndex: Int {
        engine.currentSpeakerIndex
    }

    var isLastSpeaker: Bool {
        engine.isLastSpeaker
    }

    var currentCoupleName: String? {
        guard let speakerId = currentSpeaker?.id else { return nil }
        return engine.couple(forPlayer: speakerId)?.name
    }

    var isCouplesMode: Bool {
        engine.mode == .couples
    }

    var timeRemaining: Int {
        engine.turnTimeRemaining
    }

    var turnDuration: Int {
        engine.turnDurationSeconds
    }

    var timerProgress: Double {
        guard engine.turnDurationSeconds > 0 else { return 0 }
        let ratio = Double(engine.turnTimeRemaining) / Double(engine.turnDurationSeconds)
        return min(max(ratio, 0), 1)
    }

    var formattedTime: String {
        let minutes = max(engine.turnTimeRemaining, 0) / 60
        let seconds = max(engine.turnTimeRemaining, 0) % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }

    var isTimeUp: Bool {
        engine.isTimerEnabled && engine.turnTimeRemaining == 0
    }

    var showTimer: Bool {
        engine.isTimerEnabled
    }

    var isSharePlayConnected: Bool {
        engine.sharePlay.isConnected
    }

    var participantCount: Int {
        engine.sharePlay.participantCount
    }

    var connectionMode: ConnectionMode {
        engine.connectionMode
    }

    // MARK: Actions

    func advanceTurn() {
        _ = engine.advanceSpeaker()
    }

    func goToVoting() {
        _ = engine.goToVoting()
    }
}
