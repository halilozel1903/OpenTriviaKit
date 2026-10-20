import OpenTriviaKit
import SwiftUI

/// A question: the progress, score and streak along the top, the countdown ring next to the
/// question, and focusable answer buttons. After an answer the correct one lights up, and focus
/// moves to the Next button.
struct TVQuestionView: View {
    @Environment(QuizGame.self) private var game
    @FocusState private var focus: Focus?

    private enum Focus: Hashable {
        case answer(Int)
        case next
    }

    var body: some View {
        Group {
            switch game.quizPhase {
            case let .failed(message):
                TVMessage(title: "Couldn't load questions", message: message) {
                    Task { await game.playAgain() }
                }
            default:
                if let quiz = game.quiz, let round = quiz.current {
                    content(quiz: quiz, round: round)
                } else {
                    VStack(spacing: 30) {
                        ProgressView()
                        Text("Fetching questions from Open Trivia DB…")
                            .font(.system(size: 28, weight: .medium))
                            .foregroundStyle(Color.white.opacity(0.6))
                    }
                }
            }
        }
        // The Menu button on the remote leaves the game.
        .onExitCommand {
            game.quit()
        }
    }

    private func content(quiz: QuizSession, round: QuizSession.Round) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            topBar(quiz: quiz, round: round)
                .padding(.bottom, 44)

            HStack(alignment: .center, spacing: 56) {
                TimerRing(
                    fraction: game.timeFraction,
                    seconds: game.timeRemaining,
                    lineWidth: 18,
                    fontSize: 64
                )
                .frame(width: 190, height: 190)
                .opacity(round.isAnswered ? 0.45 : 1)

                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 16) {
                        Label(round.question.categoryTitle, systemImage: Theme.symbol(for: game.category?.id))
                            .font(.system(size: 24, weight: .semibold))
                            .foregroundStyle(Color.white.opacity(0.7))
                        DifficultyBadge(difficulty: round.question.difficulty, fontSize: 20)
                    }
                    Text(round.question.question)
                        .font(.system(size: 46, weight: .bold))
                        .lineLimit(4)
                        .minimumScaleFactor(0.7)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(minHeight: 230)

            Spacer(minLength: 30)

            answers(round)
                .focusSection()

            Spacer(minLength: 30)

            footer(quiz: quiz, round: round)
                .frame(height: 90)
        }
        .padding(.horizontal, 80)
        .padding(.top, 50)
        .padding(.bottom, 40)
        .defaultFocus($focus, round.isAnswered ? Focus.next : Focus.answer(0))
        .onAppear {
            // A round can already be answered when the view appears (the answer screenshot).
            if round.isAnswered {
                focus = .next
            }
        }
        .onChange(of: round.isAnswered) { _, answered in
            if answered {
                focus = .next
            }
        }
        .onChange(of: quiz.currentIndex) { _, _ in
            focus = .answer(0)
        }
    }

    private func topBar(quiz: QuizSession, round: QuizSession.Round) -> some View {
        HStack(spacing: 40) {
            VStack(alignment: .leading, spacing: 12) {
                Text("Question \(quiz.currentIndex + 1) of \(quiz.questionCount)")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundStyle(Color.white.opacity(0.8))
                QuizProgressBar(progress: quiz.progress, height: 12)
                    .frame(width: 620)
            }
            Spacer(minLength: 0)
            StatPill(symbol: "star.fill", value: Theme.number(quiz.score), tint: Theme.gold, fontSize: 30)
            StatPill(symbol: "flame.fill", value: "\(quiz.streak)", tint: Theme.incorrect, fontSize: 30)
        }
    }

    private func answers(_ round: QuizSession.Round) -> some View {
        let options = round.answers.answers
        let rows = stride(from: 0, to: options.count, by: 2).map { Array($0..<min($0 + 2, options.count)) }
        return VStack(spacing: 30) {
            ForEach(rows, id: \.self) { row in
                HStack(spacing: 36) {
                    ForEach(row, id: \.self) { index in
                        Button {
                            game.answer(index)
                        } label: {
                            AnswerLabel(letter: answerLetter(index), text: options[index], state: AnswerState(index: index, round: round))
                        }
                        .buttonStyle(TVAnswerButtonStyle(state: AnswerState(index: index, round: round)))
                        .focused($focus, equals: .answer(index))
                        .disabled(round.isAnswered)
                    }
                }
            }
        }
    }

    private func footer(quiz: QuizSession, round: QuizSession.Round) -> some View {
        HStack(spacing: 30) {
            if let feedback = game.feedback(for: round) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(feedback.title)
                        .font(.system(size: 38, weight: .heavy))
                        .foregroundStyle(feedback.color)
                    Text(feedback.detail)
                        .font(.system(size: 26, weight: .medium))
                        .foregroundStyle(Color.white.opacity(0.8))
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                Button {
                    game.next()
                } label: {
                    Label(quiz.isLastRound ? "See Results" : "Next Question", systemImage: "arrow.right")
                }
                .buttonStyle(CapsuleButtonStyle(isSelected: true, tint: Theme.violet))
                .focused($focus, equals: .next)
            } else {
                AttributionFooter(fontSize: 20)
                Spacer(minLength: 0)
            }
        }
    }
}

/// An answer's letter and text. Text only, no artwork, so the button lifts without parallax.
struct AnswerLabel: View {
    let letter: String
    let text: String
    let state: AnswerState

    var body: some View {
        HStack(spacing: 24) {
            Text(letter)
                .font(.system(size: 28, weight: .heavy, design: .rounded))
                .frame(width: 60, height: 60)
                .background(Circle().fill(Color.white.opacity(0.14)))
            Text(text)
                .font(.system(size: 32, weight: .semibold))
                .lineLimit(2)
                .minimumScaleFactor(0.7)
                .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            if let symbol = state.symbol {
                Image(systemName: symbol)
                    .font(.system(size: 36, weight: .bold))
            }
        }
    }
}

/// White and lifted when focused; green, red or dimmed once the answer is revealed.
struct TVAnswerButtonStyle: ButtonStyle {
    let state: AnswerState

    func makeBody(configuration: Configuration) -> some View {
        TVAnswerButtonBody(configuration: configuration, state: state)
    }
}

private struct TVAnswerButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let state: AnswerState
    @Environment(\.isFocused) private var isFocused

    var body: some View {
        let focused = isFocused && state == .open
        configuration.label
            .foregroundStyle(focused ? Color.black : Color.white.opacity(state == .dimmed ? 0.45 : 1))
            .padding(.horizontal, 30)
            .frame(maxWidth: .infinity, minHeight: 112, alignment: .leading)
            .background {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(focused ? Color.white : state.fill)
            }
            .overlay {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .strokeBorder(Color.white.opacity(state == .correct ? 0.9 : 0), lineWidth: 4)
            }
            .scaleEffect(focused ? 1.04 : (configuration.isPressed ? 0.98 : 1))
            .shadow(color: Color.black.opacity(focused ? 0.45 : 0), radius: 20, x: 0, y: 12)
            .animation(.easeOut(duration: 0.15), value: focused)
    }
}
