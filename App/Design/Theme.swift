import SwiftUI
import UIKit

/// The visual language (specs/12 "Görsel dil"): late 80s colors, the figure is the content, one accent used sparingly, compressed large type.
enum Theme {
    /// Hot pink: the page's one main button, the selected tab and the current value in data. Never under white text.
    static let accent = rgb(0xFF5CA2)
    /// Text on `accent` (AC-12.12).
    static let onAccent = rgb(0x22081A)
    /// Accent-colored text and symbols on the page or a card.
    static let accentText = dynamic(dark: 0xFF85B9, light: 0xB3125E)
    /// The second data color, turquoise.
    static let second = dynamic(dark: 0x2FD6CB, light: 0x0E8F88)
    /// The form-warning band and its text.
    static let warning = rgb(0xFFD23F)
    static let onWarning = rgb(0x17130A)
    static let warningText = dynamic(dark: 0xFFC14A, light: 0x8F4A00)
    static let success = rgb(0x4FE0A6)
    static let successText = dynamic(dark: 0x4FE0A6, light: 0x0A6E4E)

    static let pageBackground = dynamic(dark: 0x17122B, light: 0xFBF1DC)
    static let cardSurface = dynamic(dark: 0x221B3D, light: 0xFFFAEE)
    static let quietSurface = dynamic(dark: 0x31284F, light: 0xF0E2C5)
    static let line = dynamic(dark: 0x3D3363, light: 0xE0D0AE)
    static let muted = dynamic(dark: 0xB7ADD6, light: 0x5F5279)
    /// Data that is not the current value: bars, the strip's easy parts.
    static let faint = dynamic(dark: 0x5C5088, light: 0xC5B8D3)

    /// The drawn body (specs/07 "Vücut çizimi"): one clay tone, not a skin color.
    static let body = dynamic(dark: 0xE8CFC0, light: 0xE3CDBF)
    static let bodyShade = dynamic(dark: 0x95697F, light: 0x9C7866)
    static let bodyCloth = dynamic(dark: 0x2A9C97, light: 0x1F8F8A)
    static let bodyHair = dynamic(dark: 0x4A3A6B, light: 0x4B3A5E)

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

extension SwiftUI.View {
    /// A system list or form on the page color; its rows take `Theme.cardSurface`.
    func themedPage() -> some SwiftUI.View { scrollContentBackground(.hidden).background(Theme.pageBackground) }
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
    var color: Color = Theme.warning

    var body: some SwiftUI.View {
        Text(text).font(.caption2.bold()).padding(.horizontal, 7).padding(.vertical, 2)
            .background(color.opacity(0.28), in: .capsule)
    }
}

/// The page's one retro mark (specs/12 "Görsel dil"): three bands behind H1's figure, like a tracksuit's.
struct RetroStripes: SwiftUI.View {
    var body: some SwiftUI.View {
        let colors = [Theme.second, Theme.warning, Theme.accent]
        Canvas { ctx, size in
            let w = size.width * 0.12
            for (i, c) in colors.enumerated() {
                let x = size.width * 0.24 + CGFloat(i) * w * 1.25, lean = size.height * 0.42
                var p = Path()
                p.addLines([CGPoint(x: x + lean / 2, y: 0), CGPoint(x: x + lean / 2 + w, y: 0),
                            CGPoint(x: x - lean / 2 + w, y: size.height), CGPoint(x: x - lean / 2, y: size.height)])
                p.closeSubpath()
                ctx.fill(p, with: .color(c))
            }
        }
        .accessibilityHidden(true)
    }
}

/// A move's looping figure, for cards and rows: decoration, the text beside it says what it is.
struct MoveFigure: SwiftUI.View {
    let id: String
    /// The start pose behind it; only where the figure is large enough.
    var ghost = false

    var body: some SwiftUI.View {
        if let demo = ExerciseCatalog.demo(for: id) {
            DemoPanel(demo: demo, guides: [], mirrored: false, equipment: ExerciseCatalog.pack(id)?.pack.equipment, showsExtra: false, showsGhost: ghost, ink: .primary, stillWhenReduced: true)
                .accessibilityHidden(true)
        }
    }
}
