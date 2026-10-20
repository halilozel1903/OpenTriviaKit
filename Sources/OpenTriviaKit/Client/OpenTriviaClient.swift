import Foundation

/// A client for [Open Trivia DB](https://opentdb.com), the free, user-contributed trivia
/// question database.
///
/// ```swift
/// let trivia = OpenTriviaClient()
/// let categories = try await trivia.categories()
/// let questions = try await trivia.questions(amount: 10, category: 17, difficulty: .medium, type: .multiple)
/// let answers = questions[0].shuffledAnswers()     // answers.answers, answers.correctIndex
/// ```
///
/// Open Trivia DB allows **one request every 5 seconds per IP address** and answers faster callers
/// with response code 5. The client spaces its own requests 5 seconds apart, and retries a
/// rate-limited request once after 5 seconds before throwing ``OpenTriviaError/rateLimited``.
/// Share one client (``shared``) so the whole app shares one spacer.
///
/// Question text is requested in RFC 3986 encoding (or Base64) and decoded, so models hold plain
/// text without HTML entities.
///
/// The questions are licensed under CC BY-SA 4.0: credit Open Trivia DB where you show them
/// (``OpenTriviaAttribution``).
public final class OpenTriviaClient: Sendable {
    /// A client with the default configuration, shared by everyone who uses it, so they share one
    /// request spacer.
    public static let shared = OpenTriviaClient()

    public let configuration: OpenTriviaConfiguration
    /// The spacer requests wait on, or `nil` when spacing is off.
    public let spacer: RequestSpacer?
    private let sleep: @Sendable (TimeInterval) async throws -> Void

    /// A client with its own spacer, built from `configuration.minimumRequestInterval`.
    public convenience init(configuration: OpenTriviaConfiguration = OpenTriviaConfiguration()) {
        let spacer = configuration.minimumRequestInterval.map { RequestSpacer(interval: $0) }
        self.init(configuration: configuration, spacer: spacer)
    }

    /// A client with an explicit spacer (pass one spacer to several clients to share it) and, for
    /// tests, a custom way to wait before the retry.
    public init(
        configuration: OpenTriviaConfiguration,
        spacer: RequestSpacer?,
        sleep: @escaping @Sendable (TimeInterval) async throws -> Void = { seconds in
            try await Task.sleep(nanoseconds: UInt64(max(0, seconds) * 1_000_000_000))
        }
    ) {
        self.configuration = configuration
        self.spacer = spacer
        self.sleep = sleep
    }

    // MARK: - Questions

    /// Questions matching `query` (`api.php`).
    ///
    /// - Throws: ``OpenTriviaError/invalidAmount(_:)`` before sending anything when the amount is
    ///   not 1 to 50; ``OpenTriviaError/noResults`` when there are not enough questions;
    ///   ``OpenTriviaError/tokenEmpty`` when the token has returned them all.
    public func questions(_ query: QuestionQuery) async throws -> [TriviaQuestion] {
        guard (1...QuestionQuery.maxAmount).contains(query.amount) else {
            throw OpenTriviaError.invalidAmount(query.amount)
        }
        let encoding = configuration.encoding
        let list: QuestionList = try await get("api.php", query: query.queryItems(encoding: encoding))
        return try list.results.map { try $0.decoded(encoding) }
    }

    /// Questions (`api.php`).
    ///
    /// - Parameters:
    ///   - amount: 1 to 50.
    ///   - category: A ``TriviaCategory/id``, or `nil` for any.
    ///   - difficulty: `nil` for any.
    ///   - type: `nil` for multiple choice and true or false.
    ///   - token: A session token, so questions are not repeated.
    public func questions(
        amount: Int = 10,
        category: Int? = nil,
        difficulty: Difficulty? = nil,
        type: QuestionType? = nil,
        token: SessionToken? = nil
    ) async throws -> [TriviaQuestion] {
        try await questions(QuestionQuery(amount: amount, category: category, difficulty: difficulty, type: type, token: token))
    }

    /// Questions that were not returned before, using a session token: requests a token when
    /// `token` is `nil`, requests a new one when it expired, and resets it once it has returned
    /// every question for the query. Keep the returned token for the next call.
    public func unseenQuestions(_ query: QuestionQuery, token: SessionToken?) async throws -> TokenedQuestions {
        var current: SessionToken
        if let token {
            current = token
        } else {
            current = try await requestToken()
        }
        var recovered = false
        while true {
            var tokened = query
            tokened.token = current
            do {
                let questions = try await questions(tokened)
                return TokenedQuestions(questions: questions, token: current, wasReset: recovered)
            } catch OpenTriviaError.tokenNotFound where !recovered {
                current = try await requestToken()
                recovered = true
            } catch OpenTriviaError.tokenEmpty where !recovered {
                current = try await resetToken(current)
                recovered = true
            }
        }
    }

