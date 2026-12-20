import Foundation
import SoloEngine
import Testing
@testable import GymSpotSolo

/// Movement Studio (specs/09 "Hareket Stüdyosu", AC-9.12): drafts stay out of the catalog; every name the
/// studio shows is in the String Catalog in both languages (specs/00 rule 8). The screens are Beta-only;
/// their logic is tested in SoloRecording (`StudioStoreTests`).
@MainActor @Suite("Movement Studio texts (AC-9.12)") struct StudioTextsTests {
    @Test func draftsAreNotInTheCatalog() {
        let ids = ExerciseCatalog.load().map(\.pack.id)
        #expect(!ids.isEmpty)
        #expect(!ids.contains { $0.hasPrefix("studio_") })
    }

    @Test func everyCandidateAndWarningHasATranslatedName() throws {
        let metrics = Set(CameraView.allCases.flatMap { Studio.candidates($0).map(\.id) }).map { "studio.metric." + $0 }
        let warnings = SuggestWarning.allCases.map { "studio.warning." + $0.rawValue }
        let screen = ["studio.title", "studio.new", "studio.build", "studio.try", "studio.share", "studio.error.unmarked",
                      "studio.error.too_few %lld", "studio.error.indistinct", "studio.error.invalid", "studio.counts %lld %lld",
                      "studio.demo", "studio.demo.counts", "studio.demo.not_counted", "studio.demo.error", "studio.editor.title",
                      "studio.editor.frame %lld %lld", "studio.editor.speed %lld"]
            + StudioDemo.Spread.allCases.map { "studio.editor.spread." + $0.rawValue }
        for lang in ["tr", "en"] {
            let path = try #require(Bundle.main.path(forResource: lang, ofType: "lproj"), "\(lang)")
            let bundle = try #require(Bundle(path: path))
            for k in metrics + warnings + screen {
                #expect(bundle.localizedString(forKey: k, value: "∅", table: nil) != "∅", "\(lang) \(k)")
            }
        }
    }
}
