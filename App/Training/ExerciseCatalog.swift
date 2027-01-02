import Foundation
import SoloEngine
import SwiftUI

/// The templates in the bundle's `exercises/` (copied at build time, specs/02),
/// loaded for Vision 2D (H2). Templates the pose pipeline cannot serve are
/// rejected by the loader and not listed (specs/03).
enum ExerciseCatalog {
    static func load() -> [LoadedRulePack] {
        guard let dir = Bundle.main.url(forResource: "exercises", withExtension: nil),
              let files = try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)
        else { return [] }
        return files.filter { $0.pathExtension == "json" }
            .compactMap { url in (try? Data(contentsOf: url)).flatMap { try? RulePackLoader.load(data: $0, capabilities: .vision19TwoD).get() } }
            .sorted { order($0.pack.id) < order($1.pack.id) }
    }

    /// The template's demo animation, if the bundle has one (specs/04).
    static func demo(for id: String) -> ExerciseDemo? {
        guard let url = Bundle.main.url(forResource: id, withExtension: "json", subdirectory: "exercises/demos"),
              let json = try? JSONValue.parse(contentsOf: url) else { return nil }
        return try? ExerciseDemo.parse(json)
    }

    /// The bundle does not change while the app runs: loaded once.
    private static let cached = load()

    static func pack(_ id: String) -> LoadedRulePack? { cached.first { $0.pack.id == id } }

    static let eskivIds = ["slip_left", "slip_right", "slip", "duck", "bob_weave_left", "bob_weave_right", "lean_back"]

    /// Strikes and the check (specs/04 "Ek hareketler", 12 H1 "Vuruş ve blok").
    static let strikeIds = ["teep", "knee_strike", "check"]

    /// Technique templates: a single one runs as a technique block (lenient), not conditioning.
    static let techniqueIds = eskivIds + strikeIds

    /// "Guided first" templates (specs/04 "Ek hareketler"): measured in trial, labelled, never in a ready-made workout (AC-4.16).
    static let trial: Set<String> = ["glute_bridge", "donkey_kick", "crunch", "situp", "leg_raise", "mountain_climber", "burpee", "superman"]

    /// Ready-made workouts (specs/06) whose templates all load.
    static func workouts(_ packs: [LoadedRulePack]) -> [Workout] {
        guard let dir = Bundle.main.url(forResource: "exercises/workouts", withExtension: nil),
              let files = try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) else { return [] }
        let ids = Set(packs.map(\.pack.id))
        let order = ["eskiv_temeli", "refleks", "yorgun_refleks", "kondisyon", "hizli_karma", "evde_muay_thai", "evde_boks"]
        return files.filter { $0.pathExtension == "json" }
            .compactMap { (try? JSONValue.parse(contentsOf: $0)).flatMap { try? Workout.parse($0) } }
            .filter { w in w.blocks.allSatisfy { $0.exerciseId.map(ids.contains) ?? true } && w.choices.allSatisfy { $0.from.allSatisfy(ids.contains) } }
            .sorted { (order.firstIndex(of: $0.id) ?? 99) < (order.firstIndex(of: $1.id) ?? 99) }
    }

    /// The bundle's reflex catalog (specs/05), nil if missing or invalid.
    static func reflexCatalog(_ id: String = "muay_thai") -> ReflexCatalog? {
        guard let url = Bundle.main.url(forResource: id, withExtension: "json", subdirectory: "exercises/reflex"),
              let json = try? JSONValue.parse(contentsOf: url) else { return nil }
        return try? ReflexCatalog.parse(json).get()
    }

    /// The MET table (specs/08), nil if missing.
    static func metTable() -> METTable? {
        guard let url = Bundle.main.url(forResource: "met", withExtension: "json", subdirectory: "exercises/energy"),
              let json = try? JSONValue.parse(contentsOf: url) else { return nil }
        return try? METTable.parse(json)
    }

    /// AC-5.8: TestFlight and development builds run a draft catalog (labelled); the App Store build only an approved one.
    static var isReleaseBuild: Bool {
        #if DEBUG || BETA
        false
        #else
        true
        #endif
    }

    /// A guided step's demo (specs/04 "Adım gösterimleri").
    static func stepDemo(for key: String) -> ExerciseDemo? {
        guard let url = Bundle.main.url(forResource: key, withExtension: "json", subdirectory: "exercises/demos/steps"),
              let json = try? JSONValue.parse(contentsOf: url) else { return nil }
        return try? ExerciseDemo.parse(json)
    }

    /// H1's conditioning groups (specs/12 AC-12.8), from specs/04's tables: legs, push, pull, core, cardio.
    enum Group: String, CaseIterable {
        case legs, push, pull, core, cardio

        var title: LocalizedStringKey { LocalizedStringKey("home.group." + rawValue) }

        var symbol: String {
            switch self {
            case .legs: "figure.strengthtraining.functional"
            case .push: "figure.core.training"
            case .pull: "figure.rower"
            case .core: "figure.pilates"
            case .cardio: "figure.run"
            }
        }

        static let members: [Group: [String]] = [
            .legs: ["squat", "sumo_squat", "jump_squat", "reverse_lunge", "forward_lunge", "split_squat", "side_lunge", "curtsy_lunge",
                    "good_morning", "wall_sit", "glute_bridge", "donkey_kick", "calf_raise",
                    "goblet_squat", "db_rdl", "band_squat"],
            .push: ["pushup", "incline_pushup", "knee_pushup", "decline_pushup", "pike_pushup", "chair_dips",
                    "db_shoulder_press", "band_chest_press", "band_lateral_raise"],
            .pull: ["db_row", "db_curl", "band_row", "band_pulldown"],
            .core: ["plank", "side_plank", "crunch", "situp", "leg_raise", "bicycle_crunch", "superman", "mountain_climber",
                    "single_leg_balance", "guard_hold"],
            .cardio: ["jumping_jack", "knee_drive", "tuck_jump", "burpee", "jump_rope", "skater", "butt_kick"],
        ]

        static func of(_ id: String) -> Group? { allCases.first { members[$0]!.contains(id) } }
    }

    /// The conditioning templates by group, in the table's order; empty groups left out.
    static func grouped(_ packs: [LoadedRulePack]) -> [(group: Group, packs: [LoadedRulePack])] {
        let byId = Dictionary(uniqueKeysWithValues: packs.map { ($0.pack.id, $0) })
        return Group.allCases.compactMap { g in
            let members = Group.members[g]!.compactMap { byId[$0] }
            return members.isEmpty ? nil : (g, members)
        }
    }

    /// Eskivs and strikes first, then conditioning (specs/04 "Şablon seti").
    private static func order(_ id: String) -> String {
        return techniqueIds.firstIndex(of: id).map { String(format: "0%02d", $0) } ?? "1" + id
    }
}

/// The user's language for template texts: Turkish when the system language is Turkish.
/// The cue sounds and their `cues.json` in the bundle (specs/05 "Ses dosyaları ve meta veri").
enum CueAudio {
    static func dir(_ lang: String) -> URL? { Bundle.main.url(forResource: lang, withExtension: nil, subdirectory: "audio") }
}

enum Lang {
    static var isTurkish: Bool { Locale.current.language.languageCode?.identifier == "tr" }
    static var code: String { isTurkish ? "tr" : "en" }
    static func text(_ t: LocalizedText) -> String { isTurkish ? t.tr : t.en }
}
