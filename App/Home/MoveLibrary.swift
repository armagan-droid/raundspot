import SoloEngine
import SwiftUI

/// H5's filters (specs/12 H5, AC-12.9): every template in exactly one group.
enum LibraryGroup: String, CaseIterable, Identifiable {
    case all, eskiv, strikes, legs, push, pull, core, cardio

    var id: String { rawValue }

    var title: LocalizedStringKey {
        switch self {
        case .all: "library.all"
        case .eskiv: "library.group.eskiv"
        case .strikes: "home.strikes"
        case .legs, .push, .pull, .core, .cardio: LocalizedStringKey("home.group." + rawValue)
        }
    }

    var symbol: String {
        switch self {
        case .all: "square.grid.2x2.fill"
        case .eskiv: "figure.boxing"
        case .strikes: "figure.kickboxing"
        case .legs, .push, .pull, .core, .cardio: ExerciseCatalog.Group(rawValue: rawValue)!.symbol
        }
    }

    /// H5's group buttons in order; empty groups left out (AC-12.8).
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

/// H5's equipment filter (specs/04 "Ekipmanlı hareketler").
enum LibraryEquipment: String, CaseIterable, Identifiable {
    case all, none, dumbbell, band
    var id: String { rawValue }
    var title: LocalizedStringKey { self == .all ? "library.all" : LocalizedStringKey("equipment." + rawValue) }

    func matches(_ e: Equipment?) -> Bool { self == .all || (e?.kind.rawValue ?? "none") == rawValue }
}

enum MoveLibraryFilter {
    /// Lowercased, Turkish letters folded to ASCII, diacritics removed: "Çapraz" and "capraz" match.
    static func fold(_ s: String) -> String {
        let map: [Character: Character] = ["ç": "c", "ğ": "g", "ı": "i", "ö": "o", "ş": "s", "ü": "u", "İ": "i", "I": "i"]
        let mapped = String(s.map { map[$0] ?? $0 })
        return mapped.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US_POSIX")).lowercased()
    }

