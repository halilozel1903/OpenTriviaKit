import OpenTriviaKit
import SwiftUI

/// The look of "Trivia Night", the demo quiz game.
enum Theme {
    static let brand = "TRIVIA NIGHT"
    static let background = Color(red: 0.05, green: 0.04, blue: 0.11)
    static let surface = Color(red: 0.11, green: 0.09, blue: 0.2)
    static let surfaceHigh = Color(red: 0.17, green: 0.14, blue: 0.3)
    static let gold = Color(red: 1.0, green: 0.78, blue: 0.28)
    static let violet = Color(red: 0.55, green: 0.42, blue: 1.0)
    static let correct = Color(red: 0.2, green: 0.78, blue: 0.47)
    static let incorrect = Color(red: 0.94, green: 0.33, blue: 0.38)

    /// A color for a difficulty: green, amber or red.
    static func color(for difficulty: Difficulty?) -> Color {
        switch difficulty {
        case nil: return violet
        case .easy: return correct
        case .medium: return gold
        case .hard: return incorrect
        }
    }

    /// The countdown's color: calm while there is time, red at the end.
    static func timerColor(fraction: Double) -> Color {
        if fraction > 0.5 { return correct }
        if fraction > 0.25 { return gold }
        return incorrect
    }

    /// An SF Symbol for an Open Trivia DB category id.
    static func symbol(for categoryID: Int?) -> String {
        guard let categoryID else { return "shuffle" }
        switch categoryID {
        case 9: return "lightbulb.fill"
        case 10: return "book.fill"
        case 11: return "film.fill"
        case 12: return "music.note"
        case 13: return "theatermasks.fill"
        case 14: return "tv.fill"
        case 15: return "gamecontroller.fill"
        case 16: return "dice.fill"
        case 17: return "leaf.fill"
        case 18: return "desktopcomputer"
        case 19: return "function"
        case 20: return "bolt.fill"
        case 21: return "sportscourt.fill"
        case 22: return "globe.europe.africa.fill"
        case 23: return "building.columns.fill"
        case 24: return "megaphone.fill"
        case 25: return "paintpalette.fill"
        case 26: return "star.fill"
        case 27: return "pawprint.fill"
        case 28: return "car.fill"
        case 29: return "text.bubble.fill"
        case 30: return "iphone"
        case 31: return "sparkles"
        case 32: return "wand.and.stars"
        default: return "questionmark.circle.fill"
        }
    }

    private static let hues: [Double] = [0.72, 0.58, 0.95, 0.08, 0.47, 0.82, 0.02, 0.36, 0.64, 0.13, 0.52, 0.88]

    /// Two colors for a category's artwork, different for neighbouring ids.
    static func gradient(for categoryID: Int?) -> [Color] {
        guard let categoryID else { return [violet, Color(red: 0.25, green: 0.18, blue: 0.6)] }
        let hue = hues[abs(categoryID) % hues.count]
        return [
            Color(hue: hue, saturation: 0.62, brightness: 0.92),
            Color(hue: (hue + 0.08).truncatingRemainder(dividingBy: 1), saturation: 0.75, brightness: 0.5),
        ]
    }

    /// "1,234".
    static func number(_ value: Int) -> String {
        value.formatted(.number)
    }
}

/// The brand mark: a sparkle and the name.
struct BrandMark: View {
    var size: CGFloat

    var body: some View {
        HStack(spacing: size * 0.4) {
            Image(systemName: "sparkles")
                .foregroundStyle(Theme.gold)
            Text(Theme.brand)
                .tracking(size * 0.22)
                .foregroundStyle(Color.white)
        }
        .font(.system(size: size, weight: .black, design: .rounded))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Trivia Night")
    }
}

/// The app's background: the dark base with soft violet and gold glows.
struct Backdrop: View {
    var body: some View {
        ZStack {
            Theme.background
            RadialGradient(
                colors: [Theme.violet.opacity(0.35), .clear],
                center: UnitPoint(x: 0.1, y: 0.0),
                startRadius: 0,
                endRadius: 900
            )
            RadialGradient(
                colors: [Theme.gold.opacity(0.14), .clear],
                center: UnitPoint(x: 0.95, y: 1.0),
                startRadius: 0,
                endRadius: 800
            )
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}
