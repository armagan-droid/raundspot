import SoloEngine
import Testing
@testable import GymSpotSolo

/// AC-12.8: H1's conditioning groups follow specs/04's tables.
@MainActor @Suite("Home layout (AC-12.8)") struct HomeLayoutTests {
    private let packs = ExerciseCatalog.load()

    @Test func everyConditioningTemplateIsInExactlyOneGroup() {
        let conditioning = packs.filter { !ExerciseCatalog.eskivIds.contains($0.pack.id) }.map(\.pack.id)
        #expect(!conditioning.isEmpty)
        let shown = ExerciseCatalog.grouped(packs.filter { !ExerciseCatalog.eskivIds.contains($0.pack.id) }).flatMap { $0.packs.map(\.pack.id) }
        #expect(shown.sorted() == conditioning.sorted(), "a template without a group, or in two")
        for id in conditioning { #expect(ExerciseCatalog.Group.of(id) != nil, "\(id)") }
    }

    @Test func groupsComeInTheTablesOrderAndEmptyOnesAreLeftOut() {
        #expect(ExerciseCatalog.Group.allCases == [.legs, .push, .core, .cardio])
        let groups = ExerciseCatalog.grouped(packs).map(\.group)
        #expect(groups == ExerciseCatalog.Group.allCases.filter(groups.contains))
        #expect(groups.allSatisfy { g in !ExerciseCatalog.grouped(packs).first { $0.group == g }!.packs.isEmpty })
    }

    @Test func noTemplateIsInTwoGroupsAndEskivsAreInNone() {
        let all = ExerciseCatalog.Group.members.values.flatMap { $0 }
        #expect(Set(all).count == all.count)
        for id in ExerciseCatalog.eskivIds { #expect(ExerciseCatalog.Group.of(id) == nil, "\(id)") }
    }

    @Test func aMoveCardReadsAsOneSentence() throws {
        let squat = try #require(packs.first { $0.pack.id == "squat" })
        let spoken = MoveCard.spoken(squat)
        #expect(spoken.contains(Lang.text(squat.pack.name)) && spoken.split(separator: ",").count >= 2)
    }
}
