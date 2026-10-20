import Foundation

/// Decodes the text Open Trivia DB sends.
public enum TriviaText {
    /// Decodes `text` sent with `encoding` (`nil` for the API's default HTML entities), then turns
    /// any HTML entities left in the stored text into characters.
    public static func decode(_ text: String, encoding: TextEncoding?) throws -> String {
        let plain: String
        switch encoding {
        case .url3986:
            guard let decoded = text.removingPercentEncoding else {
                throw OpenTriviaError.undecodableText(text)
            }
            plain = decoded
        case .base64:
            guard let data = Data(base64Encoded: text), let decoded = String(data: data, encoding: .utf8) else {
                throw OpenTriviaError.undecodableText(text)
            }
            plain = decoded
        case nil:
            plain = text
        }
        return decodeHTMLEntities(plain)
    }

    private static let namedEntities: [String: String] = [
        "quot": "\"", "amp": "&", "apos": "'", "lt": "<", "gt": ">", "nbsp": "\u{00A0}",
        "ldquo": "\u{201C}", "rdquo": "\u{201D}", "lsquo": "\u{2018}", "rsquo": "\u{2019}",
        "hellip": "\u{2026}", "ndash": "\u{2013}", "mdash": "\u{2014}", "deg": "\u{00B0}",
        "eacute": "\u{00E9}", "Eacute": "\u{00C9}", "aacute": "\u{00E1}", "iacute": "\u{00ED}",
        "oacute": "\u{00F3}", "uacute": "\u{00FA}", "ntilde": "\u{00F1}", "uuml": "\u{00FC}",
        "ouml": "\u{00F6}", "auml": "\u{00E4}", "Uuml": "\u{00DC}", "Ouml": "\u{00D6}",
        "euml": "\u{00EB}", "iuml": "\u{00EF}", "Auml": "\u{00C4}", "egrave": "\u{00E8}",
        "agrave": "\u{00E0}", "ecirc": "\u{00EA}", "ocirc": "\u{00F4}", "aring": "\u{00E5}",
        "oslash": "\u{00F8}", "atilde": "\u{00E3}", "otilde": "\u{00F5}", "ccedil": "\u{00E7}", "szlig": "\u{00DF}", "shy": "\u{00AD}", "pi": "\u{03C0}",
        "times": "\u{00D7}", "divide": "\u{00F7}", "prime": "\u{2032}", "Prime": "\u{2033}",
    ]

    /// Replaces `&quot;`, `&#039;`, `&#x27;` and the other common entities. Unknown entities and
    /// lone ampersands stay as they are.
    public static func decodeHTMLEntities(_ text: String) -> String {
        guard text.contains("&") else { return text }
        var result = ""
        result.reserveCapacity(text.count)
        var index = text.startIndex
        while index < text.endIndex {
            let character = text[index]
            guard character == "&",
                  let semicolon = text[index...].prefix(12).firstIndex(of: ";")
            else {
                result.append(character)
                index = text.index(after: index)
                continue
            }
            let name = text[text.index(after: index)..<semicolon]
            if let replacement = entity(String(name)) {
                result += replacement
                index = text.index(after: semicolon)
            } else {
                result.append(character)
                index = text.index(after: index)
            }
        }
        return result
    }

    private static func entity(_ name: String) -> String? {
        if name.hasPrefix("#x") || name.hasPrefix("#X") {
            return UInt32(name.dropFirst(2), radix: 16).flatMap { scalar(from: $0) }
        }
        if name.hasPrefix("#") {
            return UInt32(name.dropFirst()).flatMap { scalar(from: $0) }
        }
        return namedEntities[name]
    }

    private static func scalar(from value: UInt32) -> String? {
        guard let scalar = Unicode.Scalar(value) else { return nil }
        return String(Character(scalar))
    }
}

/// A small, fast random number generator with a seed (SplitMix64), for answer orders that repeat
/// from run to run, in tests and previews.
public struct SeededRandomNumberGenerator: RandomNumberGenerator, Sendable {
    private var state: UInt64

    public init(seed: UInt64) {
        state = seed
    }

    public mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

/// How to credit Open Trivia DB. Its questions are licensed under Creative Commons
/// Attribution-ShareAlike 4.0 International (CC BY-SA 4.0).
public enum OpenTriviaAttribution {
    /// "Questions from Open Trivia DB (opentdb.com), licensed under CC BY-SA 4.0."
    public static let text = "Questions from Open Trivia DB (opentdb.com), licensed under CC BY-SA 4.0."
    /// The short form for a footer.
    public static let shortText = "Questions: Open Trivia DB · CC BY-SA 4.0"
    public static let websiteURL = URL(string: "https://opentdb.com")!
    public static let licenseName = "CC BY-SA 4.0"
    public static let licenseURL = URL(string: "https://creativecommons.org/licenses/by-sa/4.0/")!
}
