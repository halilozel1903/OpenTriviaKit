import Foundation

/// How hard a question is.
public enum Difficulty: String, Codable, CaseIterable, Hashable, Sendable {
    case easy
    case medium
    case hard

    /// "Easy", "Medium" or "Hard".
    public var title: String {
        rawValue.prefix(1).uppercased() + rawValue.dropFirst()
    }
}

/// The kind of a question.
public enum QuestionType: String, Codable, CaseIterable, Hashable, Sendable {
    /// Four answers, one of them correct.
    case multiple
    /// True or false.
    case boolean

    /// "Multiple Choice" or "True / False".
    public var title: String {
        switch self {
        case .multiple: return "Multiple Choice"
        case .boolean: return "True / False"
        }
    }
}

/// How Open Trivia DB encodes the text of questions and answers (`encode=`).
///
/// Without an encoding the API sends HTML entities (`&quot;`, `&#039;`). Both encodings here are
/// lossless; ``OpenTriviaClient`` decodes them, so the models always hold plain text.
public enum TextEncoding: String, CaseIterable, Hashable, Sendable {
    /// RFC 3986 percent-encoding (`encode=url3986`), the default.
    case url3986
    /// Base64 (`encode=base64`).
    case base64
}

/// The `response_code` Open Trivia DB puts in every question and token response.
public enum ResponseCode: Int, CaseIterable, Hashable, Sendable {
    /// 0: the request succeeded.
    case success = 0
    /// 1: there are not enough questions for the query (for example 50 hard questions in a small
    /// category).
    case noResults = 1
    /// 2: an argument is not valid.
    case invalidParameter = 2
    /// 3: the session token does not exist (they expire after 6 hours without use).
    case tokenNotFound = 3
    /// 4: the session token has returned every question for the query; reset it.
    case tokenEmpty = 4
    /// 5: too many requests. Each IP address may make one request every 5 seconds.
    case rateLimit = 5

    /// The error this code stands for, or `nil` for ``success``.
    public var error: OpenTriviaError? {
        switch self {
        case .success: return nil
        case .noResults: return .noResults
        case .invalidParameter: return .invalidParameter
        case .tokenNotFound: return .tokenNotFound
        case .tokenEmpty: return .tokenEmpty
        case .rateLimit: return .rateLimited
        }
    }
}

/// A session token: while it is sent with requests, Open Trivia DB never returns the same question
/// twice. Tokens expire after 6 hours without use.
public struct SessionToken: RawRepresentable, Codable, Hashable, Sendable, CustomStringConvertible {
    public let rawValue: String

    public init(rawValue: String) {
        self.rawValue = rawValue
    }

    public init(_ value: String) {
        self.rawValue = value
    }

    public var description: String { rawValue }
}
