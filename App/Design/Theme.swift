import SwiftUI
import UIKit

/// The visual language (specs/12 "Görsel dil"): the figure is the content, one accent used sparingly, compressed large type.
enum Theme {
    /// Orange: the page's one main button, the selected tab and the current value in data. Never under white text.
    static let accent = rgb(0xFF5A36)
    /// Text on `accent` (AC-12.12).
    static let onAccent = rgb(0x17100D)
    /// Accent-colored text and symbols on the page or a card.
    static let accentText = dynamic(dark: 0xFF7A5C, light: 0xC2391A)
    /// The form-warning band and its text.
    static let warning = rgb(0xFFD23F)
    static let onWarning = rgb(0x17130A)
    static let success = rgb(0x5BD68A)

    static let pageBackground = dynamic(dark: 0x101114, light: 0xF4F4F2)
    static let cardSurface = dynamic(dark: 0x1B1D22, light: 0xFFFFFF)
    static let quietSurface = dynamic(dark: 0x26292F, light: 0xE7E7E3)
    static let line = dynamic(dark: 0x2E3138, light: 0xDCDCD8)
    static let muted = dynamic(dark: 0xA3A8B3, light: 0x5B606B)
    /// Data that is not the current value: bars, the strip's easy parts.
    static let faint = dynamic(dark: 0x4A4F5A, light: 0xB9BCC4)

    static let cornerRadius: CGFloat = 24
    static let margin: CGFloat = 20

    nonisolated static func rgb(_ h: Int) -> Color { Color(uiColor: ui(h)) }
    /// SwiftUI resolves these on its render thread while something animates, so nothing here may belong to the main actor.
    private nonisolated static func dynamic(dark: Int, light: Int) -> Color {
        Color(uiColor: UIColor { @Sendable traits in traits.userInterfaceStyle == .dark ? ui(dark) : ui(light) })
    }
    private nonisolated static func ui(_ h: Int) -> UIColor {
        UIColor(red: CGFloat(h >> 16 & 255) / 255, green: CGFloat(h >> 8 & 255) / 255, blue: CGFloat(h & 255) / 255, alpha: 1)
    }

    /// Large page titles in the same type as the numbers.
    @MainActor static func styleNavigationTitles() {
        let font = UIFont.systemFont(ofSize: 44, weight: .heavy, width: .compressed)
        UINavigationBar.appearance().largeTitleTextAttributes = [.font: UIFontMetrics(forTextStyle: .largeTitle).scaledFont(for: font)]
    }
}

extension Font {
    /// Titles and numbers: the training counter's type (specs/12 "Büyük yazı").
    static func display(_ size: CGFloat) -> Font { .system(size: size, weight: .heavy).width(.compressed) }
}

/// A large title that keeps its longest word on one line of `width`.
struct DisplayTitle: SwiftUI.View {
    let text: String
    let width: CGFloat
    var largest: CGFloat = 84

    static func font(_ size: CGFloat) -> UIFont { .systemFont(ofSize: size, weight: .heavy, width: .compressed) }

    /// Measured with the font that is drawn, at the size it is drawn: letter spacing changes with the size.
    static func size(_ text: String, width: CGFloat, largest: CGFloat) -> CGFloat {
        let words = text.split(separator: " ").map(String.init)
        // long names take more lines, so they start smaller
        var size = text.count > 16 ? largest * 0.72 : largest
        while size > 20, words.contains(where: { LiveText.width($0, font(size)) + 2 > width }) { size -= 1 }
        return size
    }

    var body: some SwiftUI.View {
        Text(verbatim: text).font(Font(Self.font(Self.size(text, width: width, largest: largest))))
            .lineHeight(.multiple(factor: 0.88)).lineLimit(5)
            .frame(width: max(width, 1), alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }
}

extension SwiftUI.View {
    /// A rounded card, for content that is a subject of its own.
    func card(padding: CGFloat = 20) -> some SwiftUI.View {
        self.padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.cardSurface, in: .rect(cornerRadius: Theme.cornerRadius))
    }
}

/// A section's title; a symbol only where it helps to tell sections apart.
struct SectionTitle: SwiftUI.View {
    let title: LocalizedStringKey
    var symbol: String?

    var body: some SwiftUI.View {
        HStack(spacing: 8) {
            if let symbol { Image(systemName: symbol).foregroundStyle(Theme.muted).accessibilityHidden(true) }
            Text(title)
        }
        .font(.title3.bold())
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// The main button: dark text on the accent; `wide` for a page's one action.
struct AccentButtonStyle: ButtonStyle {
    var wide = false
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some SwiftUI.View {
        configuration.label
            .font(wide ? .title3.bold() : .headline)
            .foregroundStyle(Theme.onAccent)
            .padding(.horizontal, 22)
            .frame(maxWidth: wide ? .infinity : nil, minHeight: wide ? 60 : 44)
            .background(Theme.accent.opacity(configuration.isPressed ? 0.75 : 1), in: .capsule)
            .contentShape(.capsule)
            .opacity(isEnabled ? 1 : 0.45)
    }
}

/// The other choices, in the text color.
struct QuietButtonStyle: ButtonStyle {
    var wide = false

    func makeBody(configuration: Configuration) -> some SwiftUI.View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.primary)
            .multilineTextAlignment(.center)
            .padding(.horizontal, wide ? 12 : 20)
            .frame(maxWidth: wide ? .infinity : nil, minHeight: wide ? 52 : 44)
            .background(Theme.quietSurface.opacity(configuration.isPressed ? 0.6 : 1), in: .capsule)
            .contentShape(.capsule)
    }
}

/// A small labelled pill, e.g. "ölçüm denemede".
struct Pill: SwiftUI.View {
    let text: LocalizedStringKey
    var color: Color = .yellow

    var body: some SwiftUI.View {
        Text(text).font(.caption2.bold()).padding(.horizontal, 7).padding(.vertical, 2)
            .background(color.opacity(0.28), in: .capsule)
    }
}

/// A move's looping figure, for cards and rows: decoration, the text beside it says what it is.
struct MoveFigure: SwiftUI.View {
    let id: String
    /// The start pose behind it; only where the figure is large enough.
    var ghost = false

    var body: some SwiftUI.View {
        if let demo = ExerciseCatalog.demo(for: id) {
            DemoPanel(demo: demo, guides: [], mirrored: false, showsExtra: false, showsGhost: ghost, ink: .primary, stillWhenReduced: true)
                .accessibilityHidden(true)
        }
    }
}
