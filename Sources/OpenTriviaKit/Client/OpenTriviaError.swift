import Foundation

/// Errors thrown by ``OpenTriviaClient``.
///
/// The first five cases are the API's response codes 1 to 5 (see ``ResponseCode``).
public enum OpenTriviaError: Error, Equatable, Sendable, LocalizedError {
    /// Response code 1: not enough questions for the query. Ask for fewer, or widen the filters.
    case noResults
    /// Response code 2: an argument is not valid.
    case invalidParameter
    /// Response code 3: the session token does not exist or has expired. Request a new one.
    case tokenNotFound
    /// Response code 4: the session token has returned every question for the query. Reset it.
    case tokenEmpty
    /// Response code 5 or HTTP 429: still rate limited after the retry. Open Trivia DB allows one
    /// request every 5 seconds per IP address.
    case rateLimited
    /// A response code this version does not know.
    case unknownResponseCode(Int)
    /// `amount` must be between 1 and 50; nothing was sent.
    case invalidAmount(Int)
    /// An unsuccessful HTTP status other than 429.
    case http(statusCode: Int, url: URL)
    /// The response was not JSON of the expected shape.
    case decoding(type: String, description: String)
    /// A string could not be decoded from the requested ``TextEncoding``.
    case undecodableText(String)
    /// The request could not be completed (offline, timed out, cancelled…).
    case transport(URLError)
    /// The response was not an HTTP response.
    case invalidResponse

    /// The error for an API response code; `nil` for 0 (success).
    public init?(responseCode: Int) {
        if let code = ResponseCode(rawValue: responseCode) {
            guard let error = code.error else { return nil }
            self = error
        } else {
            self = .unknownResponseCode(responseCode)
        }
    }

    /// The API response code behind this error, when it came from one.
    public var responseCode: ResponseCode? {
        switch self {
        case .noResults: return .noResults
        case .invalidParameter: return .invalidParameter
        case .tokenNotFound: return .tokenNotFound
        case .tokenEmpty: return .tokenEmpty
        case .rateLimited: return .rateLimit
        default: return nil
        }
    }

    public var errorDescription: String? {
        switch self {
        case .noResults:
            return "Open Trivia DB doesn't have enough questions for this choice. Try another difficulty or fewer questions."
        case .invalidParameter:
            return "Open Trivia DB did not accept the request's arguments."
        case .tokenNotFound:
            return "The trivia session has expired."
        case .tokenEmpty:
            return "You have answered every question available for this choice."
        case .rateLimited:
            return "Open Trivia DB allows one request every 5 seconds. Try again in a moment."
        case let .unknownResponseCode(code):
            return "Open Trivia DB answered with response code \(code)."
        case let .invalidAmount(amount):
            return "Ask for 1 to 50 questions, not \(amount)."
        case let .http(statusCode, _):
            return "Open Trivia DB answered with HTTP status \(statusCode)."
        case let .decoding(type, _):
            return "Open Trivia DB sent data that could not be read as \(type)."
        case .undecodableText:
            return "Open Trivia DB sent text that could not be decoded."
        case let .transport(error):
            return error.localizedDescription
        case .invalidResponse:
            return "Open Trivia DB sent an invalid response."
        }
    }
}
