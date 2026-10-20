import OpenTriviaKit
import SwiftUI

/// The end of a game on iPhone: the score, accuracy and best streak, then every question with
/// its answer.
struct PhoneResultsView: View {
    @Environment(QuizGame.self) private var game

    var body: some View {
        Group {
            if let quiz = game.quiz {
                List {
                    Section {
                        summary(quiz)
                            .listRowBackground(Theme.surface)
                    }
                    Section {
                        Button {
                            Task { await game.playAgain() }
                        } label: {
                            Label("Play Again", systemImage: "arrow.clockwise")
                        }
                        Button {
                            game.quit()
                        } label: {
                            Label("Choose Another Category", systemImage: "square.grid.2x2")
                        }
                    }
                    .listRowBackground(Theme.surface)
                    Section("Answers") {
                        ForEach(quiz.rounds) { round in
                            row(round)
                        }
                    }
                    .listRowBackground(Theme.surface)
                    Section {
                        AttributionFooter(fontSize: 11)
                    }
                    .listRowBackground(Color.clear)
                }
                .scrollContentBackground(.hidden)
            }
        }
        .navigationTitle("Results")
        .navigationBarTitleDisplayMode(.inline)
        .triviaNavigationBar()
    }

    private func summary(_ quiz: QuizSession) -> some View {
        HStack(spacing: 20) {
            ZStack {
                Circle().stroke(Color.white.opacity(0.12), lineWidth: 9)
                Circle()
                    .trim(from: 0, to: quiz.accuracy)
                    .stroke(Theme.correct, style: StrokeStyle(lineWidth: 9, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Text("\(quiz.correctCount)/\(quiz.questionCount)")
                    .font(.title3.weight(.heavy))
            }
            .frame(width: 92, height: 92)
            VStack(alignment: .leading, spacing: 6) {
                Label(Theme.number(quiz.score) + " points", systemImage: "star.fill")
                Label("Best streak \(quiz.bestStreak)", systemImage: "flame.fill")
                Label("\(Int((quiz.accuracy * 100).rounded()))% correct", systemImage: "target")
            }
            .font(.subheadline.weight(.semibold))
        }
        .padding(.vertical, 8)
    }

    private func row(_ round: QuizSession.Round) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: round.outcome == .correct ? "checkmark.circle.fill" : (round.outcome == .incorrect ? "xmark.circle.fill" : "clock.badge.xmark"))
                .foregroundStyle(round.outcome == .correct ? Theme.correct : (round.outcome == .incorrect ? Theme.incorrect : Theme.gold))
            VStack(alignment: .leading, spacing: 4) {
                Text(round.question.question)
                    .font(.subheadline.weight(.semibold))
                Text(round.answers.correctAnswer)
                    .font(.footnote)
                    .foregroundStyle(Theme.correct)
            }
        }
    }
}
