import Foundation
import Observation

/// Centralized dependency container providing a single source of truth for
/// shared services across `RootView`, ViewModels, and modal sheets.
@MainActor
@Observable
final class AppDependencies {
    let sharePlay: SharePlayService
    let cloudKit: CloudKitDeckService
    let customDeckStore: CustomDeckStore
    let analytics: any AnalyticsTracking
    let reviewPrompt: ReviewPromptService
    let engine: GameEngine

    init(
        sharePlay: SharePlayService? = nil,
        cloudKit: CloudKitDeckService? = nil,
        customDeckStore: CustomDeckStore? = nil,
        analytics: (any AnalyticsTracking)? = nil,
        reviewPrompt: ReviewPromptService? = nil
    ) {
        let resolvedSharePlay = sharePlay ?? SharePlayService()
        let resolvedCloudKit = cloudKit ?? CloudKitDeckService()
        let resolvedStore = customDeckStore ?? CustomDeckStore()
        let resolvedAnalytics: any AnalyticsTracking = analytics ?? NoOpAnalyticsTracker()
        let resolvedReview = reviewPrompt ?? ReviewPromptService()

        self.sharePlay = resolvedSharePlay
        self.cloudKit = resolvedCloudKit
        self.customDeckStore = resolvedStore
        self.analytics = resolvedAnalytics
        self.reviewPrompt = resolvedReview
        self.engine = GameEngine(
            sharePlay: resolvedSharePlay,
            cloudKit: resolvedCloudKit,
            analytics: resolvedAnalytics
        )
    }
}
