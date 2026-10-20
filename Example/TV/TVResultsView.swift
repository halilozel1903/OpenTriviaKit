import OpenTriviaKit
import SwiftUI

/// The end of a game: the score, accuracy and best streak, every question with its answer, and
/// buttons to play again or pick another category.
struct TVResultsView: View {
    @Environment(QuizGame.self) private var game

    var body: some View {
        if let quiz = game.quiz {
            HStack(alignment: .top, spacing: 70) {
                summary(quiz)
                    .frame(width: 620)
                    .focusSection()
                review(quiz)
            }
            .padding(.horizontal, 80)
            .padding(.top, 60)
            .onExitCommand {
                game.quit()
            }
        }
    }

    private func summary(_ quiz: QuizSession) -> some View {
        VStack(alignment: .leading, spacing: 26) {
            BrandMark(size: 24)
            Text(headline(quiz))
                .font(.system(size: 60, weight: .heavy))
            Text(game.categoryTitle + (game.difficulty.map { " · " + $0.title } ?? ""))
                .font(.system(size: 28, weight: .medium))
                .foregroundStyle(Color.white.opacity(0.65))

            HStack(spacing: 40) {
                ZStack {
                    Circle().stroke(Color.white.opacity(0.12), lineWidth: 16)
                    Circle()
                        .trim(from: 0, to: quiz.accuracy)
                        .stroke(Theme.correct, style: StrokeStyle(lineWidth: 16, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    VStack(spacing: 2) {
                        Text("\(quiz.correctCount)/\(quiz.questionCount)")
                            .font(.system(size: 46, weight: .heavy, design: .rounded))
                        Text("correct")
                            .font(.system(size: 20, weight: .medium))
                            .foregroundStyle(Color.white.opacity(0.6))
                    }
                }
                .frame(width: 210, height: 210)

                VStack(alignment: .leading, spacing: 18) {
                    stat("Score", Theme.number(quiz.score), symbol: "star.fill", tint: Theme.gold)
                    stat("Best streak", "\(quiz.bestStreak)", symbol: "flame.fill", tint: Theme.incorrect)
                    stat("Accuracy", "\(Int((quiz.accuracy * 100).rounded()))%", symbol: "target", tint: Theme.correct)
                }
            }
            .padding(.vertical, 10)

            HStack(spacing: 24) {
                Button {
                    Task { await game.playAgain() }
                } label: {
                    Label("Play Again", systemImage: "arrow.clockwise")
                }
                .buttonStyle(CapsuleButtonStyle(isSelected: true, tint: Theme.violet))
                Button {
                    game.quit()
                } label: {
                    Label("Categories", systemImage: "square.grid.2x2")
                }
                .buttonStyle(CapsuleButtonStyle(isSelected: false))
            }
            AttributionFooter(fontSize: 18)
                .padding(.top, 10)
        }
    }

    private func stat(_ title: String, _ value: String, symbol: String, tint: Color) -> some View {
        HStack(spacing: 16) {
            Image(systemName: symbol)
                .foregroundStyle(tint)
                .frame(width: 36)
            VStack(alignment: .leading, spacing: 0) {
                Text(value)
                    .font(.system(size: 34, weight: .heavy, design: .rounded))
                Text(title)
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.6))
            }
        }
        .font(.system(size: 30))
    }

    private func review(_ quiz: QuizSession) -> some View {
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: 18) {
                ForEach(quiz.rounds) { round in
                    ReviewRow(round: round)
                        .focusable()
                }
            }
            .padding(30)
        }
        // Rows grow when focused; keep them inside the column.
        .clipped()
        .focusSection()
    }

    private func headline(_ quiz: QuizSession) -> String {
        switch quiz.accuracy {
        case 0.9...: return "Brilliant!"
        case 0.7..<0.9: return "Great game!"
        case 0.5..<0.7: return "Nicely done"
        default: return "Good try"
        }
    }
}

/// A question, its correct answer and how the player did.
private struct ReviewRow: View {
    let round: QuizSession.Round
    @Environment(\.isFocused) private var isFocused

    var body: some View {
        HStack(alignment: .top, spacing: 20) {
            Image(systemName: icon)
                .font(.system(size: 30, weight: .bold))
                .foregroundStyle(color)
            VStack(alignment: .leading, spacing: 6) {
                Text(round.question.question)
                    .font(.system(size: 24, weight: .semibold))
                    .lineLimit(2)
                Text(round.answers.correctAnswer)
                    .font(.system(size: 22, weight: .medium))
                    .foregroundStyle(Theme.correct)
            }
            Spacer(minLength: 0)
            if round.points > 0 {
                Text("+\(round.points)")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.gold)
            }
        }
        .padding(22)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(isFocused ? Theme.surfaceHigh : Theme.surface)
        )
        .scaleEffect(isFocused ? 1.03 : 1)
        .animation(.easeOut(duration: 0.15), value: isFocused)
    }

    private var icon: String {
        switch round.outcome {
        case .correct: return "checkmark.circle.fill"
        case .incorrect: return "xmark.circle.fill"
        case .timedOut, nil: return "clock.badge.xmark"
        }
    }

    private var color: Color {
        switch round.outcome {
        case .correct: return Theme.correct
        case .incorrect: return Theme.incorrect
        case .timedOut, nil: return Theme.gold
        }
    }
}
