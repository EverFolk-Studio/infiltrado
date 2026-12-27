import Foundation
import Observation

// MARK: - 1‑second turn countdown controller
// Decouples the timer task from GameEngine so the engine only
// delegates startTimer / stopTimer / tick‑callback logic.

@MainActor
@Observable
final class TurnTimerController {
    // MARK: - Observable state

    var isTimerEnabled: Bool = true
    var turnDurationSeconds: Int = 45
    var turnTimeRemaining: Int = 45

    // MARK: - Private state

    @ObservationIgnored private var timerTask: Task<Void, Never>?

    // MARK: - Continuation predicate

    private let shouldContinue: @MainActor () -> Bool

    // MARK: - Init

    init(shouldContinue: @MainActor @escaping () -> Bool = { true }) {
        self.shouldContinue = shouldContinue
    }

    // MARK: - Public API

    func start() {
        stop()
        guard turnTimeRemaining > 0, shouldContinue() else { return }
        timerTask = Task { [weak self] in
            guard let self else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled else { break }
                guard self.shouldContinue() else { break }
                guard self.turnTimeRemaining > 0 else { break }
                self.turnTimeRemaining -= 1
                if self.turnTimeRemaining == 0 { break }
            }
        }
    }

    func stop() {
        timerTask?.cancel()
        timerTask = nil
    }

    func reset() {
        stop()
        turnTimeRemaining = turnDurationSeconds
    }
}