import OpenTriviaKit
import SwiftUI

/// The start screen on iPhone: the difficulty, then a grid of categories with their question
/// counts.
struct PhoneHomeView: View {
    let loadsOnAppear: Bool
    @Environment(QuizGame.self) private var game

    private let columns = [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)]

    var body: some View {
        Group {
            switch game.homePhase {
            case let .failed(message):
                ContentUnavailableView {
                    Label("Couldn't load the categories", systemImage: "wifi.exclamationmark")
                } description: {
                    Text(message)
                } actions: {
                    Button("Try Again") {
                        Task { await game.loadHome() }
                    }
                }
            case .loaded:
                content
            case .idle, .loading:
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .navigationTitle("Trivia Night")
        .navigationBarTitleDisplayMode(.inline)
        .triviaNavigationBar()
        .task {
            if loadsOnAppear, game.homePhase == .idle {
                await game.loadHome()
            }
        }
    }

    private var content: some View {
        @Bindable var bindable = game
        return ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Pick a category")
                        .font(.title.bold())
                    if let total = game.questionCount(for: nil) {
                        Text("\(Theme.number(total)) questions · \(QuizGame.questionsPerGame) per game")
                            .font(.subheadline)
                            .foregroundStyle(Color.white.opacity(0.6))
                    }
                }

                Picker("Difficulty", selection: $bindable.difficulty) {
                    Text("Any").tag(Difficulty?.none)
                    ForEach(Difficulty.allCases, id: \.self) { difficulty in
                        Text(difficulty.title).tag(Difficulty?.some(difficulty))
                    }
                }
                .pickerStyle(.segmented)

                LazyVGrid(columns: columns, spacing: 14) {
                    tile(nil)
                    ForEach(game.categories) { category in
                        tile(category)
                    }
                }

                AttributionFooter(fontSize: 12)
                    .padding(.top, 8)
            }
            .padding(16)
        }
    }

    private func tile(_ category: TriviaCategory?) -> some View {
        Button {
            Task { await game.start(category: category) }
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                CategoryArt(categoryID: category?.id, symbolSize: 30)
                    .frame(height: 84)
                    .clipped()
                VStack(alignment: .leading, spacing: 2) {
                    Text(category?.title ?? "Any Category")
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Text(countText(category))
                        .font(.caption)
                        .foregroundStyle(Color.white.opacity(0.55))
                        .lineLimit(1)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.surface)
            }
            .foregroundStyle(Color.white)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func countText(_ category: TriviaCategory?) -> String {
        guard let category else { return "Mixed questions" }
        guard let count = game.questionCount(for: category) else { return category.group ?? " " }
        return "\(Theme.number(count)) questions"
    }
}
