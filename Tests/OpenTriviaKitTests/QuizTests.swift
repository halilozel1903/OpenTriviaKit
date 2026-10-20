import Foundation
import Testing
@testable import OpenTriviaKit

@Suite("Shuffled answers")
struct AnswerTests {
    private let multiple = TriviaQuestion(
        category: "Geography",
        type: .multiple,
        difficulty: .hard,
        question: "Which river flows through Szeged?",
        correctAnswer: "Tisza",
        incorrectAnswers: ["Danube", "Dráva", "Maros"]
    )

    @Test func correctIndexPointsAtTheCorrectAnswer() {
        for seed in UInt64(0)..<200 {
            var generator = SeededRandomNumberGenerator(seed: seed)
            let shuffled = multiple.shuffledAnswers(using: &generator)
            #expect(shuffled.answers[shuffled.correctIndex] == "Tisza")
            #expect(shuffled.correctAnswer == "Tisza")
            #expect(shuffled.isCorrect(shuffled.correctIndex))
            #expect(Set(shuffled.answers) == Set(multiple.allAnswers))
            #expect(shuffled.answers.count == 4)
        }
    }

    @Test func theCorrectAnswerLandsEverywhere() {
        var positions = Set<Int>()
        for seed in UInt64(0)..<200 {
            var generator = SeededRandomNumberGenerator(seed: seed)
            positions.insert(multiple.shuffledAnswers(using: &generator).correctIndex)
        }
        let expected: Set<Int> = [0, 1, 2, 3]
        #expect(positions == expected)
    }

    @Test func aSeedRepeatsTheOrder() {
        var first = SeededRandomNumberGenerator(seed: 42)
        var second = SeededRandomNumberGenerator(seed: 42)
        #expect(multiple.shuffledAnswers(using: &first) == multiple.shuffledAnswers(using: &second))
    }

    @Test func trueComesBeforeFalse() {
        for correct in ["True", "False"] {
            let question = TriviaQuestion(
                category: "Science: Mathematics",
                type: .boolean,
                difficulty: .medium,
                question: "Pi is rational.",
                correctAnswer: correct,
                incorrectAnswers: [correct == "True" ? "False" : "True"]
            )
            let shuffled = question.shuffledAnswers()
            let expected: [String] = ["True", "False"]
            #expect(shuffled.answers == expected)
            #expect(shuffled.correctIndex == (correct == "True" ? 0 : 1))
        }
    }

    @Test func isCorrectByText() {
        #expect(multiple.isCorrect("Tisza"))
        #expect(!multiple.isCorrect("Danube"))
    }
}

@Suite("QuizSession")
struct QuizSessionTests {
    private func session(_ difficulties: [Difficulty]) -> QuizSession {
        var generator = SeededRandomNumberGenerator(seed: 7)
        return QuizSession(questions: SampleQuestions.make(difficulties), using: &generator)
    }

    @Test func startsAtTheFirstRound() {
        let quiz = session([.easy, .medium, .hard])
        #expect(quiz.questionCount == 3)
        #expect(quiz.currentIndex == 0)
        #expect(quiz.current?.question.question == "Question 1?")
        #expect(quiz.score == 0)
        #expect(quiz.streak == 0)
        #expect(quiz.progress == 0)
        #expect(!quiz.isFinished)
        #expect(!quiz.isCurrentAnswered)
    }

    @Test func correctAnswersScoreAndBuildAStreak() throws {
        var quiz = session([.easy, .medium, .hard])

        let first = try #require(quiz.current).answers.correctIndex
        let outcome1 = quiz.answer(first)
        #expect(outcome1 == .correct)
        #expect(quiz.score == 100)
        #expect(quiz.streak == 1)
        quiz.advance()

        let second = try #require(quiz.current).answers.correctIndex
        quiz.answer(second)
        // 200 for medium, plus 25 for one correct answer before it.
        #expect(quiz.score == 325)
        #expect(quiz.streak == 2)
        quiz.advance()

        let third = try #require(quiz.current).answers.correctIndex
        quiz.answer(third)
        #expect(quiz.score == 675)
        #expect(quiz.bestStreak == 3)
        #expect(quiz.rounds[2].points == 350)
        #expect(quiz.score == quiz.maximumScore)
    }

    @Test func wrongAnswerEndsTheStreak() throws {
        var quiz = session([.easy, .easy, .easy])
        let right = try #require(quiz.current).answers.correctIndex
        quiz.answer(right)
        quiz.advance()

        let round = try #require(quiz.current)
        let wrong = (round.answers.correctIndex + 1) % round.answers.answers.count
        let outcome = quiz.answer(wrong)

        #expect(outcome == .incorrect)
        #expect(quiz.streak == 0)
        #expect(quiz.bestStreak == 1)
        #expect(quiz.score == 100)
        #expect(quiz.current?.chosenIndex == wrong)
        #expect(quiz.current?.points == 0)
    }