    /// The templates in the group, with the view, whose Turkish or English name contains the query; catalog order.
    static func filter(_ packs: [LoadedRulePack], group: LibraryGroup, view: LibraryView, equipment: LibraryEquipment = .all, query: String) -> [LoadedRulePack] {
        let q = fold(query.trimmingCharacters(in: .whitespacesAndNewlines))
        return packs.filter { p in
            (group == .all || LibraryGroup.of(p.pack.id) == group)
                && (view == .all || p.pack.camera.views.contains(view == .front ? .front : .side))
                && equipment.matches(p.pack.equipment)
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
    @State private var equipment: LibraryEquipment = .all
    @State private var query = ""
    @State private var picked: [String] = []
    @Environment(\.estimateWeightKg) private var weightKg
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some SwiftUI.View {
        let shown = MoveLibraryFilter.filter(packs, group: group, view: view, equipment: equipment, query: query)
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach([.all] + LibraryGroup.tiles(packs).map(\.group)) { g in
                            Button { group = g } label: {
                                Text(g.title).font(.subheadline.weight(.semibold))
                                    .foregroundStyle(group == g ? Theme.pageBackground : .primary)
                                    .padding(.horizontal, 16).frame(minHeight: 44)
                                    .background(group == g ? Color.primary : Theme.quietSurface, in: .capsule)
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(group == g ? .isSelected : [])
                        }
                    }
                    .padding(.horizontal, Theme.margin)
                }
                .padding(.horizontal, -Theme.margin)
                Text(shown.isEmpty ? "library.empty" : "library.count \(shown.count)").font(.subheadline).foregroundStyle(Theme.muted)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12, alignment: .top), count: typeSize.isAccessibilitySize ? 1 : 2), spacing: 12) {
                    ForEach(shown, id: \.pack.id) { loaded in
                        let on = picked.contains(loaded.pack.id)
                        Button {
                            if picking == nil { start(loaded) } else { picked = MovePicks.toggle(picked, loaded.pack.id, limit: pickLimit) }
                        } label: { MoveTile(loaded: loaded, picked: picking == nil ? nil : on) }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
                VStack(alignment: .leading, spacing: 6) {
                    if !shown.isEmpty { Text(weightKg == nil ? "energy.no_weight" : "energy.explain") }
                    if shown.contains(where: { $0.pack.status == .draft }) { Text("library.draft_note") }
                }
                .font(.footnote).foregroundStyle(Theme.muted)
            }
            .padding(.horizontal, Theme.margin)
            .padding(.bottom, 20)
        }
        .background(Theme.pageBackground)
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: Text("library.search"))
        .navigationTitle(Text("home.moves"))
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Picker("library.view", selection: $view) {
                        ForEach(LibraryView.allCases) { Text($0.title).tag($0) }
                    }
                    Picker("equipment.title", selection: $equipment) {
                        ForEach(LibraryEquipment.allCases) { Text($0.title).tag($0) }
                    }
                } label: {
                    Label("library.filter", systemImage: view == .all && equipment == .all ? "line.3.horizontal.decrease" : "line.3.horizontal.decrease.circle.fill")
                }
            }
            if let picking {
                ToolbarItem(placement: .confirmationAction) {
                    Button("library.add \(picked.count)") { picking(picked) }.disabled(picked.isEmpty)
                }
            } else if let create {
                ToolbarItem(placement: .primaryAction) {
                    Button(action: create) { Label("builder.title", systemImage: "plus") }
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

/// One H5 card: the move's figure, name, view, calorie estimate and label; the how-to is on S2 and T1.
struct MoveTile: SwiftUI.View {
    let loaded: LoadedRulePack
    /// nil outside the picking mode.
    var picked: Bool?
    @Environment(\.estimateWeightKg) private var weightKg

    var body: some SwiftUI.View {
        VStack(alignment: .leading, spacing: 10) {
            MoveFigure(id: loaded.pack.id, ghost: true)
                .frame(maxWidth: .infinity).frame(height: 156)
                .overlay(alignment: .topTrailing) {
                    if let picked {
                        Image(systemName: picked ? "checkmark.circle.fill" : "circle")
                            .font(.title2).foregroundStyle(picked ? Theme.accentText : Theme.muted)
                    }
                }
            VStack(alignment: .leading, spacing: 2) {
                Text(Lang.text(loaded.pack.name)).font(.headline).multilineTextAlignment(.leading)
                Text(loaded.pack.camera.views.contains(.front) ? "list.view.front" : "list.view.side").font(.footnote).foregroundStyle(Theme.muted)
                if let e = loaded.pack.equipment { Text(LocalizedStringKey("equipment." + e.kind.rawValue)).font(.footnote.weight(.semibold)) }
                if let n = MoveEnergyLabel.tenMinutes(loaded.pack.id, weightKg: weightKg) {
                    Text("energy.ten_minutes \(n)").font(.caption).foregroundStyle(Theme.muted)
                }
                if ExerciseCatalog.trial.contains(loaded.pack.id) { Pill(text: "list.trial", color: Theme.warning).padding(.top, 4) }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Theme.cardSurface, in: .rect(cornerRadius: Theme.cornerRadius))
        .overlay { if picked == true { RoundedRectangle(cornerRadius: Theme.cornerRadius).strokeBorder(Theme.accent, lineWidth: 2) } }
        .contentShape(.rect(cornerRadius: Theme.cornerRadius))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(Self.spoken(loaded, weightKg: weightKg)))
        .accessibilityAddTraits(.isButton)
    }

    /// Name, view, trial label and calorie estimate, in one sentence for VoiceOver.
    static func spoken(_ loaded: LoadedRulePack, weightKg: Double? = nil) -> String {
        let view = loaded.pack.camera.views.contains(.front) ? String(localized: "list.view.front") : String(localized: "list.view.side")
        var parts = [Lang.text(loaded.pack.name), view]
        if let e = loaded.pack.equipment { parts.append(String(localized: e.kind == .dumbbell ? "equipment.dumbbell" : "equipment.band")) }
        if ExerciseCatalog.trial.contains(loaded.pack.id) { parts.append(String(localized: "list.trial")) }
        if let n = MoveEnergyLabel.tenMinutes(loaded.pack.id, weightKg: weightKg) { parts.append(String(localized: "energy.ten_minutes \(n)")) }
        return parts.joined(separator: ", ")
    }
}
