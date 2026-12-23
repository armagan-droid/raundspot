import SoloEngine
import SwiftUI

/// H5's filters (specs/12 H5, AC-12.9): every template in exactly one group.
enum LibraryGroup: String, CaseIterable, Identifiable {
    case all, eskiv, strikes, legs, push, core, cardio

    var id: String { rawValue }

    var title: LocalizedStringKey {
        switch self {
        case .all: "library.all"
        case .eskiv: "library.group.eskiv"
        case .strikes: "home.strikes"
        case .legs, .push, .core, .cardio: LocalizedStringKey("home.group." + rawValue)
        }
    }

    var symbol: String {
        switch self {
        case .all: "square.grid.2x2.fill"
        case .eskiv: "figure.boxing"
        case .strikes: "figure.kickboxing"
        case .legs, .push, .core, .cardio: ExerciseCatalog.Group(rawValue: rawValue)!.symbol
        }
    }

    /// H1's tiles in order; empty groups left out (AC-12.8).
    static func tiles(_ packs: [LoadedRulePack]) -> [(group: LibraryGroup, count: Int)] {
        allCases.filter { $0 != .all }.compactMap { g in
            let n = packs.filter { of($0.pack.id) == g }.count
            return n == 0 ? nil : (g, n)
        }
    }

    init(_ g: ExerciseCatalog.Group) { self = LibraryGroup(rawValue: g.rawValue)! }

    /// The template's own group (never `.all`); nil only for a template the tables do not name.
    static func of(_ id: String) -> LibraryGroup? {
        if ExerciseCatalog.eskivIds.contains(id) { return .eskiv }
        if ExerciseCatalog.strikeIds.contains(id) { return .strikes }
        return ExerciseCatalog.Group.of(id).map(LibraryGroup.init)
    }
}

enum LibraryView: String, CaseIterable, Identifiable {
    case all, front, side
    var id: String { rawValue }
    var title: LocalizedStringKey {
        switch self {
        case .all: "library.all"
        case .front: "list.view.front"
        case .side: "list.view.side"
        }
    }
}

enum MoveLibraryFilter {
    /// Lowercased, Turkish letters folded to ASCII, diacritics removed: "Çapraz" and "capraz" match.
    static func fold(_ s: String) -> String {
        let map: [Character: Character] = ["ç": "c", "ğ": "g", "ı": "i", "ö": "o", "ş": "s", "ü": "u", "İ": "i", "I": "i"]
        let mapped = String(s.map { map[$0] ?? $0 })
        return mapped.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US_POSIX")).lowercased()
    }

    /// The templates in the group, with the view, whose Turkish or English name contains the query; catalog order.
    static func filter(_ packs: [LoadedRulePack], group: LibraryGroup, view: LibraryView, query: String) -> [LoadedRulePack] {
        let q = fold(query.trimmingCharacters(in: .whitespacesAndNewlines))
        return packs.filter { p in
            (group == .all || LibraryGroup.of(p.pack.id) == group)
                && (view == .all || p.pack.camera.views.contains(view == .front ? .front : .side))
                && (q.isEmpty || fold(p.pack.name.tr).contains(q) || fold(p.pack.name.en).contains(q))
        }
    }
}

/// H5: every movement, searchable and filtered (specs/12).
struct MoveLibrary: SwiftUI.View {
    let packs: [LoadedRulePack]
    let start: (LoadedRulePack) -> Void
    /// Picking for H6 (specs/12 H5 "seçim kipi"): rows are ticked and "Ekle (N)" returns them in the order ticked.
    var picking: (([String]) -> Void)?
    var pickLimit = UserWorkoutLimits.moves.upperBound
    /// "Antrenman oluştur" (H6) from the browsing library.
    var create: (() -> Void)?
    @State var group: LibraryGroup = .all
    @State private var view: LibraryView = .all
    @State private var query = ""
    @State private var picked: [String] = []
    @Environment(\.estimateWeightKg) private var weightKg

