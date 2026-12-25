<p align="center">
  <img src="docs/banner.svg" alt="OpenTriviaKit: a Swift client for Open Trivia DB with an Apple TV and iPhone quiz game" width="100%">
</p>

<p align="center">
  <a href="https://github.com/halilozel1903/OpenTriviaKit/actions/workflows/ci.yml"><img src="https://github.com/halilozel1903/OpenTriviaKit/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <img src="https://img.shields.io/badge/Swift-6.2%2B-F05138?logo=swift&logoColor=white" alt="Swift 6.2 or newer">
  <img src="https://img.shields.io/badge/tvOS-17%2B-000000?logo=apple" alt="tvOS 17+">
  <img src="https://img.shields.io/badge/iOS-17%2B-000000?logo=apple" alt="iOS 17+">
  <img src="https://img.shields.io/badge/macOS-14%2B-000000?logo=apple" alt="macOS 14+">
  <img src="https://img.shields.io/badge/SPM-compatible-brightgreen" alt="Swift Package Manager">
  <a href="https://creativecommons.org/licenses/by-sa/4.0/"><img src="https://img.shields.io/badge/questions-CC%20BY--SA%204.0-EF9421" alt="Questions: CC BY-SA 4.0"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue" alt="MIT License"></a>
</p>

**OpenTriviaKit** is a Swift client for [Open Trivia DB](https://opentdb.com), the free, user-contributed trivia question database, with an example quiz game for **Apple TV and iPhone**. Ask for questions by category, difficulty and type, list the categories and how many questions each has, and use session tokens so a player never sees the same question twice. Every endpoint is an `async throws` method returning typed models; question text is requested encoded and decoded for you, answers come shuffled with the index of the correct one, and a `QuizSession` keeps the score, streak and progress. The client respects Open Trivia DB's rate limit of one request every 5 seconds on its own. No API key, no dependencies.

```swift
import OpenTriviaKit

let trivia = OpenTriviaClient()

let questions = try await trivia.questions(amount: 10, category: 17, difficulty: .medium, type: .multiple)
let first = questions[0]
print(first.question)                    // plain text, no HTML entities
let answers = first.shuffledAnswers()
print(answers.answers)                   // four answers in a random order
print(answers.correctIndex)              // where the correct one is
```

> [!IMPORTANT]
> **The questions are not part of this package.** They come live from [Open Trivia DB](https://opentdb.com) every time you ask, and are licensed by Open Trivia DB under [Creative Commons Attribution-ShareAlike 4.0 International (CC BY-SA 4.0)](https://creativecommons.org/licenses/by-sa/4.0/). If you show them, credit Open Trivia DB (see [Data attribution](#data-attribution)). The MIT license of this repository covers the Swift code only.

## Screenshots

Captured by CI from the example game, *Trivia Night*, on an Apple TV 4K and an iPhone simulator. Every screen shows live data from Open Trivia DB at the time of the capture: the real category list with its question counts, and real medium "Science & Nature" multiple choice questions. The countdown is held still for the capture; nothing else is staged.

| Categories | Question | Answer revealed |
| :---: | :---: | :---: |
| <img src="docs/screenshots/tv-categories.png" alt="Apple TV: the category grid with the difficulty picker, each category with its artwork and its number of questions from Open Trivia DB" width="280"> | <img src="docs/screenshots/tv-question.png" alt="Apple TV: a live Science &amp; Nature question with the countdown ring, the score and streak, and four focusable answer buttons" width="280"> | <img src="docs/screenshots/tv-answer.png" alt="Apple TV: the same kind of question after a wrong pick, with the pick in red, the correct answer revealed in green and the Next Question button focused" width="280"> |

| iPhone |
| :---: |
| <img src="docs/screenshots/iphone-question.png" alt="iPhone: a live Science &amp; Nature question with progress, score, streak, the countdown ring and four answer buttons" width="250"> |

## Features

- **Every Open Trivia DB endpoint**: questions (`api.php`), categories (`api_category.php`), per-category counts (`api_count.php`), global counts (`api_count_global.php`) and session tokens (`api_token.php`, request and reset).
- **Plain text out**: questions are requested with `encode=url3986` (or Base64) and decoded, so there are no `&quot;` or `&#039;` in your UI. Leftover entities in stored text are decoded too.
- **Typed response codes**: codes 1 to 5 become `OpenTriviaError` cases you can `catch`.
- **Rate limit handled**: requests are spaced 5 seconds apart, and a rate-limited request (code 5 or HTTP 429) is retried once after 5 seconds.
- **No repeats**: `unseenQuestions(_:token:)` requests a session token, replaces it when it expires and resets it when it runs out.
- **Game-ready answers**: `shuffledAnswers()` returns the answers in display order with the correct index; true or false questions always read True, then False. Seed it for a repeatable order.
- **`QuizSession`**: score with difficulty points and a streak bonus, streak and best streak, progress, accuracy, timeouts.
- **Apple TV and iPhone example** with a category grid, difficulty picker, focusable answer buttons, a timer ring and a results screen.
- Swift 6 strict concurrency, `Sendable` models, no dependencies.

## API coverage

| Endpoint | Method | Returns |
| --- | --- | --- |
| `api.php` | `questions(amount:category:difficulty:type:token:)`, `questions(_:)` | `[TriviaQuestion]` |
| `api.php` with a token | `unseenQuestions(_:token:)` | `TokenedQuestions` (questions and the token to keep) |
| `api_category.php` | `categories()` | `[TriviaCategory]` |
| `api_count.php` | `questionCount(category:)` | `CategoryQuestionCount` (total, easy, medium, hard) |
| `api_count_global.php` | `globalQuestionCount()` | `GlobalQuestionCount` (overall and by category id) |
| `api_token.php?command=request` | `requestToken()` | `SessionToken` |
| `api_token.php?command=reset` | `resetToken(_:)` | `SessionToken` |
| any path | `get(_:query:as:)` | any `Decodable`, after the response code check |

| Response code | Meaning | Error |
| :---: | --- | --- |
| 0 | Success | none |
| 1 | Not enough questions for the query | `.noResults` |
| 2 | Invalid parameter | `.invalidParameter` |
| 3 | Session token not found (expired) | `.tokenNotFound` |
| 4 | Session token has returned every question | `.tokenEmpty` |
| 5 | Rate limit: one request per 5 seconds per IP | `.rateLimited` (after one retry) |

## Installation

In Xcode choose **File › Add Package Dependencies…** and enter:

```
https://github.com/halilozel1903/OpenTriviaKit
```

Or add it to `Package.swift`:

```swift
dependencies: [
    .package(url: "https://github.com/halilozel1903/OpenTriviaKit", from: "1.1.0")
],
targets: [
    .target(name: "MyApp", dependencies: [
        .product(name: "OpenTriviaKit", package: "OpenTriviaKit"),
    ])
]
```

## Usage

### Questions

```swift
let trivia = OpenTriviaClient.shared   // share one client so the app shares one rate limiter

// Any category, any difficulty, both kinds.
let mixed = try await trivia.questions(amount: 10)

// Or build a query.
let query = QuestionQuery(amount: 20, category: 22, difficulty: .hard, type: .boolean)
let geography = try await trivia.questions(query)

for question in geography {
    question.category          // "Geography"
    question.categoryTitle     // "Geography"; "Video Games" for "Entertainment: Video Games"
    question.type              // .multiple or .boolean
    question.difficulty        // .easy, .medium or .hard
    question.question          // decoded plain text
    question.correctAnswer
    question.incorrectAnswers
}
```

`amount` must be 1 to 50; anything else throws `OpenTriviaError.invalidAmount` without sending a request. To get Base64 on the wire instead of RFC 3986 percent-encoding, set `OpenTriviaConfiguration(encoding: .base64)`; the models are the same either way.

### Shuffled answers

```swift
let answers = question.shuffledAnswers()
answers.answers        // ["Tisza", "Danube", "Maros", "Dráva"] in a random order
answers.correctIndex   // 0
answers.isCorrect(2)   // false

// A repeatable order, for tests and previews.
var generator = SeededRandomNumberGenerator(seed: 42)
let fixed = question.shuffledAnswers(using: &generator)
```

### Playing a game

```swift
var quiz = QuizSession(questions: questions)

if let round = quiz.current {
    show(round.question.question, round.answers.answers)
}
let outcome = quiz.answer(2)      // .correct or .incorrect; nil if already answered
quiz.timeOut()                    // when your countdown runs out
quiz.advance()                    // next question

quiz.score          // points: 100 / 200 / 300 by difficulty, +25 per answer of the streak (max +100)
quiz.streak         // correct answers in a row
quiz.bestStreak
quiz.progress       // 0...1, answered rounds
quiz.accuracy       // 0...1, correct of answered
quiz.isFinished
quiz.rounds         // every round with its chosen index, outcome and points
```

### Categories and counts

```swift
let categories = try await trivia.categories()
categories[6].name    // "Entertainment: Video Games"
categories[6].group   // "Entertainment"
categories[6].title   // "Video Games"

let science = try await trivia.questionCount(category: 17)
science.count(for: .hard)

let global = try await trivia.globalQuestionCount()
global.overall.verified           // questions the API serves
global.categories[17]?.verified
```

### Session tokens

A session token makes Open Trivia DB remember which questions it already returned. Tokens expire after 6 hours without use.

```swift
// By hand
let token = try await trivia.requestToken()
let batch = try await trivia.questions(amount: 10, token: token)
let fresh = try await trivia.resetToken(token)    // after .tokenEmpty

// Or let the client handle it: requests a token when you have none, replaces an expired one
// and resets one that ran out. Keep the returned token for the next game.
var saved: SessionToken?
let result = try await trivia.unseenQuestions(QuestionQuery(amount: 10, category: 9), token: saved)
saved = result.token
result.wasReset   // true when repeats became possible again
```

### Rate limit and errors

Open Trivia DB allows **one request every 5 seconds per IP address**. The client keeps its own requests 5 seconds apart (concurrent calls queue in order), and when the API still answers with code 5 or HTTP 429, it waits 5 seconds and tries once more before throwing `.rateLimited`.

```swift
do {
    let questions = try await trivia.questions(amount: 50, category: 30, difficulty: .hard)
} catch OpenTriviaError.noResults {
    // ask for fewer questions or another difficulty
} catch OpenTriviaError.rateLimited {
    // still limited after the retry; another app on the same network may be calling too
} catch {
    print(error.localizedDescription)
}

// Tune or turn off the spacing and retry.
let custom = OpenTriviaClient(configuration: OpenTriviaConfiguration(
    minimumRequestInterval: 5,     // nil: no spacing
    rateLimitRetryDelay: 5         // nil: throw at once
))
```

### Testing your code

Pass a `URLSession` whose configuration has a `URLProtocol` stub, and turn spacing off:

```swift
let configuration = OpenTriviaConfiguration(
    baseURL: URL(string: "https://stub.test")!,
    session: stubbedSession,
    minimumRequestInterval: nil
)
let client = OpenTriviaClient(configuration: configuration)
```

The package's own tests work this way, with JSON fixtures in Open Trivia DB's response shapes; they never touch the network.

## Example apps

`Example/` holds *Trivia Night*, a quiz game for Apple TV and iPhone generated with [XcodeGen](https://github.com/yonaskolb/XcodeGen):

```sh
brew install xcodegen
cd Example && xcodegen generate
open OpenTriviaKitDemo.xcodeproj
```

- **Apple TV** (`TriviaNightTV`): a category grid with question counts and a difficulty picker, a question screen with a timer ring and focusable answer buttons (the correct answer lights up after you pick, and focus moves to Next), and a results screen with accuracy, score, best streak and every answer. Press Menu to leave a game.
- **iPhone** (`TriviaNightPhone`): the same flow with a segmented difficulty picker, a two-column grid and a scrolling question screen.

A few tvOS details the example takes care of: the category grid's scroll view is clipped under the header, so scrolled and focused cards never draw over the difficulty picker; the category artwork is the focusable `.card` button, with the name and count under it, so no text moves with the parallax; and answer buttons are text-only with their own focus style.

Launch with `-screenshot categories|question|answer` to open a README scene; CI does this to capture the screenshots above from the live API.

## Data attribution

Trivia questions, answers and categories are provided by **[Open Trivia DB](https://opentdb.com)** and licensed under **[CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/)**. This package fetches them live and bundles none of them (the unit test fixtures are written for the tests). When your app shows questions, credit Open Trivia DB, link the license, and share any changed questions under the same license. `OpenTriviaAttribution.text` has a ready-made line:

> Questions from Open Trivia DB (opentdb.com), licensed under CC BY-SA 4.0.

The example app shows it on its start, question and results screens. OpenTriviaKit is not affiliated with Open Trivia DB; please keep to its rate limit.

## Requirements

- Xcode 26 or later (Swift 6.2 or newer); built and tested with Xcode 27 and Swift 6.4
- tvOS 17, iOS 17 or macOS 14

## Contributing

Issues and pull requests are welcome. Run the tests with `swift test`, or on a simulator with `scripts/test.sh iOS` or `scripts/test.sh tvOS`.

## License

The code is released under the MIT License; see [LICENSE](LICENSE). The questions served by Open Trivia DB are not covered by it: they are licensed under CC BY-SA 4.0 by Open Trivia DB.
