import Foundation
import Testing
@testable import OpenTriviaKit

@Suite("Response codes and rate limiting")
struct ResponseCodeTests {
    @Test func codesMapToErrors() {
        #expect(OpenTriviaError(responseCode: 0) == nil)
        #expect(OpenTriviaError(responseCode: 1) == .noResults)
        #expect(OpenTriviaError(responseCode: 2) == .invalidParameter)
        #expect(OpenTriviaError(responseCode: 3) == .tokenNotFound)
        #expect(OpenTriviaError(responseCode: 4) == .tokenEmpty)
        #expect(OpenTriviaError(responseCode: 5) == .rateLimited)
        #expect(OpenTriviaError(responseCode: 9) == .unknownResponseCode(9))
    }

    @Test func errorsKnowTheirCode() {
        for code in ResponseCode.allCases {
            #expect(code.error?.responseCode == (code == .success ? nil : code))
        }
    }

    @Test(arguments: [
        (1, OpenTriviaError.noResults),
        (2, OpenTriviaError.invalidParameter),
        (3, OpenTriviaError.tokenNotFound),
        (4, OpenTriviaError.tokenEmpty),
    ])
    func responseCodesThrow(code: Int, error: OpenTriviaError) async throws {
        let stub = StubbedClient { _ in .code(code) }
        await #expect(throws: error) {
            try await stub.client.questions(amount: 10)
        }
        // Only the rate limit is retried.
        #expect(stub.requests.count == 1)
    }

    @Test func rateLimitIsRetriedOnceAfterFiveSeconds() async throws {
        let calls = Counter()
        let stub = StubbedClient { _ in
            try calls.next() == 1 ? .code(5) : .json("questions-url3986")
        }
        let questions = try await stub.client.questions(amount: 5)

        #expect(questions.count == 5)
        #expect(stub.requests.count == 2)
        let delays = await stub.sleeps.delays
        let expected: [Double] = [5]
        #expect(delays == expected)
    }

    @Test func http429IsTreatedAsTheRateLimit() async throws {
        let calls = Counter()
        let stub = StubbedClient { _ in
            try calls.next() == 1 ? .code(5, status: 429) : .json("categories")
        }
        let categories = try await stub.client.categories()

        #expect(categories.count == 24)
        #expect(stub.requests.count == 2)
    }

    @Test func rateLimitTwiceThrows() async throws {
        let stub = StubbedClient { _ in .code(5) }
        await #expect(throws: OpenTriviaError.rateLimited) {
            try await stub.client.questions(amount: 5)
        }
        #expect(stub.requests.count == 2)
    }

    @Test func retryCanBeTurnedOff() async throws {
        let stub = StubbedClient(rateLimitRetryDelay: nil) { _ in .code(5) }
        await #expect(throws: OpenTriviaError.rateLimited) {
            try await stub.client.categories()
        }
        #expect(stub.requests.count == 1)
        let delays = await stub.sleeps.delays
        #expect(delays.isEmpty)
    }

    @Test func spacerKeepsRequestsFiveSecondsApart() async throws {
        let clock = FakeClock()
        let spacer = clock.spacer(interval: 5)

        try await spacer.acquire()
        try await spacer.acquire()
        try await spacer.acquire()

        let expected: [Double] = [5, 5]
        #expect(clock.recordedSleeps == expected)
        #expect(clock.now == 10)
    }

    @Test func spacerDoesNotWaitWhenEnoughTimePassed() async throws {
        let clock = FakeClock()
        let spacer = clock.spacer(interval: 5)

        try await spacer.acquire()
        clock.advance(by: 7)
        try await spacer.acquire()
        clock.advance(by: 2)
        try await spacer.acquire()

        let expected: [Double] = [3]
        #expect(clock.recordedSleeps == expected)
    }

    @Test func spacerBacksOff() async throws {
        let clock = FakeClock()
        let spacer = clock.spacer(interval: 5)

        await spacer.backOff(8)
        let wait = await spacer.waitBeforeNextRequest
        #expect(wait == 8)
        try await spacer.acquire()
        let expected: [Double] = [8]
        #expect(clock.recordedSleeps == expected)
    }

    @Test func unseenQuestionsRequestsATokenFirst() async throws {
        let stub = StubbedClient { request in
            let url = request.url?.absoluteString ?? ""
            return try url.contains("api_token.php") ? .json("token-request") : .json("questions-url3986")
        }
        let result = try await stub.client.unseenQuestions(QuestionQuery(amount: 5), token: nil)

        #expect(result.questions.count == 5)
        #expect(result.wasReset == false)
        let paths = stub.requests.compactMap { $0.url?.path }
        let expected: [String] = ["/api_token.php", "/api.php"]
        #expect(paths == expected)
        #expect(stub.lastQueryValue("token") == result.token.rawValue)
    }

    @Test func unseenQuestionsResetsAnEmptyToken() async throws {
        let questionCalls = Counter()
        let stub = StubbedClient { request in
            let url = request.url?.absoluteString ?? ""
            if url.contains("api_token.php") {
                return try .json("token-reset")
            }
            return try questionCalls.next() == 1 ? .code(4) : .json("questions-url3986")
        }
        let result = try await stub.client.unseenQuestions(QuestionQuery(amount: 5), token: SessionToken("used"))

        #expect(result.wasReset)
        #expect(result.questions.count == 5)
        let commands = stub.requests.compactMap { request in
            stub.query(of: request).first(where: { $0.name == "command" })?.value
        }
        let expected: [String] = ["reset"]
        #expect(commands == expected)
    }

    @Test func unseenQuestionsReplacesAnExpiredToken() async throws {
        let questionCalls = Counter()
        let stub = StubbedClient { request in
            let url = request.url?.absoluteString ?? ""
            if url.contains("api_token.php") {
                return try .json("token-request")
            }
            return try questionCalls.next() == 1 ? .code(3) : .json("questions-url3986")
        }
        let result = try await stub.client.unseenQuestions(QuestionQuery(amount: 5), token: SessionToken("expired"))

        #expect(result.wasReset)
        #expect(result.token.rawValue.hasPrefix("f3a1c0ffee"))
    }
}
