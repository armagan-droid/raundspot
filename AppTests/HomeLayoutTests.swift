import Foundation
import SoloEngine
import SwiftUI
import Testing
@testable import GymSpotSolo

/// AC-12.8: H1's conditioning groups follow specs/04's tables.
@MainActor @Suite("Home layout (AC-12.8)") struct HomeLayoutTests {
    private let packs = ExerciseCatalog.load()

    @Test func everyConditioningTemplateIsInExactlyOneGroup() {
        let conditioning = packs.filter { !ExerciseCatalog.techniqueIds.contains($0.pack.id) }.map(\.pack.id)
        #expect(!conditioning.isEmpty)
        let shown = ExerciseCatalog.grouped(packs.filter { !ExerciseCatalog.techniqueIds.contains($0.pack.id) }).flatMap { $0.packs.map(\.pack.id) }
        #expect(shown.sorted() == conditioning.sorted(), "a template without a group, or in two")
        for id in conditioning { #expect(ExerciseCatalog.Group.of(id) != nil, "\(id)") }
    }

    @Test func groupsComeInTheTablesOrderAndEmptyOnesAreLeftOut() {
        #expect(ExerciseCatalog.Group.allCases == [.legs, .push, .pull, .core, .cardio])
        let groups = ExerciseCatalog.grouped(packs).map(\.group)
        #expect(groups == ExerciseCatalog.Group.allCases.filter(groups.contains))
        #expect(groups.allSatisfy { g in !ExerciseCatalog.grouped(packs).first { $0.group == g }!.packs.isEmpty })
    }

    @Test func noTemplateIsInTwoGroupsAndEskivsAreInNone() {
        let all = ExerciseCatalog.Group.members.values.flatMap { $0 }
        #expect(Set(all).count == all.count)
        for id in ExerciseCatalog.techniqueIds { #expect(ExerciseCatalog.Group.of(id) == nil, "\(id)") }
    }

    /// specs/12 H1: the strikes and the check have their own row; every technique template loads.
    @Test func strikesAreTechniqueTemplates() {
        let ids = Set(packs.map(\.pack.id))
        for id in ExerciseCatalog.techniqueIds { #expect(ids.contains(id), "\(id)") }
        #expect(Set(ExerciseCatalog.strikeIds) == ["teep", "knee_strike", "check"])
    }

    /// AC-4.16: "guided first" templates load, are grouped, and are in no ready-made workout.
    @Test func trialTemplatesAreInNoWorkout() throws {
        let ids = Set(packs.map(\.pack.id))
        for id in ExerciseCatalog.trial { #expect(ids.contains(id) && ExerciseCatalog.Group.of(id) != nil, "\(id)") }
        let dir = try #require(Bundle.main.url(forResource: "exercises/workouts", withExtension: nil))
        for url in try FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) where url.pathExtension == "json" {
            let text = try String(contentsOf: url, encoding: .utf8)
            for id in ExerciseCatalog.trial { #expect(!text.contains("\"\(id)\""), "\(url.lastPathComponent) \(id)") }
        }
    }

    @Test func aMoveRowReadsAsOneSentence() throws {
        let squat = try #require(packs.first { $0.pack.id == "squat" })
        let spoken = MoveTile.spoken(squat)
        #expect(spoken.contains(Lang.text(squat.pack.name)) && spoken.split(separator: ",").count >= 2)
    }

    /// AC-12.13: today's workout and the reflex card are not repeated below; every ready-made workout starts from one place.
    @Test func everyWorkoutIsOnTheHomeOnce() throws {
        let workouts = ExerciseCatalog.workouts(packs)
        let byId = Dictionary(uniqueKeysWithValues: packs.map { ($0.pack.id, $0) })
        for last in [nil, "single_squat", "user_gone"] + workouts.map(\.id) as [String?] {
            let today = try #require(HomeSuggestion.pick(last: last, workouts: workouts, packs: byId))
            var ids = HomeSuggestion.others(than: today, workouts: workouts).map(\.id) + ["refleks"]
            if case .workout(let w) = today, w.id != "refleks" { ids.append(w.id) }
            #expect(ids.sorted() == workouts.map(\.id).sorted(), "\(last ?? "first launch")")
            #expect(ExerciseCatalog.demo(for: today.figureMove) != nil)
        }
    }

    /// AC-12.13: one part per block, wider for longer ones; a figure for every workout.
    @Test func theStripHasAPartPerBlock() {
        for w in ExerciseCatalog.workouts(packs) {
            let parts = WorkoutStrip.parts(w)
            #expect(parts.count == w.blocks.count && parts.allSatisfy { $0.minutes >= 1 }, "\(w.id)")
            #expect(parts.first?.kind == .easy && parts.last?.kind == .easy, "\(w.id)")
            #expect(parts.contains { $0.kind == .reflex } == w.blocks.contains { $0.kind == "reflex" })
            #expect(ExerciseCatalog.demo(for: w.figureMove) != nil, "\(w.id)")
        }
        for p in packs { #expect(ExerciseCatalog.demo(for: p.pack.id) != nil, "\(p.pack.id)") }
    }

    /// The large title never breaks a word: every ready-made and move name, both languages, narrow and wide phones.
    @Test func largeTitlesKeepTheirWordsWhole() {
        let names = ExerciseCatalog.workouts(packs).flatMap { [$0.name.tr, $0.name.en] } + packs.flatMap { [$0.pack.name.tr, $0.pack.name.en] }
        for width in [167.0, 176, 200] {
            for name in names {
                let font = Font(DisplayTitle.font(DisplayTitle.size(name, width: width, largest: 84)))
                for word in name.split(separator: " ") {
                    let w = LiveLayoutTests.idealSize(Text(verbatim: String(word)).font(font).fixedSize()).width
                    #expect(w <= width, "\(name): \(word) is \(w) wide, room \(width)")
                }
            }
        }
    }

    /// AC-12.15: SwiftUI's render thread asks for the colors while something animates (the posture crash of build 202612251348).
    @Test func colorsResolveOffTheMainThread() async {
        let colors = [Theme.accent, Theme.onAccent, Theme.accentText, Theme.second, Theme.warning, Theme.onWarning, Theme.warningText,
                      Theme.success, Theme.successText, Theme.body, Theme.bodyShade, Theme.bodyCloth, Theme.bodyHair, Theme.pageBackground,
                      Theme.cardSurface, Theme.quietSurface, Theme.line, Theme.muted, Theme.faint].map { UIColor($0) }
        let resolved = await withCheckedContinuation { done in
            DispatchQueue.global().async { @Sendable in
                done.resume(returning: colors.map { c in
                    [UIUserInterfaceStyle.dark, .light].map { c.resolvedColor(with: UITraitCollection(userInterfaceStyle: $0)) }
                }.count)
            }
        }
        #expect(resolved == colors.count)
    }

    /// WCAG contrast of two colors in one appearance.
    static func contrast(_ a: Color, _ b: Color, _ s: UIUserInterfaceStyle) -> Double {
        func lum(_ c: Color) -> Double {
            var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
            UIColor(c).resolvedColor(with: UITraitCollection(userInterfaceStyle: s)).getRed(&r, green: &g, blue: &b, alpha: &a)
            let l = [r, g, b].map { $0 <= 0.03928 ? Double($0) / 12.92 : pow((Double($0) + 0.055) / 1.055, 2.4) }
            return 0.2126 * l[0] + 0.7152 * l[1] + 0.0722 * l[2]
        }
        return (max(lum(a), lum(b)) + 0.05) / (min(lum(a), lum(b)) + 0.05)
    }

    /// AC-12.12: WCAG contrast of the texts on accent, page and card, in dark and light.
    @Test func textColorsAreReadable() {
        for s in [UIUserInterfaceStyle.dark, .light] {
            func ratio(_ a: Color, _ b: Color) -> Double { Self.contrast(a, b, s) }
            #expect(ratio(Theme.onAccent, Theme.accent) >= 4.5 && ratio(Theme.onWarning, Theme.warning) >= 4.5)
            for ground in [Theme.pageBackground, Theme.cardSurface] {
                for text in [Theme.accentText, Theme.muted, Theme.warningText, Theme.successText] { #expect(ratio(text, ground) >= 4.5, "\(s.rawValue)") }
            }
        }
    }

    /// The home's texts are in the String Catalog in both languages (specs/00 rule 8).
    @Test func homeTextsAreTranslated() throws {
        let keys = ["home.strikes", "home.start", "home.reflex.ms", "home.reflex.last", "home.blocks %lld", "progress.stat.hits", "home.other", "home.strip.easy",
                    "home.strip.accessibility %lld", "home.reflex.start %lld", "home.reflex.cues %lld", "tab.today", "training.safety.title",
                    "training.safety.phone", "training.safety.how", "training.finish.ask", "training.finish.workout", "progress.week.count %lld",
                    "progress.rt.last", "progress.rt.range %lld %lld", "progress.rt.band"]
            + ExerciseCatalog.Group.allCases.map { "home.group." + $0.rawValue }
        for lang in ["tr", "en"] {
            let path = try #require(Bundle.main.path(forResource: lang, ofType: "lproj"), "\(lang)")
            let bundle = try #require(Bundle(path: path))
            for k in keys {
                #expect(bundle.localizedString(forKey: k, value: "∅", table: nil) != "∅", "\(lang) \(k)")
            }
        }
    }
}
