import Foundation

/// Settings of an ``OpenTriviaClient``.
public struct OpenTriviaConfiguration: Sendable {
    /// `https://opentdb.com`.
    public static let defaultBaseURL = URL(string: "https://opentdb.com")!

    /// Where requests go. Change it to point at a proxy or a local stub server.
    public var baseURL: URL
    /// The session that performs requests. Give it a `URLProtocol` subclass to stub responses.
    public var session: URLSession
    /// How question text is encoded on the wire; the client always decodes it to plain text.
    public var encoding: TextEncoding
    /// The least time between two requests, in seconds; `nil` turns spacing off. Open Trivia DB
    /// allows one request every 5 seconds per IP address.
    public var minimumRequestInterval: TimeInterval?
    /// How long to wait before the one retry of a rate-limited request (response code 5 or HTTP
    /// 429); `nil` throws ``OpenTriviaError/rateLimited`` straight away.
    public var rateLimitRetryDelay: TimeInterval?
    /// Sent as `User-Agent`.
    public var userAgent: String?
    /// The request timeout in seconds.
    public var timeout: TimeInterval

    public init(
        baseURL: URL = OpenTriviaConfiguration.defaultBaseURL,
        session: URLSession = .shared,
        encoding: TextEncoding = .url3986,
        minimumRequestInterval: TimeInterval? = 5,
        rateLimitRetryDelay: TimeInterval? = 5,
        userAgent: String? = "OpenTriviaKit (+https://github.com/halilozel1903/OpenTriviaKit)",
        timeout: TimeInterval = 20
    ) {
        self.baseURL = baseURL
        self.session = session
        self.encoding = encoding
        self.minimumRequestInterval = minimumRequestInterval
        self.rateLimitRetryDelay = rateLimitRetryDelay
        self.userAgent = userAgent
        self.timeout = timeout
    }
}

/// What to ask `api.php` for.
public struct QuestionQuery: Hashable, Sendable {
    /// The most questions one request may return.
    public static let maxAmount = 50

    /// How many questions, 1 to 50.
    public var amount: Int
    /// A ``TriviaCategory/id``; `nil` for any category.
    public var category: Int?
    /// `nil` for any difficulty.
    public var difficulty: Difficulty?
    /// `nil` for both kinds.
    public var type: QuestionType?
    /// A session token, so questions are not repeated.
    public var token: SessionToken?

    public init(
        amount: Int = 10,
        category: Int? = nil,
        difficulty: Difficulty? = nil,
        type: QuestionType? = nil,
        token: SessionToken? = nil
    ) {
        self.amount = amount
        self.category = category
        self.difficulty = difficulty
        self.type = type
        self.token = token
    }

    func queryItems(encoding: TextEncoding) -> [URLQueryItem] {
        var items = [URLQueryItem(name: "amount", value: String(amount))]
        if let category { items.append(URLQueryItem(name: "category", value: String(category))) }
        if let difficulty { items.append(URLQueryItem(name: "difficulty", value: difficulty.rawValue)) }
        if let type { items.append(URLQueryItem(name: "type", value: type.rawValue)) }
        items.append(URLQueryItem(name: "encode", value: encoding.rawValue))
        if let token { items.append(URLQueryItem(name: "token", value: token.rawValue)) }
        return items
    }
}