    // MARK: - Categories and counts

    /// Every category (`api_category.php`), in the API's order.
    public func categories() async throws -> [TriviaCategory] {
        let list: CategoryList = try await get("api_category.php")
        return list.triviaCategories
    }

    /// How many verified questions a category has, by difficulty (`api_count.php`).
    public func questionCount(category: Int) async throws -> CategoryQuestionCount {
        try await get("api_count.php", query: [URLQueryItem(name: "category", value: String(category))])
    }

    /// Question totals of the whole database and every category (`api_count_global.php`).
    public func globalQuestionCount() async throws -> GlobalQuestionCount {
        try await get("api_count_global.php")
    }

    // MARK: - Session tokens

    /// A new session token (`api_token.php?command=request`).
    public func requestToken() async throws -> SessionToken {
        let response: TokenResponse = try await get("api_token.php", query: [URLQueryItem(name: "command", value: "request")])
        return SessionToken(response.token)
    }

    /// Empties a token's memory so it can return every question again
    /// (`api_token.php?command=reset`). Returns the token to keep using.
    public func resetToken(_ token: SessionToken) async throws -> SessionToken {
        let response: TokenResponse = try await get("api_token.php", query: [
            URLQueryItem(name: "command", value: "reset"),
            URLQueryItem(name: "token", value: token.rawValue),
        ])
        return SessionToken(response.token)
    }

    // MARK: - Requests

    /// Builds the request for a path below the base URL. Exposed for tests and debugging.
    public func request(path: String, query: [URLQueryItem] = []) throws -> URLRequest {
        let url = configuration.baseURL.appendingPathComponent(path)
        guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            throw OpenTriviaError.transport(URLError(.badURL))
        }
        if !query.isEmpty {
            components.queryItems = query
        }
        guard let finalURL = components.url else {
            throw OpenTriviaError.transport(URLError(.badURL))
        }
        var request = URLRequest(url: finalURL, timeoutInterval: configuration.timeout)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let userAgent = configuration.userAgent {
            request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        }
        return request
    }

    /// Fetches and decodes a path, after checking its response code. Use it for endpoints this
    /// client has no method for.
    public func get<T: Decodable>(_ path: String, query: [URLQueryItem] = [], as type: T.Type = T.self) async throws -> T {
        let body = try await data(for: request(path: path, query: query))
        do {
            return try JSONDecoder().decode(T.self, from: body)
        } catch {
            throw OpenTriviaError.decoding(type: String(describing: T.self), description: String(describing: error))
        }
    }

    /// Performs a request: waits for the spacer, maps HTTP statuses and response codes to errors,
    /// and retries a rate-limited request once.
    func data(for request: URLRequest) async throws -> Data {
        var retried = false
        while true {
            if let spacer {
                try await spacer.acquire()
            }
            do {
                return try await attempt(request)
            } catch OpenTriviaError.rateLimited {
                guard !retried, let delay = configuration.rateLimitRetryDelay else {
                    throw OpenTriviaError.rateLimited
                }
                retried = true
                try await sleep(delay)
            }
        }
    }

    private func attempt(_ request: URLRequest) async throws -> Data {
        let result: (Data, URLResponse)
        do {
            result = try await configuration.session.data(for: request)
        } catch let error as URLError {
            throw OpenTriviaError.transport(error)
        }
        let (data, response) = result
        guard let http = response as? HTTPURLResponse else {
            throw OpenTriviaError.invalidResponse
        }
        if http.statusCode == 429 {
            throw OpenTriviaError.rateLimited
        }
        // Read the response code first: some errors come with a non-200 status.
        if let envelope = try? JSONDecoder().decode(ResponseEnvelope.self, from: data),
           let code = envelope.responseCode,
           let error = OpenTriviaError(responseCode: code) {
            throw error
        }
        guard (200..<300).contains(http.statusCode) else {
            throw OpenTriviaError.http(statusCode: http.statusCode, url: request.url ?? configuration.baseURL)
        }
        return data
    }
}

/// Questions fetched with a session token, and the token to send next time.
public struct TokenedQuestions: Hashable, Sendable {
    public let questions: [TriviaQuestion]
    public let token: SessionToken
    /// Whether the token was reset or replaced to get these questions, so earlier questions may
    /// come up again.
    public let wasReset: Bool

    public init(questions: [TriviaQuestion], token: SessionToken, wasReset: Bool) {
        self.questions = questions
        self.token = token
        self.wasReset = wasReset
    }
}