    var body: some SwiftUI.View {
        let shown = MoveLibraryFilter.filter(packs, group: group, view: view, query: query)
        List {
            Section {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(LibraryGroup.allCases) { g in
                            Button { group = g } label: {
                                Text(g.title).font(.subheadline.weight(group == g ? .semibold : .regular))
                                    .padding(.horizontal, 12).padding(.vertical, 6)
                                    .background(group == g ? Theme.accent.opacity(0.25) : Color.secondary.opacity(0.12), in: .capsule)
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(group == g ? .isSelected : [])
                        }
                    }
                }
                Picker("library.view", selection: $view) {
                    ForEach(LibraryView.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
            }
            Section {
                if shown.isEmpty {
                    Text("library.empty").foregroundStyle(.secondary)
                }
                ForEach(shown, id: \.pack.id) { loaded in
                    if picking != nil {
                        let on = picked.contains(loaded.pack.id)
                        Button { picked = MovePicks.toggle(picked, loaded.pack.id, limit: pickLimit) } label: {
                            HStack {
                                MoveRow(loaded: loaded)
                                Image(systemName: on ? "checkmark.circle.fill" : "circle")
                                    .font(.title3).foregroundStyle(on ? Theme.accent : .secondary).accessibilityHidden(true)
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(on ? .isSelected : [])
                    } else {
                        Button { start(loaded) } label: { MoveRow(loaded: loaded) }
                            .buttonStyle(.plain)
                    }
                }
            } footer: {
                VStack(alignment: .leading, spacing: 6) {
                    if !shown.isEmpty { Text(weightKg == nil ? "energy.no_weight" : "energy.explain") }
                    if shown.contains(where: { $0.pack.status == .draft }) { Text("library.draft_note") }
                }
            }
        }
        .searchable(text: $query, prompt: Text("library.search"))
        .navigationTitle(Text("library.title"))
        .toolbar {
            if let picking {
                ToolbarItem(placement: .confirmationAction) {
                    Button("library.add \(picked.count)") { picking(picked) }.disabled(picked.isEmpty)
                }
            } else if let create {
                ToolbarItem(placement: .primaryAction) {
                    Button(action: create) { Label("builder.title", systemImage: "plus.rectangle.on.rectangle") }
                }
            }
        }
    }
}

/// H5's picks in the order they were ticked (AC-12.11).
enum MovePicks {
    static func toggle(_ picked: [String], _ id: String, limit: Int) -> [String] {
        if let i = picked.firstIndex(of: id) {
            var p = picked
            p.remove(at: i)
            return p
        }
        return picked.count < limit ? picked + [id] : picked
    }
}

/// One H5 row: small demo, name, short how-to, view and labels.
struct MoveRow: SwiftUI.View {
    let loaded: LoadedRulePack
    @Environment(\.estimateWeightKg) private var weightKg

    var body: some SwiftUI.View {
        let front = loaded.pack.camera.views.contains(.front)
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 10).fill(Theme.accent.opacity(0.10))
                if let demo = ExerciseCatalog.demo(for: loaded.pack.id) {
                    DemoPanel(demo: demo, guides: [], mirrored: false, showsExtra: false, ink: .primary, stillWhenReduced: true).padding(4)
                }
            }
            .frame(width: 64, height: 64)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(Lang.text(loaded.pack.name)).font(.headline)
                if let how = loaded.pack.howTo {
                    Text(Lang.text(how)).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                }
                HStack(spacing: 6) {
                    Label(front ? "list.view.front" : "list.view.side", systemImage: front ? "person.fill" : "figure.walk")
                        .font(.caption).foregroundStyle(.secondary)
                    if ExerciseCatalog.trial.contains(loaded.pack.id) { Pill(text: "list.trial", color: .orange) }
                }
                MoveEnergyLabel(exerciseId: loaded.pack.id)
            }
            Spacer(minLength: 0)
        }
        .contentShape(.rect)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(Self.spoken(loaded, weightKg: weightKg)))
        .accessibilityAddTraits(.isButton)
    }

    /// Name, view, trial label and calorie estimate, in one sentence for VoiceOver.
    static func spoken(_ loaded: LoadedRulePack, weightKg: Double? = nil) -> String {
        let view = loaded.pack.camera.views.contains(.front) ? String(localized: "list.view.front") : String(localized: "list.view.side")
        var parts = [Lang.text(loaded.pack.name), view]
        if ExerciseCatalog.trial.contains(loaded.pack.id) { parts.append(String(localized: "list.trial")) }
        if let n = MoveEnergyLabel.tenMinutes(loaded.pack.id, weightKg: weightKg) { parts.append(String(localized: "energy.ten_minutes \(n)")) }
        return parts.joined(separator: ", ")
    }
}
