import Foundation
import Testing
@testable import OpenTriviaKit

@Suite("OpenTriviaClient requests")
struct ClientTests {
    @Test func questionsDecodeRFC3986Text() async throws {
        let stub = StubbedClient { _ in try .json("questions-url3986") }
        let questions = try await stub.client.questions(amount: 5)

        #expect(questions.count == 5)
        let first = try #require(questions.first)
        #expect(first.category == "Science & Nature")
        #expect(first.type == .multiple)
        #expect(first.difficulty == .medium)
        #expect(first.question == "What is the chemical symbol for the element tungsten?")
        #expect(first.correctAnswer == "W")
        #expect(first.incorrectAnswers == ["Tu", "Tg", "Wo"])

        #expect(questions[1].type == .boolean)
        #expect(questions[1].question == "\"Pac-Man\" was first released in arcades in 1980.")
        #expect(questions[1].categoryTitle == "Video Games")
        #expect(questions[2].question.contains("café-lined Széchenyi tér"))
        #expect(questions[3].question == "Who wrote the novel \"Pride & Prejudice\"?")
        #expect(questions[3].incorrectAnswers.contains("Charlotte Brontë"))
        #expect(questions[4].question.contains("π"))
    }

    @Test func questionsDecodeBase64Text() async throws {
        let stub = StubbedClient(encoding: .base64) { _ in try .json("questions-base64") }
        let questions = try await stub.client.questions(amount: 5)

        #expect(stub.lastQueryValue("encode") == "base64")
        #expect(questions.count == 5)
        #expect(questions[0].category == "Science & Nature")
        #expect(questions[2].incorrectAnswers == ["Danube", "Dráva", "Maros"])
        #expect(questions[3].question == "Who wrote the novel \"Pride & Prejudice\"?")
    }

    @Test func bothEncodingsDecodeToTheSameQuestions() async throws {
        let url = StubbedClient(encoding: .url3986) { _ in try .json("questions-url3986") }
        let base64 = StubbedClient(encoding: .base64) { _ in try .json("questions-base64") }
        let fromURL = try await url.client.questions(amount: 5)
        let fromBase64 = try await base64.client.questions(amount: 5)
        #expect(fromURL == fromBase64)
    }

    @Test func questionQuery() async throws {
        let stub = StubbedClient { _ in try .json("questions-url3986") }
        _ = try await stub.client.questions(
            amount: 12,
            category: 17,
            difficulty: .hard,
            type: .multiple,
            token: SessionToken("abc123")
        )

        #expect(stub.lastPath == "/api.php")
        #expect(stub.lastQueryValue("amount") == "12")
        #expect(stub.lastQueryValue("category") == "17")
        #expect(stub.lastQueryValue("difficulty") == "hard")
        #expect(stub.lastQueryValue("type") == "multiple")
        #expect(stub.lastQueryValue("encode") == "url3986")
        #expect(stub.lastQueryValue("token") == "abc123")
    }

    @Test func anyCategoryLeavesFiltersOut() async throws {
        let stub = StubbedClient { _ in try .json("questions-url3986") }
        _ = try await stub.client.questions(amount: 10)

        let names = stub.query(of: stub.requests.last).map(\.name)
        let expected: [String] = ["amount", "encode"]
        #expect(names == expected)
    }

    @Test func headers() async throws {
        let stub = StubbedClient { _ in try .json("categories") }
        _ = try await stub.client.categories()

        let request = try #require(stub.requests.last)
        #expect(request.value(forHTTPHeaderField: "Accept") == "application/json")
        let agent = request.value(forHTTPHeaderField: "User-Agent") ?? ""
        #expect(agent.hasPrefix("OpenTriviaKit"))
    }

    @Test(arguments: [0, 51, -3])
    func amountOutsideOneToFiftyIsNotSent(amount: Int) async throws {
        let stub = StubbedClient { _ in try .json("questions-url3986") }
        await #expect(throws: OpenTriviaError.invalidAmount(amount)) {
            try await stub.client.questions(amount: amount)
        }
        #expect(stub.requests.isEmpty)
    }

    @Test func categories() async throws {
        let stub = StubbedClient { _ in try .json("categories") }
        let categories = try await stub.client.categories()

        #expect(stub.lastPath == "/api_category.php")
        #expect(categories.count == 24)
        #expect(categories.first == TriviaCategory(id: 9, name: "General Knowledge"))
        let games = try #require(categories.first { $0.id == 15 })
        #expect(games.group == "Entertainment")
        #expect(games.title == "Video Games")
        let general = try #require(categories.first)
        #expect(general.group == nil)
        #expect(general.title == "General Knowledge")
    }

    @Test func categoryCount() async throws {
        let stub = StubbedClient { _ in try .json("count") }
        let count = try await stub.client.questionCount(category: 17)

        #expect(stub.lastPath == "/api_count.php")
        #expect(stub.lastQueryValue("category") == "17")
        #expect(count.categoryID == 17)
        #expect(count.total == 240)
        #expect(count.count(for: .easy) == 70)
        #expect(count.count(for: .medium) == 105)
        #expect(count.count(for: .hard) == 65)
        #expect(count.count(for: nil) == 240)
    }

    @Test func globalCount() async throws {
        let stub = StubbedClient { _ in try .json("count-global") }
        let count = try await stub.client.globalQuestionCount()

        #expect(stub.lastPath == "/api_count_global.php")
        #expect(count.overall.total == 5000)
        #expect(count.overall.verified == 3600)
        #expect(count.overall.pending == 1200)
        #expect(count.overall.rejected == 200)
        #expect(count.categories.count == 2)
        // Numbers sent as strings decode too.
        #expect(count.categories[17]?.verified == 240)
        #expect(count.categories[9]?.total == 400)
    }

    @Test func requestToken() async throws {
        let stub = StubbedClient { _ in try .json("token-request") }
        let token = try await stub.client.requestToken()

        #expect(stub.lastPath == "/api_token.php")
        #expect(stub.lastQueryValue("command") == "request")
        #expect(token.rawValue.hasPrefix("f3a1c0ffee"))
    }

    @Test func resetToken() async throws {
        let stub = StubbedClient { _ in try .json("token-reset") }
        let token = try await stub.client.resetToken(SessionToken("old-token"))

        #expect(stub.lastQueryValue("command") == "reset")
        #expect(stub.lastQueryValue("token") == "old-token")
        #expect(token.rawValue.hasPrefix("f3a1c0ffee"))
    }

    @Test func otherHTTPStatusesThrow() async throws {
        let stub = StubbedClient { _ in .status(503) }
        do {
            _ = try await stub.client.categories()
            Issue.record("Expected an HTTP error")
        } catch let OpenTriviaError.http(statusCode, url) {
            #expect(statusCode == 503)
            #expect(url.path == "/api_category.php")
        }
    }

    @Test func transportErrorsAreWrapped() async throws {
        let stub = StubbedClient { _ in throw URLError(.badServerResponse) }
        do {
            _ = try await stub.client.categories()
            Issue.record("Expected a transport error")
        } catch let OpenTriviaError.transport(error) {
            #expect(error.code == .badServerResponse)
        }
    }
}
