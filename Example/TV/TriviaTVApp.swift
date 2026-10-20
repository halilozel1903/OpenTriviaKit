import OpenTriviaKit
import SwiftUI

@main
struct TriviaTVApp: App {
    @State private var game: QuizGame

    init() {
        _game = State(initialValue: QuizGame.make(for: ScreenshotScene.current))
    }

    var body: some Scene {
        WindowGroup {
            TVRootView(scene: ScreenshotScene.current)
                .environment(game)
                .preferredColorScheme(.dark)
        }
    }
}

/// Shows the screen the game is on: categories, a question, or the results.
struct TVRootView: View {
    let scene: ScreenshotScene?
    @Environment(QuizGame.self) private var game

    var body: some View {
        ZStack {
            Backdrop()
            switch game.screen {
            case .home:
                TVHomeView(loadsOnAppear: scene == nil || scene == .categories)
            case .quiz:
                TVQuestionView()
            case .results:
                TVResultsView()
            }
        }
        .task {
            if let scene {
                await scene.prepare(game)
            }
        }
        .signalsScreenshotReady(scene, when: scene?.isReady(game) ?? false)
    }
}

/// A full-screen message with a retry button.
struct TVMessage: View {
    let title: String
    let message: String
    let retry: () -> Void

    var body: some View {
        VStack(spacing: 24) {
            Image(systemName: "wifi.exclamationmark")
                .font(.system(size: 80))
                .foregroundStyle(.secondary)
            Text(title)
                .font(.title2.bold())
            Text(message)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 900)
            Button("Try Again", action: retry)
        }
    }
}

/// A capsule: white when focused, tinted when selected, translucent otherwise.
struct CapsuleButtonStyle: ButtonStyle {
    let isSelected: Bool
    var tint: Color = Theme.violet

    func makeBody(configuration: Configuration) -> some View {
        CapsuleButtonBody(configuration: configuration, isSelected: isSelected, tint: tint)
    }
}

private struct CapsuleButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let isSelected: Bool
    let tint: Color
    @Environment(\.isFocused) private var isFocused

    var body: some View {
        configuration.label
            .font(.system(size: 28, weight: .semibold))
            .padding(.horizontal, 36)
            .padding(.vertical, 14)
            .foregroundStyle(isFocused ? Color.black : Color.white)
            .background {
                Capsule().fill(isFocused ? Color.white : (isSelected ? tint : Color.white.opacity(0.12)))
            }
            .scaleEffect(isFocused ? 1.08 : (configuration.isPressed ? 0.96 : 1))
            .animation(.easeOut(duration: 0.15), value: isFocused)
    }
}
