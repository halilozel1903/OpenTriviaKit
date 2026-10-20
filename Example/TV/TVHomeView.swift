import OpenTriviaKit
import SwiftUI

/// The start screen: a header with the difficulty picker, and a grid of every category with its
/// number of questions.
struct TVHomeView: View {
    let loadsOnAppear: Bool
    @Environment(QuizGame.self) private var game

    private let columns = Array(repeating: GridItem(.fixed(300), spacing: 48, alignment: .top), count: 5)

    var body: some View {
        Group {
            switch game.homePhase {
            case let .failed(message):
                TVMessage(title: "Couldn't load the categories", message: message) {
                    Task { await game.loadHome() }
                }
            case .loaded:
                content
            case .idle, .loading:
                ProgressView()
            }
        }
        .task {
            if loadsOnAppear, game.homePhase == .idle {
                await game.loadHome()
            }
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
                .padding(.horizontal, 80)
                .padding(.top, 50)
                .padding(.bottom, 10)
                .focusSection()

            ScrollView(.vertical) {
                LazyVGrid(columns: columns, alignment: .leading, spacing: 44) {
                    tile(nil)
                    ForEach(game.categories) { category in
                        tile(category)
                    }
                }
                // Room for focused cards to grow inside the clipped scroll view.
                .padding(.horizontal, 80)
                .padding(.vertical, 36)

                AttributionFooter(fontSize: 22)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 80)
                    .padding(.bottom, 60)
            }
            // Clip the grid at the header's edge: scrolled and focused cards must not draw over
            // the header and the difficulty picker above them.
            .clipped()
        }
        .ignoresSafeArea(edges: .bottom)
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 40) {
            VStack(alignment: .leading, spacing: 10) {
                BrandMark(size: 28)
                Text("Pick a category")
                    .font(.system(size: 52, weight: .heavy))
                if let total = game.questionCount(for: nil) {
                    Text("\(Theme.number(total)) questions, \(QuizGame.questionsPerGame) per game, \(Int(QuizGame.secondsPerQuestion)) seconds each")
                        .font(.system(size: 24, weight: .medium))
                        .foregroundStyle(Color.white.opacity(0.6))
                }
            }
            Spacer(minLength: 0)
            DifficultyPicker()
        }
    }

    /// The artwork is the focusable card (with the system's parallax); the name and count sit
    /// under it, so text never moves with the artwork.
    private func tile(_ category: TriviaCategory?) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Button {
                Task { await game.start(category: category) }
            } label: {
                CategoryArt(categoryID: category?.id, symbolSize: 64)
                    .frame(width: 300, height: 170)
            }
            .buttonStyle(.card)

            VStack(alignment: .leading, spacing: 4) {
                Text(category?.title ?? "Any Category")
                    .font(.system(size: 26, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Text(countText(category))
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.55))
                    .lineLimit(1)
            }
            .frame(width: 300, alignment: .leading)
        }
    }

    private func countText(_ category: TriviaCategory?) -> String {
        if category == nil {
            return "Mixed questions"
        }
        guard let count = game.questionCount(for: category) else { return category?.group ?? " " }
        let questions = "\(Theme.number(count)) questions"
        guard let group = category?.group else { return questions }
        return group + " · " + questions
    }
}

/// Any, Easy, Medium, Hard. The selection changes on click.
struct DifficultyPicker: View {
    @Environment(QuizGame.self) private var game

    var body: some View {
        HStack(spacing: 18) {
            option(nil, title: "Any")
            ForEach(Difficulty.allCases, id: \.self) { difficulty in
                option(difficulty, title: difficulty.title)
            }
        }
    }

    private func option(_ difficulty: Difficulty?, title: String) -> some View {
        Button {
            game.difficulty = difficulty
        } label: {
            Text(title)
        }
        .buttonStyle(CapsuleButtonStyle(isSelected: game.difficulty == difficulty, tint: Theme.color(for: difficulty)))
    }
}
