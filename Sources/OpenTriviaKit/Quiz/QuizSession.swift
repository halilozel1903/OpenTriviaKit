import Foundation

/// A game of trivia: the questions with their answers shuffled once, what the player chose, and
/// the score, streak and progress.
///
/// ```swift
/// var quiz = QuizSession(questions: questions)
/// let round = quiz.current!                  // round.question, round.answers.answers
/// let outcome = quiz.answer(2)               // .correct or .incorrect
/// quiz.score; quiz.streak; quiz.progress
/// quiz.advance()                             // the next question, or finished
/// ```
///
/// A correct answer earns the question's ``Difficulty`` points (100, 200 or 300) plus 25 for every
/// correct answer in a row before it, up to 100 extra. A wrong answer or a timeout ends the streak.
public struct QuizSession: Hashable, Sendable {
    /// How a round ended.
    public enum Outcome: String, Hashable, Sendable, Codable {
        case correct
        case incorrect
        case timedOut
    }

    /// One question of the game.
    public struct Round: Hashable, Sendable, Identifiable {
        /// The round's position, from 0.
        public let id: Int
        public let question: TriviaQuestion
        /// The answers in the order they are shown.
        public let answers: ShuffledAnswers
        /// The answer the player chose, `nil` before answering and after a timeout.
        public fileprivate(set) var chosenIndex: Int?
        /// `nil` while the round is open.
        public fileprivate(set) var outcome: Outcome?
        /// Points earned in this round.
        public fileprivate(set) var points: Int = 0

        public var isAnswered: Bool { outcome != nil }
    }

    /// The most streak bonus one answer can earn.
    public static let maxStreakBonus = 100
    /// The bonus for every earlier correct answer in a row.
    public static let streakBonusStep = 25

    public private(set) var rounds: [Round]
    /// The round being played; equal to the number of rounds once the game is finished.
    public private(set) var currentIndex: Int = 0
    /// Points earned so far.
    public private(set) var score: Int = 0
    /// Correct answers in a row, ending with the last answered round.
    public private(set) var streak: Int = 0
    /// The longest streak of the game.
    public private(set) var bestStreak: Int = 0

    /// A game of `questions`, with every question's answers shuffled.
    public init(questions: [TriviaQuestion]) {
        var generator = SystemRandomNumberGenerator()
        self.init(questions: questions, using: &generator)
    }

    /// A game whose answer orders come from `generator`.
    public init<G: RandomNumberGenerator>(questions: [TriviaQuestion], using generator: inout G) {
        var rounds: [Round] = []
        for (index, question) in questions.enumerated() {
            rounds.append(Round(id: index, question: question, answers: question.shuffledAnswers(using: &generator)))
        }
        self.rounds = rounds
    }

    // MARK: - State

    /// The round being played, `nil` once the game is finished.
    public var current: Round? {
        rounds.indices.contains(currentIndex) ? rounds[currentIndex] : nil
    }

    public var questionCount: Int { rounds.count }

    /// Whether every round was played and the player moved past the last one.
    public var isFinished: Bool { currentIndex >= rounds.count }

    /// Whether the current round has been answered (or timed out).
    public var isCurrentAnswered: Bool { current?.isAnswered ?? false }

    /// Whether the current round is the last one.
    public var isLastRound: Bool { currentIndex == rounds.count - 1 }

    /// Rounds answered or timed out.
    public var answeredCount: Int { rounds.filter(\.isAnswered).count }

    public var correctCount: Int { rounds.filter { $0.outcome == .correct }.count }

    /// Answered rounds out of all rounds, from 0 to 1.
    public var progress: Double {
        rounds.isEmpty ? 0 : Double(answeredCount) / Double(rounds.count)
    }

    /// Correct answers out of answered rounds, from 0 to 1.
    public var accuracy: Double {
        answeredCount == 0 ? 0 : Double(correctCount) / Double(answeredCount)
    }

    /// The highest score this game allows, every answer right.
    public var maximumScore: Int {
        var total = 0
        for (index, round) in rounds.enumerated() {
            total += Self.points(for: round.question.difficulty, streakBefore: index)
        }
        return total
    }

    /// Points for a correct answer of `difficulty` after `streakBefore` correct answers in a row.
    public static func points(for difficulty: Difficulty, streakBefore: Int) -> Int {
        let base: Int
        switch difficulty {
        case .easy: base = 100
        case .medium: base = 200
        case .hard: base = 300
        }
        return base + min(max(streakBefore, 0) * streakBonusStep, maxStreakBonus)
    }

    // MARK: - Playing

    /// Chooses an answer of the current round. Returns `nil`, changing nothing, when the round was
    /// already answered, the game is finished or `index` is not an answer.
    @discardableResult
    public mutating func answer(_ index: Int) -> Outcome? {
        guard let round = current, !round.isAnswered, round.answers.answers.indices.contains(index) else {
            return nil
        }
        if round.answers.isCorrect(index) {
            let earned = Self.points(for: round.question.difficulty, streakBefore: streak)
            rounds[currentIndex].points = earned
            score += earned
            streak += 1
            bestStreak = max(bestStreak, streak)
            close(.correct, chosen: index)
            return .correct
        }
        streak = 0
        close(.incorrect, chosen: index)
        return .incorrect
    }

    /// Chooses an answer by its text.
    @discardableResult
    public mutating func answer(text: String) -> Outcome? {
        guard let index = current?.answers.answers.firstIndex(of: text) else { return nil }
        return answer(index)
    }

    /// Ends the current round without an answer because time ran out.
    @discardableResult
    public mutating func timeOut() -> Outcome? {
        guard let round = current, !round.isAnswered else { return nil }
        streak = 0
        close(.timedOut, chosen: nil)
        return .timedOut
    }

    /// Moves to the next round once the current one is answered. Returns whether it moved.
    @discardableResult
    public mutating func advance() -> Bool {
        guard isCurrentAnswered else { return false }
        currentIndex += 1
        return true
    }

    private mutating func close(_ outcome: Outcome, chosen: Int?) {
        rounds[currentIndex].outcome = outcome
        rounds[currentIndex].chosenIndex = chosen
    }
}
