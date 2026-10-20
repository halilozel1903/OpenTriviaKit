import Foundation
import Observation
import OpenTriviaKit

/// The game's state, shared by the Apple TV and iPhone apps: the categories with their question
/// counts, the chosen difficulty, the quiz being played and its countdown. Everything comes live
/// from Open Trivia DB through one `OpenTriviaClient`, which keeps requests 5 seconds apart.
@Observable
@MainActor
final class QuizGame {
    enum Screen: Equatable {
        case home
        case quiz
        case results
    }

    enum Phase: Equatable {
        case idle
        case loading
        case loaded
        case failed(String)
    }

    /// Questions per game.
    nonisolated static let questionsPerGame = 10
    /// Seconds to answer a question.
    nonisolated static let secondsPerQuestion: Double = 20

    let client: OpenTriviaClient

    private(set) var screen: Screen = .home

    // MARK: Home

    private(set) var categories: [TriviaCategory] = []
    /// Verified questions by category id.
    private(set) var counts: [Int: QuestionTotals] = [:]
    private(set) var totalQuestions: Int?
    private(set) var homePhase: Phase = .idle
    /// `nil` for any difficulty.
    var difficulty: Difficulty?
    /// `nil` mixes multiple choice and true or false questions.
    var questionType: QuestionType?

    // MARK: Quiz

    /// `nil` for any category.
    private(set) var category: TriviaCategory?
    private(set) var quiz: QuizSession?
    private(set) var quizPhase: Phase = .idle
    private(set) var timeRemaining: Double = QuizGame.secondsPerQuestion
    /// Set while a screenshot is taken: the countdown stays at this value.
    private let frozenTime: Double?
    /// Session tokens keep questions from repeating between games.
    private let usesSessionToken: Bool
    private var token: SessionToken?
    private var timerTask: Task<Void, Never>?
    /// How many times a request is tried before the error is shown.
    private let attempts: Int

    init(client: OpenTriviaClient, attempts: Int = 1, frozenTime: Double? = nil, usesSessionToken: Bool = true) {
        self.client = client
        self.attempts = max(1, attempts)
        self.frozenTime = frozenTime
        self.usesSessionToken = usesSessionToken
    }

    /// A game on the live API. Screenshot scenes retry failed requests, since a capture must not
    /// show an error, freeze the countdown and skip the session token (one request fewer).
    static func make(for scene: ScreenshotScene?) -> QuizGame {
        if let scene {
            return QuizGame(client: .shared, attempts: 4, frozenTime: scene.frozenTime, usesSessionToken: false)
        }
        return QuizGame(client: .shared)
    }

    // MARK: - Home

    /// Loads the categories, then the question counts. The client spaces the two requests 5
    /// seconds apart, so the grid appears first and the counts follow.
    func loadHome() async {
        guard homePhase != .loading else { return }
        homePhase = .loading
        let client = self.client
        do {
            let loaded = try await Self.retrying(attempts: attempts) {
                try await client.categories()
            }
            categories = loaded.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
            homePhase = .loaded
        } catch {
            homePhase = .failed(error.localizedDescription)
            return
        }
        if let global = try? await Self.retrying(attempts: attempts, { try await client.globalQuestionCount() }) {
            counts = global.categories
            totalQuestions = global.overall.verified
        }
    }

    /// Whether the counts have loaded, for the screenshot of the home screen.
    var countsLoaded: Bool { totalQuestions != nil }

    /// Verified questions of a category, or of every category for `nil`.
    func questionCount(for category: TriviaCategory?) -> Int? {
        guard let category else { return totalQuestions }
        return counts[category.id]?.verified
    }

    // MARK: - Quiz

    /// Starts a game of `category` (`nil` for any) at the chosen difficulty.
    func start(category: TriviaCategory?) async {
        stopTimer()
        self.category = category
        quiz = nil
        quizPhase = .loading
        screen = .quiz
        await loadQuestions()
    }

    /// Starts another game with the same category and difficulty.
    func playAgain() async {
        await start(category: category)
    }

    /// Back to the categories.
    func quit() {
        stopTimer()
        quiz = nil
        quizPhase = .idle
        screen = .home
    }

    private func loadQuestions() async {
        let query = QuestionQuery(amount: Self.questionsPerGame, category: category?.id, difficulty: difficulty, type: questionType)
        let client = self.client
        do {
            let questions: [TriviaQuestion]
            if usesSessionToken {
                let current = token
                let result = try await Self.retrying(attempts: attempts) {
                    try await client.unseenQuestions(query, token: current)
                }
                token = result.token
                questions = result.questions
            } else {
                questions = try await Self.retrying(attempts: attempts) {
                    try await client.questions(query)
                }
            }
            guard screen == .quiz else { return }
            quiz = QuizSession(questions: questions)
            quizPhase = .loaded
            startTimer()
        } catch {
            quizPhase = .failed(error.localizedDescription)
        }
    }

    /// Chooses an answer of the current question.
    func answer(_ index: Int) {
        guard var quiz, quiz.answer(index) != nil else { return }
        self.quiz = quiz
        stopTimer()
    }

    /// The next question, or the results after the last one.
    func next() {
        guard var quiz, quiz.advance() else { return }
        self.quiz = quiz
        if quiz.isFinished {
            stopTimer()
            screen = .results
        } else {
            startTimer()
        }
    }

    /// The countdown as a fraction from 1 (full) to 0.
    var timeFraction: Double {
        max(0, min(1, timeRemaining / Self.secondsPerQuestion))
    }

    private func timeOut() {
        guard var quiz, quiz.timeOut() != nil else { return }
        self.quiz = quiz
    }

    private func startTimer() {
        stopTimer()
        if let frozenTime {
            timeRemaining = frozenTime
            return
        }
        timeRemaining = Self.secondsPerQuestion
        let start = Date()
        timerTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(100))
                guard let self, !Task.isCancelled else { return }
                let left = max(0, QuizGame.secondsPerQuestion - Date().timeIntervalSince(start))
                self.timeRemaining = left
                if left <= 0 {
                    self.timeOut()
                    return
                }
            }
        }
    }

    private func stopTimer() {
        timerTask?.cancel()
        timerTask = nil
    }

    /// Runs `operation`, trying again after a pause when it fails, up to `attempts` times. The
    /// pause is longer than Open Trivia DB's 5-second window.
    private nonisolated static func retrying<T: Sendable>(
        attempts: Int,
        _ operation: @Sendable () async throws -> T
    ) async throws -> T {
        var attempt = 1
        while true {
            do {
                return try await operation()
            } catch {
                guard attempt < attempts, !Task.isCancelled else { throw error }
                print("Request failed (attempt \(attempt) of \(attempts)): \(error)")
                try await Task.sleep(for: .seconds(6))
                attempt += 1
            }
        }
    }
}
