import OpenTriviaKit
import SwiftUI

/// A question on iPhone: progress, score and streak, the countdown ring, the question and four
/// answer buttons. After an answer the correct one lights up and a Next button appears.
struct PhoneQuestionView: View {
    @Environment(QuizGame.self) private var game

    var body: some View {
        Group {
            switch game.quizPhase {
            case let .failed(message):
                ContentUnavailableView {
                    Label("Couldn't load questions", systemImage: "wifi.exclamationmark")
                } description: {
                    Text(message)
                } actions: {
                    Button("Try Again") {
                        Task { await game.playAgain() }
                    }
                }
            default:
                if let quiz = game.quiz, let round = quiz.current {
                    content(quiz: quiz, round: round)
                } else {
                    VStack(spacing: 14) {
                        ProgressView()
                        Text("Fetching questions…")
                            .font(.subheadline)
                            .foregroundStyle(Color.white.opacity(0.6))
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
        .navigationTitle(game.categoryTitle)
        .navigationBarTitleDisplayMode(.inline)
        .triviaNavigationBar()
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    game.quit()
                } label: {
                    Label("Quit", systemImage: "xmark")
                }
            }
        }
    }

    private func content(quiz: QuizSession, round: QuizSession.Round) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("Question \(quiz.currentIndex + 1) of \(quiz.questionCount)")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.white.opacity(0.75))
                        Spacer()
                        StatPill(symbol: "star.fill", value: Theme.number(quiz.score), tint: Theme.gold, fontSize: 15)
                        StatPill(symbol: "flame.fill", value: "\(quiz.streak)", tint: Theme.incorrect, fontSize: 15)
                    }
                    QuizProgressBar(progress: quiz.progress, height: 8)
                }

                HStack(alignment: .center, spacing: 16) {
                    TimerRing(fraction: game.timeFraction, seconds: game.timeRemaining, lineWidth: 8, fontSize: 26)
                        .frame(width: 82, height: 82)
                        .opacity(round.isAnswered ? 0.45 : 1)
                    VStack(alignment: .leading, spacing: 8) {
                        Label(round.question.categoryTitle, systemImage: Theme.symbol(for: game.category?.id))
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Color.white.opacity(0.7))
                            .lineLimit(1)
                        DifficultyBadge(difficulty: round.question.difficulty, fontSize: 12)
                    }
                }

                Text(round.question.question)
                    .font(.title2.bold())
                    .fixedSize(horizontal: false, vertical: true)

                VStack(spacing: 12) {
                    ForEach(Array(round.answers.answers.enumerated()), id: \.offset) { index, answer in
                        Button {
                            game.answer(index)
                        } label: {
                            PhoneAnswerLabel(letter: answerLetter(index), text: answer, state: AnswerState(index: index, round: round))
                        }
                        .buttonStyle(.plain)
                        .disabled(round.isAnswered)
                    }
                }

                if let feedback = game.feedback(for: round) {
                    VStack(alignment: .leading, spacing: 14) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(feedback.title)
                                .font(.title3.weight(.heavy))
                                .foregroundStyle(feedback.color)
                            Text(feedback.detail)
                                .font(.subheadline)
                                .foregroundStyle(Color.white.opacity(0.8))
                        }
                        Button {
                            game.next()
                        } label: {
                            Label(quiz.isLastRound ? "See Results" : "Next Question", systemImage: "arrow.right")
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(Theme.violet)
                    }
                } else {
                    AttributionFooter(fontSize: 11)
                }
            }
            .padding(16)
        }
    }
}

/// An answer row: its letter, text and, once revealed, a check or a cross.
struct PhoneAnswerLabel: View {
    let letter: String
    let text: String
    let state: AnswerState

    var body: some View {
        HStack(spacing: 14) {
            Text(letter)
                .font(.subheadline.weight(.heavy))
                .frame(width: 32, height: 32)
                .background(Circle().fill(Color.white.opacity(0.14)))
            Text(text)
                .font(.body.weight(.semibold))
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            if let symbol = state.symbol {
                Image(systemName: symbol)
                    .font(.title3.weight(.bold))
            }
        }
        .foregroundStyle(Color.white.opacity(state == .dimmed ? 0.45 : 1))
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, minHeight: 58, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(state.fill))
        .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}