    @Test func aRoundCanOnlyBeAnsweredOnce() throws {
        var quiz = session([.easy, .easy])
        let right = try #require(quiz.current).answers.correctIndex
        quiz.answer(right)
        let again = quiz.answer(right)
        #expect(again == nil)
        #expect(quiz.score == 100)
        let late = quiz.timeOut()
        #expect(late == nil)
    }

    @Test func outOfRangeAnswersAreIgnored() {
        var quiz = session([.easy])
        let outcome = quiz.answer(9)
        #expect(outcome == nil)
        #expect(!quiz.isCurrentAnswered)
    }

    @Test func timingOut() {
        var quiz = session([.hard, .hard])
        let outcome = quiz.timeOut()
        #expect(outcome == .timedOut)
        #expect(quiz.current?.chosenIndex == nil)
        #expect(quiz.current?.outcome == .timedOut)
        #expect(quiz.streak == 0)
        #expect(quiz.progress == 0.5)
    }

    @Test func advanceWaitsForAnAnswer() {
        var quiz = session([.easy, .easy])
        let moved = quiz.advance()
        #expect(!moved)
        #expect(quiz.currentIndex == 0)
    }

    @Test func answeringByText() {
        var quiz = session([.medium])
        let outcome = quiz.answer(text: "Right 1")
        #expect(outcome == .correct)
        let missing = quiz.answer(text: "Nope")
        #expect(missing == nil)
    }

    @Test func finishing() throws {
        var quiz = session([.easy, .medium])
        quiz.timeOut()
        quiz.advance()
        #expect(quiz.isLastRound)
        let right = try #require(quiz.current).answers.correctIndex
        quiz.answer(right)
        quiz.advance()

        #expect(quiz.isFinished)
        #expect(quiz.current == nil)
        #expect(quiz.progress == 1)
        #expect(quiz.correctCount == 1)
        #expect(quiz.accuracy == 0.5)
        // No bonus: the first round timed out.
        #expect(quiz.score == 200)
    }

    @Test func streakBonusIsCapped() {
        #expect(QuizSession.points(for: .easy, streakBefore: 0) == 100)
        #expect(QuizSession.points(for: .easy, streakBefore: 2) == 150)
        #expect(QuizSession.points(for: .hard, streakBefore: 4) == 400)
        #expect(QuizSession.points(for: .hard, streakBefore: 12) == 400)
    }
}

@Suite("Text decoding")
struct TextTests {
    @Test func percentEncoding() throws {
        let text = try TriviaText.decode("Caf%C3%A9%20%26%20%22Bar%22%3F", encoding: .url3986)
        #expect(text == "Café & \"Bar\"?")
    }

    @Test func base64() throws {
        let text = try TriviaText.decode("RnLDqWTDqXJpYyBDaG9waW4=", encoding: .base64)
        #expect(text == "Frédéric Chopin")
    }

    @Test func invalidBase64Throws() {
        #expect(throws: OpenTriviaError.undecodableText("not base64!")) {
            try TriviaText.decode("not base64!", encoding: .base64)
        }
    }

    @Test func htmlEntities() {
        #expect(TriviaText.decodeHTMLEntities("&quot;Hi&quot; &amp; bye") == "\"Hi\" & bye")
        #expect(TriviaText.decodeHTMLEntities("Don&#039;t") == "Don't")
        #expect(TriviaText.decodeHTMLEntities("Don&#x27;t") == "Don't")
        #expect(TriviaText.decodeHTMLEntities("Bront&euml;") == "Brontë")
        #expect(TriviaText.decodeHTMLEntities("AT&T and &unknown; stay") == "AT&T and &unknown; stay")
        #expect(TriviaText.decodeHTMLEntities("Fish & Chips") == "Fish & Chips")
    }

    @Test func legacyHTMLResponseDecodes() async throws {
        let stub = StubbedClient { _ in try .json("questions-html") }
        let questions = try await stub.client.questions(amount: 1)
        #expect(questions.first?.question == "Who wrote the novel \"Pride & Prejudice\"?")
        #expect(questions.first?.incorrectAnswers.first == "Charlotte Brontë")
    }

    @Test func attribution() {
        #expect(OpenTriviaAttribution.text.contains("CC BY-SA 4.0"))
        #expect(OpenTriviaAttribution.licenseURL.absoluteString == "https://creativecommons.org/licenses/by-sa/4.0/")
    }
}
