import OpenTriviaKit
import SwiftUI

@main
struct TriviaPhoneApp: App {
    @State private var game: QuizGame

    init() {
        _game = State(initialValue: QuizGame.make(for: ScreenshotScene.current))
    }

    var body: some Scene {
        WindowGroup {
            PhoneRootView(scene: ScreenshotScene.current)
                .environment(game)
                .preferredColorScheme(.dark)
                .tint(Theme.gold)
        }
    }
}

/// One navigation stack whose root follows the game: categories, a question, or the results.
struct PhoneRootView: View {
    let scene: ScreenshotScene?
    @Environment(QuizGame.self) private var game

    var body: some View {
        NavigationStack {
            Group {
                switch game.screen {
                case .home:
                    PhoneHomeView(loadsOnAppear: scene == nil || scene == .categories)
                case .quiz:
                    PhoneQuestionView()
                case .results:
                    PhoneResultsView()
                }
            }
            .background(Backdrop())
        }
        .task {
            if let scene {
                await scene.prepare(game)
            }
        }
        .signalsScreenshotReady(scene, when: scene?.isReady(game) ?? false)
    }
}

extension View {
    /// The app's dark, opaque navigation bar. iOS 26 bars are transparent by default; an inline
    /// title over scrolled content would be unreadable.
    @MainActor
    func triviaNavigationBar() -> some View {
        toolbarBackground(Theme.background, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
    }
}
