import Foundation
import Observation

// MARK: - Review Prompt Service

/// A `@MainActor @Observable` service that tracks round completions and determines
/// when to prompt for a App Store review, respecting a 3‑round threshold and a
/// 30‑day cooldown. Stores state in `UserDefaults` keyed to `PrivacyInfo.xcprivacy`
/// `CA92.1` compliance (UserDefaults only, no external network).
@MainActor
@Observable
final class ReviewPromptService {
    /// Number of completed rounds since last review request (or since never requested).
    @ObservationIgnored private var completedRoundsCount: Int {
        didSet {
            UserDefaults.standard.set(completedRoundsCount, forKey: "completedRoundsCount")
        }
    }

    /// Date of the last review request (or `nil` if never requested).
    @ObservationIgnored private var lastReviewRequestDate: Date? {
        didSet {
            UserDefaults.standard.set(lastReviewRequestDate, forKey: "lastReviewRequestDate")
        }
    }

    /// Minimum rounds before a review prompt is shown.
    private let minimumRounds = 3

    /// Cooldown interval in seconds (30 days).
    private let cooldownSeconds: TimeInterval = TimeInterval(30 * 86_400)

    // MARK: - Init

    init() {
        let rounds = UserDefaults.standard.integer(forKey: "completedRoundsCount")
        let date = UserDefaults.standard.object(forKey: "lastReviewRequestDate") as? Date
        completedRoundsCount = max(rounds, 0)
        lastReviewRequestDate = date
    }

    // MARK: - Public API

    /// Record that a round was completed and return `true` if a review request should be shown.
    /// - Parameter now: The current date/defaults to `.now`. Used for cooldown calculation.
    /// - Returns: `true` when `completedRoundsCount >= 3` AND at least 30 days have passed
    ///   since the last review request (or never requested); `false` otherwise.
    /// Updates internal state (`completedRoundsCount` and `lastReviewRequestDate`) when `true`.
    func recordCompletedRoundAndShouldRequestReview(now: Date = .now) -> Bool {
        completedRoundsCount += 1

        let shouldRequest = completedRoundsCount >= minimumRounds
            && (lastReviewRequestDate == nil
                || now.timeIntervalSince(lastReviewRequestDate!) >= cooldownSeconds)

        if shouldRequest {
            lastReviewRequestDate = now
        }

        return shouldRequest
    }
}