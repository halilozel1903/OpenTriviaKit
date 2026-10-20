import Foundation
import OpenTriviaKit
import SwiftUI

/// Scenes used by CI to capture the README screenshots.
/// Launch with `-screenshot <scene>`; normal launches are unaffected.
///
/// Every scene loads live data from Open Trivia DB: the real category list and question counts,
/// and real questions. Nothing is bundled and nothing falls back; when the API can't be reached
/// the scene never reports ready and CI fails.
enum ScreenshotScene: String {
    /// The category grid with live question counts.
    case categories
    /// A live multiple choice question, with the countdown part way down.
    case question
    /// The same kind of question after a wrong answer: the correct one is revealed.
    case answer

    static var current: ScreenshotScene? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-screenshot"), arguments.indices.contains(index + 1) else {
            return nil
        }
        return ScreenshotScene(rawValue: arguments[index + 1])
    }

    /// The category the question scenes play: Open Trivia DB's "Science & Nature" (id 17). The
    /// questions themselves are whatever the API returns on the day.
    static let category = TriviaCategory(id: 17, name: "Science & Nature")
    static let difficulty: Difficulty = .medium

    /// The countdown shown in the question scenes, so the ring is part way down.
    var frozenTime: Double? {
        switch self {
        case .categories: return nil
        case .question: return 13
        case .answer: return 9
        }
    }

    /// Sets up the scene on `game` and returns once it is on screen.
    @MainActor
    func prepare(_ game: QuizGame) async {
        switch self {
        case .categories:
            await game.loadHome()
        case .question, .answer:
            game.difficulty = Self.difficulty
            game.questionType = .multiple
            await game.start(category: Self.category)
            if self == .answer, let round = game.quiz?.current {
                // A wrong pick, so both the pick and the revealed correct answer show.
                let wrong = (round.answers.correctIndex + 1) % round.answers.answers.count
                game.answer(wrong)
            }
        }
    }

    /// Whether the scene's live data is on screen.
    @MainActor
    func isReady(_ game: QuizGame) -> Bool {
        switch self {
        case .categories:
            return game.homePhase == .loaded && game.countsLoaded
        case .question:
            return game.quizPhase == .loaded && game.quiz?.current != nil
        case .answer:
            return game.quiz?.current?.isAnswered == true
        }
    }
}

extension View {
    /// Tells scripts/screenshots.sh that the scene is on screen by writing `tmp/screenshot-ready`
    /// into the app container once `isReady` is true. Nothing is written when loading fails, so CI
    /// fails instead of committing a broken capture.
    func signalsScreenshotReady(_ scene: ScreenshotScene?, when isReady: Bool) -> some View {
        task(id: isReady) {
            guard let scene, isReady else { return }
            // Let layout, focus and the ring's animation settle.
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            let marker = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("screenshot-ready")
            try? scene.rawValue.write(to: marker, atomically: true, encoding: .utf8)
        }
    }
}
