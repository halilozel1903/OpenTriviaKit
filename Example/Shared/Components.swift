import OpenTriviaKit
import SwiftUI

/// The countdown: a ring that empties and changes color, with the seconds left in the middle.
struct TimerRing: View {
    /// From 1 (full) to 0.
    let fraction: Double
    let seconds: Double
    var lineWidth: CGFloat
    var fontSize: CGFloat

    var body: some View {
        let color = Theme.timerColor(fraction: fraction)
        ZStack {
            Circle()
                .stroke(Color.white.opacity(0.12), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: fraction)
                .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.linear(duration: 0.1), value: fraction)
            Text(String(Int(seconds.rounded(.up))))
                .font(.system(size: fontSize, weight: .heavy, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(color)
                .contentTransition(.numericText())
        }
        .padding(lineWidth / 2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(Int(seconds.rounded(.up))) seconds left")
    }
}

/// A category's artwork: a gradient and a symbol. No text, so it can sit in a parallax card on
/// Apple TV; the name goes under it.
struct CategoryArt: View {
    let categoryID: Int?
    var symbolSize: CGFloat

    var body: some View {
        let colors = Theme.gradient(for: categoryID)
        ZStack {
            LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
            Image(systemName: Theme.symbol(for: categoryID))
                .font(.system(size: symbolSize * 2.4, weight: .bold))
                .foregroundStyle(Color.white.opacity(0.14))
                .offset(x: symbolSize * 1.1, y: symbolSize * 0.5)
            Image(systemName: Theme.symbol(for: categoryID))
                .font(.system(size: symbolSize, weight: .semibold))
                .foregroundStyle(Color.white)
                .shadow(color: Color.black.opacity(0.25), radius: 8, x: 0, y: 4)
        }
        .accessibilityHidden(true)
    }
}

/// How an answer looks: before answering, after answering (correct, the wrong pick, the others).
enum AnswerState {
    case open
    case correct
    case wrongPick
    case dimmed

    init(index: Int, round: QuizSession.Round) {
        guard round.isAnswered else {
            self = .open
            return
        }
        if index == round.answers.correctIndex {
            self = .correct
        } else if index == round.chosenIndex {
            self = .wrongPick
        } else {
            self = .dimmed
        }
    }

    var symbol: String? {
        switch self {
        case .correct: return "checkmark.circle.fill"
        case .wrongPick: return "xmark.circle.fill"
        case .open, .dimmed: return nil
        }
    }

    var fill: Color {
        switch self {
        case .open: return Theme.surfaceHigh
        case .correct: return Theme.correct
        case .wrongPick: return Theme.incorrect
        case .dimmed: return Theme.surface
        }
    }
}

/// "A", "B", "C", "D".
func answerLetter(_ index: Int) -> String {
    let letters = ["A", "B", "C", "D", "E", "F"]
    return letters.indices.contains(index) ? letters[index] : String(index + 1)
}

/// A small label with an icon and a value, for the score and the streak.
struct StatPill: View {
    let symbol: String
    let value: String
    let tint: Color
    var fontSize: CGFloat

    var body: some View {
        HStack(spacing: fontSize * 0.4) {
            Image(systemName: symbol)
                .foregroundStyle(tint)
            Text(value)
                .monospacedDigit()
                .contentTransition(.numericText())
        }
        .font(.system(size: fontSize, weight: .bold, design: .rounded))
        .padding(.horizontal, fontSize * 0.75)
        .padding(.vertical, fontSize * 0.35)
        .background(Capsule().fill(Color.white.opacity(0.1)))
    }
}

/// A capsule with the difficulty's color.
struct DifficultyBadge: View {
    let difficulty: Difficulty
    var fontSize: CGFloat

    var body: some View {
        Text(difficulty.title.uppercased())
            .font(.system(size: fontSize, weight: .heavy, design: .rounded))
            .tracking(fontSize * 0.08)
            .foregroundStyle(Theme.color(for: difficulty))
            .padding(.horizontal, fontSize * 0.8)
            .padding(.vertical, fontSize * 0.3)
            .background(Capsule().fill(Theme.color(for: difficulty).opacity(0.16)))
    }
}

/// The credit Open Trivia DB's CC BY-SA 4.0 license asks for.
struct AttributionFooter: View {
    var fontSize: CGFloat

    var body: some View {
        Label(OpenTriviaAttribution.text, systemImage: "info.circle")
            .font(.system(size: fontSize))
            .foregroundStyle(Color.white.opacity(0.55))
    }
}

/// A progress bar of answered questions.
struct QuizProgressBar: View {
    let progress: Double
    var height: CGFloat

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.12))
                Capsule()
                    .fill(LinearGradient(colors: [Theme.violet, Theme.gold], startPoint: .leading, endPoint: .trailing))
                    .frame(width: max(height, proxy.size.width * progress))
            }
        }
        .frame(height: height)
        .animation(.easeOut(duration: 0.3), value: progress)
        .accessibilityElement()
        .accessibilityLabel("Progress")
        .accessibilityValue("\(Int(progress * 100)) percent")
    }
}

extension QuizGame {
    /// The category being played, for headers: its short name, or "Any Category".
    var categoryTitle: String {
        category?.title ?? "Any Category"
    }

    /// The feedback line after an answer.
    func feedback(for round: QuizSession.Round) -> (title: String, detail: String, color: Color)? {
        switch round.outcome {
        case .correct:
            return ("Correct!", "+\(round.points) points", Theme.correct)
        case .incorrect:
            return ("Not quite", "The answer is " + round.answers.correctAnswer, Theme.incorrect)
        case .timedOut:
            return ("Time's up", "The answer is " + round.answers.correctAnswer, Theme.gold)
        case nil:
            return nil
        }
    }
}
