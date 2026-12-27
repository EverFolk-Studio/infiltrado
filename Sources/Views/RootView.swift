import SwiftUI

struct RootView: View {
    @State private var dependencies = AppDependencies()

    private var engine: GameEngine { dependencies.engine }

    var body: some View {
        NavigationStack {
            ZStack {
                TabletopBackdrop()

                phaseContent
                    .id(engine.phase)
                    .transition(
                        .asymmetric(
                            insertion: .move(edge: .trailing).combined(with: .opacity),
                            removal: .move(edge: .leading).combined(with: .opacity)
                        )
                    )
            }
            .animation(.snappy(duration: 0.36), value: engine.phase)
            .toolbar(.hidden, for: .navigationBar)
        }
        .environment(dependencies)
        .tint(TabletopTheme.crimson)
        .task { @MainActor in
            await runPreviewHarnessIfNeeded()
        }
    }

    @MainActor
    private func runPreviewHarnessIfNeeded() async {
        let args = ProcessInfo.processInfo.arguments
        guard let index = args.firstIndex(of: "-uiPreview"), args.indices.contains(index + 1) else { return }
        let scenario = args[index + 1]
        switch scenario {
        case "couples":
            engine.setMode(.couples)
        case "reveal":
            _ = engine.startRound()
        case "blindReveal":
            engine.setImpostorClueMode(.blind)
            _ = engine.startRound()
        case "speaking":
            _ = engine.startRound()
            while engine.phase == .reveal { _ = engine.advanceReveal() }
        case "voting":
            _ = engine.startRound()
            while engine.phase == .reveal { _ = engine.advanceReveal() }
            for _ in 0..<2 { _ = engine.advanceSpeaker() }
            _ = engine.goToVoting()
        case "result":
            _ = engine.startRound()
            while engine.phase == .reveal { _ = engine.advanceReveal() }
            while engine.phase == .speaking { _ = engine.advanceSpeaker() }
            while engine.phase == .voting {
                guard let target = engine.currentVoteTargets.first else { break }
                _ = engine.castVote(targetId: target.id)
            }
        default:
            break
        }
    }

    @ViewBuilder
    private var phaseContent: some View {
        switch engine.phase {
        case .lobby:
            LobbyView(
                engine: engine,
                cloudKit: dependencies.cloudKit,
                customDeckStore: dependencies.customDeckStore,
                analytics: dependencies.analytics
            )
        case .reveal:
            RevealCardView(engine: engine)
        case .speaking:
            SpeakingRoundView(engine: engine)
        case .voting:
            VotingView(engine: engine)
        case .result:
            ResultView(engine: engine, reviewPromptService: dependencies.reviewPrompt)
        }
    }
}
