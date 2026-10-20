import Foundation
@testable import OpenTriviaKit

/// Recorded-shape JSON responses in `Fixtures/`. The questions are written for the tests; the
/// shapes are Open Trivia DB's.
enum Fixture {
    struct Missing: Error {
        let name: String
    }

    static func data(_ name: String) throws -> Data {
        guard let url = Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "Fixtures") else {
            throw Missing(name: name)
        }
        return try Data(contentsOf: url)
    }
}

/// A canned HTTP response.
struct StubResponse: Sendable {
    var status: Int
    var headers: [String: String]
    var body: Data

    static func json(_ fixture: String, status: Int = 200) throws -> StubResponse {
        try StubResponse(status: status, headers: ["Content-Type": "application/json"], body: Fixture.data(fixture))
    }

    /// A body with only a response code, like Open Trivia DB's error answers.
    static func code(_ code: Int, status: Int = 200) -> StubResponse {
        let body = Data(#"{"response_code":\#(code),"results":[]}"#.utf8)
        return StubResponse(status: status, headers: ["Content-Type": "application/json"], body: body)
    }

    static func status(_ status: Int) -> StubResponse {
        StubResponse(status: status, headers: [:], body: Data())
    }
}

typealias StubHandler = @Sendable (URLRequest) throws -> StubResponse

/// Answers requests from a handler registered for the request's host, so every test can run in
/// parallel with its own host. Nothing ever reaches the network.
final class StubURLProtocol: URLProtocol, @unchecked Sendable {
    override class func canInit(with request: URLRequest) -> Bool {
        true
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    override func startLoading() {
        guard let url = request.url, let host = url.host, let handler = StubRegistry.shared.handler(for: host) else {
            client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }
        StubRegistry.shared.record(request, for: host)
        do {
            let stub = try handler(request)
            guard let response = HTTPURLResponse(url: url, statusCode: stub.status, httpVersion: "HTTP/1.1", headerFields: stub.headers) else {
                client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
                return
            }
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: stub.body)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
        }
    }

    override func stopLoading() {}
}

final class StubRegistry: @unchecked Sendable {
    static let shared = StubRegistry()

    private let lock = NSLock()
    private var handlers: [String: StubHandler] = [:]
    private var requests: [String: [URLRequest]] = [:]

    func register(_ handler: @escaping StubHandler, for host: String) {
        lock.withLock { handlers[host] = handler }
    }

    func handler(for host: String) -> StubHandler? {
        lock.withLock { handlers[host] }
    }

    func record(_ request: URLRequest, for host: String) {
        lock.withLock { requests[host, default: []].append(request) }
    }

    func requests(for host: String) -> [URLRequest] {
        lock.withLock { requests[host] ?? [] }
    }
}

/// Collects the waits a client asked for, without waiting.
actor SleepRecorder {
    private(set) var delays: [TimeInterval] = []

    func record(_ delay: TimeInterval) {
        delays.append(delay)
    }
}

/// Counts calls from a `@Sendable` handler.
final class Counter: @unchecked Sendable {
    private let lock = NSLock()
    private var count = 0

    /// Adds one and returns the new count.
    func next() -> Int {
        lock.withLock {
            count += 1
            return count
        }
    }

    var value: Int {
        lock.withLock { count }
    }
}

/// A client wired to the stub, on a host of its own, without request spacing.
struct StubbedClient {
    let host: String
    let client: OpenTriviaClient
    let sleeps: SleepRecorder

    init(
        encoding: TextEncoding = .url3986,
        rateLimitRetryDelay: TimeInterval? = 5,
        handler: @escaping StubHandler
    ) {
        host = "stub-" + UUID().uuidString.lowercased() + ".opentdb.test"
        StubRegistry.shared.register(handler, for: host)
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubURLProtocol.self]
        let session = URLSession(configuration: configuration)
        let recorder = SleepRecorder()
        sleeps = recorder
        client = OpenTriviaClient(
            configuration: OpenTriviaConfiguration(
                baseURL: URL(string: "https://" + host)!,
                session: session,
                encoding: encoding,
                minimumRequestInterval: nil,
                rateLimitRetryDelay: rateLimitRetryDelay
            ),
            spacer: nil,
            sleep: { delay in await recorder.record(delay) }
        )
    }

    /// Every request the client sent, in order.
    var requests: [URLRequest] {
        StubRegistry.shared.requests(for: host)
    }

    var lastPath: String? {
        requests.last?.url?.path
    }

    func query(of request: URLRequest?) -> [URLQueryItem] {
        guard let url = request?.url,
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        else { return [] }
        return components.queryItems ?? []
    }

    /// The value of a query item of the last request.
    func lastQueryValue(_ name: String) -> String? {
        query(of: requests.last).first(where: { $0.name == name })?.value
    }
}

/// A clock that only moves when told to, or when something sleeps on it.
final class FakeClock: @unchecked Sendable {
    private let lock = NSLock()
    private var time: TimeInterval = 0
    private var sleeps: [TimeInterval] = []

    var now: TimeInterval {
        lock.withLock { time }
    }

    var recordedSleeps: [TimeInterval] {
        lock.withLock { sleeps }
    }

    func advance(by seconds: TimeInterval) {
        lock.withLock { time += seconds }
    }

    func sleep(_ seconds: TimeInterval) {
        lock.withLock {
            sleeps.append(seconds)
            time += seconds
        }
    }

    func spacer(interval: TimeInterval) -> RequestSpacer {
        RequestSpacer(
            interval: interval,
            now: { [self] in self.now },
            sleep: { [self] seconds in self.sleep(seconds) }
        )
    }
}

/// Questions for session tests, without a network.
enum SampleQuestions {
    static func make(_ difficulties: [Difficulty]) -> [TriviaQuestion] {
        difficulties.enumerated().map { index, difficulty in
            TriviaQuestion(
                category: "General Knowledge",
                type: .multiple,
                difficulty: difficulty,
                question: "Question \(index + 1)?",
                correctAnswer: "Right \(index + 1)",
                incorrectAnswers: ["Wrong A", "Wrong B", "Wrong C"]
            )
        }
    }
}
