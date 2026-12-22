import SwiftUI

/// The visual language off the training screens (specs/12 "Görsel dil"): one accent, cards, rounded numbers.
enum Theme {
    /// Red-orange: buttons, selection and numbers.
    static let accent = Color(red: 0.95, green: 0.33, blue: 0.20)
    static let accentDeep = Color(red: 0.78, green: 0.16, blue: 0.16)
    static let cornerRadius: CGFloat = 20
    static let cardSurface = Color(uiColor: .secondarySystemGroupedBackground)
    static let pageBackground = Color(uiColor: .systemGroupedBackground)
}

extension SwiftUI.View {
    /// A rounded card on the grouped background's secondary surface.
    func card(padding: CGFloat = 16) -> some SwiftUI.View {
        self.padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.cardSurface, in: .rect(cornerRadius: Theme.cornerRadius))
    }
}

/// A section's title with its symbol.
struct SectionTitle: SwiftUI.View {
    let title: LocalizedStringKey
    let symbol: String

    var body: some SwiftUI.View {
        Label { Text(title).font(.title3.bold()) } icon: {
            Image(systemName: symbol).foregroundStyle(Theme.accent).accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityAddTraits(.isHeader)
    }
}

/// A large rounded number with its caption (specs/12 "Sayılar").
struct StatTile: SwiftUI.View {
    let value: String
    let caption: LocalizedStringKey
    let symbol: String

    var body: some SwiftUI.View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: symbol).font(.callout.weight(.semibold)).foregroundStyle(Theme.accent).accessibilityHidden(true)
            Text(value).font(.system(.title, design: .rounded).weight(.bold)).monospacedDigit()
                .minimumScaleFactor(0.6).lineLimit(1)
            Text(caption).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
        .card(padding: 14)
        .accessibilityElement(children: .combine)
    }
}

/// The accent capsule button.
struct AccentButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some SwiftUI.View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.white)
            .padding(.horizontal, 22)
            .frame(minHeight: 44)
            .background(Theme.accent.opacity(configuration.isPressed ? 0.75 : 1), in: .capsule)
    }
}

/// The second choice beside an accent button.
struct QuietButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some SwiftUI.View {
        configuration.label
            .font(.headline)
            .foregroundStyle(Theme.accent)
            .padding(.horizontal, 22)
            .frame(minHeight: 44)
            .background(Theme.accent.opacity(configuration.isPressed ? 0.24 : 0.14), in: .capsule)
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
