import Foundation

/// A question from `api.php`, with its text already decoded to plain strings.
public struct TriviaQuestion: Codable, Hashable, Sendable, Identifiable {
    /// The category's full name, for example "Science & Nature".
    public let category: String
    public let type: QuestionType
    public let difficulty: Difficulty
    /// The question, for example "What is the chemical symbol for gold?".
    public let question: String
    public let correctAnswer: String
    /// Three wrong answers for a multiple choice question, one for true or false.
    public let incorrectAnswers: [String]

    public init(
        category: String,
        type: QuestionType,
        difficulty: Difficulty,
        question: String,
        correctAnswer: String,
        incorrectAnswers: [String]
    ) {
        self.category = category
        self.type = type
        self.difficulty = difficulty
        self.question = question
        self.correctAnswer = correctAnswer
        self.incorrectAnswers = incorrectAnswers
    }

    /// The question and its answer; the API has no ids, and a token never repeats a question.
    public var id: String { question + "\u{1F}" + correctAnswer }

    /// The category's name without its group: "Video Games" for "Entertainment: Video Games".
    public var categoryTitle: String {
        TriviaCategory(id: 0, name: category).title
    }

    /// Every answer: the correct one first, then the incorrect ones.
    public var allAnswers: [String] { [correctAnswer] + incorrectAnswers }

    /// Whether `answer` is the correct answer.
    public func isCorrect(_ answer: String) -> Bool {
        answer == correctAnswer
    }

    /// The answers in a random order, and where the correct one ended up.
    public func shuffledAnswers() -> ShuffledAnswers {
        var generator = SystemRandomNumberGenerator()
        return shuffledAnswers(using: &generator)
    }

    /// The answers in an order from `generator` (pass a ``SeededRandomNumberGenerator`` for a
    /// repeatable order), and where the correct one ended up.
    ///
    /// True or false questions always list "True" first, then "False", like most quiz shows.
    public func shuffledAnswers<G: RandomNumberGenerator>(using generator: inout G) -> ShuffledAnswers {
        let answers: [String]
        if type == .boolean, Set(allAnswers.map { $0.lowercased() }) == ["true", "false"] {
            answers = allAnswers.filter { $0.lowercased() == "true" } + allAnswers.filter { $0.lowercased() == "false" }
        } else {
            answers = allAnswers.shuffled(using: &generator)
        }
        // The correct answer is first in `allAnswers`, so it is always found.
        let index = answers.firstIndex(of: correctAnswer) ?? 0
        return ShuffledAnswers(answers: answers, correctIndex: index)
    }
}

/// A question's answers in display order.
public struct ShuffledAnswers: Codable, Hashable, Sendable {
    public let answers: [String]
    /// The position of the correct answer in ``answers``.
    public let correctIndex: Int

    public init(answers: [String], correctIndex: Int) {
        self.answers = answers
        self.correctIndex = correctIndex
    }

    public var correctAnswer: String { answers[correctIndex] }

    public func isCorrect(_ index: Int) -> Bool {
        index == correctIndex
    }
}

/// The JSON of one question, with every string still encoded.
struct RawQuestion: Decodable {
    let type: String
    let difficulty: String
    let category: String
    let question: String
    let correctAnswer: String
    let incorrectAnswers: [String]

    enum CodingKeys: String, CodingKey {
        case type
        case difficulty
        case category
        case question
        case correctAnswer = "correct_answer"
        case incorrectAnswers = "incorrect_answers"
    }

    func decoded(_ encoding: TextEncoding?) throws -> TriviaQuestion {
        let decode = { (text: String) throws -> String in
            try TriviaText.decode(text, encoding: encoding)
        }
        let typeText = try decode(type)
        let difficultyText = try decode(difficulty)
        guard let questionType = QuestionType(rawValue: typeText) else {
            throw OpenTriviaError.decoding(type: "QuestionType", description: "Unknown question type \"\(typeText)\"")
        }
        guard let level = Difficulty(rawValue: difficultyText) else {
            throw OpenTriviaError.decoding(type: "Difficulty", description: "Unknown difficulty \"\(difficultyText)\"")
        }
        return TriviaQuestion(
            category: try decode(category),
            type: questionType,
            difficulty: level,
            question: try decode(question),
            correctAnswer: try decode(correctAnswer),
            incorrectAnswers: try incorrectAnswers.map(decode)
        )
    }
}

struct QuestionList: Decodable {
    let responseCode: Int
    let results: [RawQuestion]

    enum CodingKeys: String, CodingKey {
        case responseCode = "response_code"
        case results
    }
}

struct TokenResponse: Decodable {
    let responseCode: Int
    let token: String

    enum CodingKeys: String, CodingKey {
        case responseCode = "response_code"
        case token
    }
}

/// Just the `response_code` of a response, read before the body is decoded.
struct ResponseEnvelope: Decodable {
    let responseCode: Int?

    enum CodingKeys: String, CodingKey {
        case responseCode = "response_code"
    }
}
