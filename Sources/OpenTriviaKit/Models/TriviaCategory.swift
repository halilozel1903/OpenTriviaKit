import Foundation

/// A question category (`api_category.php`), such as "Science & Nature" or
/// "Entertainment: Video Games".
public struct TriviaCategory: Codable, Hashable, Sendable, Identifiable {
    /// The id to pass as `category` (9 to 32 at the time of writing).
    public let id: Int
    /// The full name, for example "Entertainment: Video Games".
    public let name: String

    public init(id: Int, name: String) {
        self.id = id
        self.name = name
    }

    /// The part of the name before ": ", for example "Entertainment", or `nil` when there is none.
    public var group: String? {
        guard let range = name.range(of: ": ") else { return nil }
        return String(name[..<range.lowerBound])
    }

    /// The name without its group, for example "Video Games".
    public var title: String {
        guard let range = name.range(of: ": ") else { return name }
        return String(name[range.upperBound...])
    }
}

struct CategoryList: Decodable {
    let triviaCategories: [TriviaCategory]

    enum CodingKeys: String, CodingKey {
        case triviaCategories = "trivia_categories"
    }
}

/// How many verified questions a category has, by difficulty (`api_count.php`).
public struct CategoryQuestionCount: Codable, Hashable, Sendable {
    public let categoryID: Int
    public let total: Int
    public let easy: Int
    public let medium: Int
    public let hard: Int

    public init(categoryID: Int, total: Int, easy: Int, medium: Int, hard: Int) {
        self.categoryID = categoryID
        self.total = total
        self.easy = easy
        self.medium = medium
        self.hard = hard
    }

    /// The count for one difficulty, or the total for `nil`.
    public func count(for difficulty: Difficulty?) -> Int {
        switch difficulty {
        case nil: return total
        case .easy: return easy
        case .medium: return medium
        case .hard: return hard
        }
    }

    enum CodingKeys: String, CodingKey {
        case categoryID = "category_id"
        case counts = "category_question_count"
    }

    enum CountKeys: String, CodingKey {
        case total = "total_question_count"
        case easy = "total_easy_question_count"
        case medium = "total_medium_question_count"
        case hard = "total_hard_question_count"
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        categoryID = try container.decodeFlexibleInt(forKey: .categoryID)
        let counts = try container.nestedContainer(keyedBy: CountKeys.self, forKey: .counts)
        total = try counts.decodeFlexibleInt(forKey: .total)
        easy = try counts.decodeFlexibleInt(forKey: .easy)
        medium = try counts.decodeFlexibleInt(forKey: .medium)
        hard = try counts.decodeFlexibleInt(forKey: .hard)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(categoryID, forKey: .categoryID)
        var counts = container.nestedContainer(keyedBy: CountKeys.self, forKey: .counts)
        try counts.encode(total, forKey: .total)
        try counts.encode(easy, forKey: .easy)
        try counts.encode(medium, forKey: .medium)
        try counts.encode(hard, forKey: .hard)
    }
}

/// Question totals of the whole database or of one category.
public struct QuestionTotals: Codable, Hashable, Sendable {
    /// Every question, whatever its state.
    public let total: Int
    /// Questions waiting for review.
    public let pending: Int
    /// Questions the API serves.
    public let verified: Int
    /// Questions that were turned down.
    public let rejected: Int

    public init(total: Int, pending: Int, verified: Int, rejected: Int) {
        self.total = total
        self.pending = pending
        self.verified = verified
        self.rejected = rejected
    }

    enum CodingKeys: String, CodingKey {
        case total = "total_num_of_questions"
        case pending = "total_num_of_pending_questions"
        case verified = "total_num_of_verified_questions"
        case rejected = "total_num_of_rejected_questions"
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        total = try container.decodeFlexibleInt(forKey: .total)
        pending = try container.decodeFlexibleIntIfPresent(forKey: .pending) ?? 0
        verified = try container.decodeFlexibleInt(forKey: .verified)
        rejected = try container.decodeFlexibleIntIfPresent(forKey: .rejected) ?? 0
    }
}

/// Question totals of the whole database and of every category (`api_count_global.php`).
public struct GlobalQuestionCount: Hashable, Sendable, Decodable {
    public let overall: QuestionTotals
    /// Totals by category id.
    public let categories: [Int: QuestionTotals]

    public init(overall: QuestionTotals, categories: [Int: QuestionTotals]) {
        self.overall = overall
        self.categories = categories
    }

    enum CodingKeys: String, CodingKey {
        case overall
        case categories
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        overall = try container.decode(QuestionTotals.self, forKey: .overall)
        let raw = try container.decodeIfPresent([String: QuestionTotals].self, forKey: .categories) ?? [:]
        var categories: [Int: QuestionTotals] = [:]
        for (key, totals) in raw {
            if let id = Int(key) {
                categories[id] = totals
            }
        }
        self.categories = categories
    }
}

extension KeyedDecodingContainer {
    /// An integer sent as a number or as a string of digits.
    func decodeFlexibleInt(forKey key: Key) throws -> Int {
        if let value = try? decode(Int.self, forKey: key) {
            return value
        }
        let text = try decode(String.self, forKey: key)
        guard let value = Int(text.trimmingCharacters(in: .whitespaces)) else {
            throw DecodingError.dataCorruptedError(forKey: key, in: self, debugDescription: "Expected an integer, got \"\(text)\"")
        }
        return value
    }

    func decodeFlexibleIntIfPresent(forKey key: Key) throws -> Int? {
        guard contains(key), try !decodeNil(forKey: key) else { return nil }
        return try decodeFlexibleInt(forKey: key)
    }
}
