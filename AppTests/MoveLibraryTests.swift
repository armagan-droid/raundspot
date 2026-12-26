import Foundation
import SoloEngine
import Testing
@testable import GymSpotSolo

/// AC-12.9: the movement library (H5) and its group buttons.
@MainActor @Suite("Movement library (AC-12.9)") struct MoveLibraryTests {
    private let packs = ExerciseCatalog.load()

    @Test func everyTemplateIsListedOnceInExactlyOneGroup() {
        let all = MoveLibraryFilter.filter(packs, group: .all, view: .all, query: "")
        #expect(all.map(\.pack.id) == packs.map(\.pack.id))
        var seen: [String] = []
        for g in LibraryGroup.allCases where g != .all {
            seen += MoveLibraryFilter.filter(packs, group: g, view: .all, query: "").map(\.pack.id)
        }
        #expect(seen.sorted() == packs.map(\.pack.id).sorted(), "a template in no group or in two")
        for p in packs { #expect(LibraryGroup.of(p.pack.id) != nil, "\(p.pack.id)") }
    }

    @Test func theViewFilterSplitsFrontAndSide() {
        let front = MoveLibraryFilter.filter(packs, group: .all, view: .front, query: "")
        let side = MoveLibraryFilter.filter(packs, group: .all, view: .side, query: "")
        #expect(front.allSatisfy { $0.pack.camera.views.contains(.front) } && side.allSatisfy { $0.pack.camera.views.contains(.side) })
        #expect(front.count + side.count == packs.count)
        #expect(front.contains { $0.pack.id == "sumo_squat" } && side.contains { $0.pack.id == "teep" })
    }

    @Test func searchMatchesBothLanguagesIgnoringCaseAndTurkishLetters() {
        func ids(_ q: String, _ g: LibraryGroup = .all) -> [String] { MoveLibraryFilter.filter(packs, group: g, view: .all, query: q).map(\.pack.id) }
        #expect(ids("ÇAPRAZ") == ["curtsy_lunge"])
        #expect(ids("capraz") == ["curtsy_lunge"])
        #expect(ids("curtsy") == ["curtsy_lunge"])
        #expect(ids("  şınav ").contains("incline_pushup") && ids("push-up").contains("decline_pushup"))
        #expect(ids("teep", .legs).isEmpty && ids("teep", .strikes) == ["teep"])
        #expect(ids("zzz").isEmpty)
    }

    @Test func groupsHoldTheirMoves() {
        func ids(_ g: LibraryGroup) -> Set<String> { Set(MoveLibraryFilter.filter(packs, group: g, view: .all, query: "").map(\.pack.id)) }
        #expect(ids(.eskiv) == Set(ExerciseCatalog.eskivIds))
        #expect(ids(.strikes) == ["teep", "knee_strike", "check"])
        #expect(ids(.cardio).isSuperset(of: ["knee_drive", "tuck_jump", "burpee"]))
        #expect(ids(.push).isSuperset(of: ["incline_pushup", "decline_pushup"]))
    }

    /// specs/04 "Ekipmanlı hareketler": the equipment filter splits the library, and the card says what is needed.
    @Test func theEquipmentFilterSplitsTheLibrary() throws {
        func ids(_ e: LibraryEquipment) -> [String] { MoveLibraryFilter.filter(packs, group: .all, view: .all, equipment: e, query: "").map(\.pack.id) }
        #expect(ids(.dumbbell).count == 5 && ids(.band).count == 5 && ids(.none).contains("squat"))
        #expect((ids(.none) + ids(.dumbbell) + ids(.band)).sorted() == packs.map(\.pack.id).sorted())
        let curl = try #require(packs.first { $0.pack.id == "db_curl" }), squat = try #require(packs.first { $0.pack.id == "squat" })
        #expect(MoveTile.spoken(curl).contains(String(localized: "equipment.dumbbell")) && !MoveTile.spoken(squat).contains(String(localized: "equipment.dumbbell")))
    }

    @Test func trialTemplatesAreLabelled() throws {
        let burpee = try #require(packs.first { $0.pack.id == "burpee" })
        #expect(MoveTile.spoken(burpee).contains(String(localized: "list.trial")))
        let squat = try #require(packs.first { $0.pack.id == "squat" })
        #expect(!MoveTile.spoken(squat).contains(String(localized: "list.trial")))
    }

    /// AC-12.8: H5's group buttons cover every template once, in order, without empty groups.
    @Test func groupButtonsCoverEveryTemplate() {
        let tiles = LibraryGroup.tiles(packs)
        #expect(tiles.map(\.group) == [.eskiv, .strikes, .legs, .push, .pull, .core, .cardio])
        #expect(tiles.map(\.count).reduce(0, +) == packs.count)
        #expect(LibraryGroup.tiles(packs.filter { $0.pack.id == "squat" }).map(\.group) == [.legs])
    }

    @Test func libraryTextsAreTranslated() throws {
        let keys = ["library.count %lld", "home.moves", "library.draft_note", "library.search", "library.empty", "library.all", "library.group.eskiv",
                    "library.view", "list.trial", "home.strikes"]
        for lang in ["tr", "en"] {
            let path = try #require(Bundle.main.path(forResource: lang, ofType: "lproj"), "\(lang)")
            let bundle = try #require(Bundle(path: path))
            for k in keys { #expect(bundle.localizedString(forKey: k, value: "∅", table: nil) != "∅", "\(lang) \(k)") }
        }
    }
}
