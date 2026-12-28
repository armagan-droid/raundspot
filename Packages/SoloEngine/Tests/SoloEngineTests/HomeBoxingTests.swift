import Foundation
import Testing
@testable import SoloEngine

/// specs/06 "Evde Boks" (AC-6.20).
@Suite("Boxing at home (AC-6.20)") struct HomeBoxingTests {
    static func workout() throws -> Workout {
        try Workout.parse(Repo.read(Repo.exercises.appendingPathComponent("workouts/evde_boks.json")))
    }

    @Test func isAboutFortyMinutesOfBoxing() throws {
        let w = try Self.workout()
        #expect(w.sport == "boxing")
        #expect((38...45).contains(w.estimatedMinutes) && w.estimatedMinutes == UserWorkout.estimatedMinutes(w.blocks))
        guard case .warmup = w.blocks.first, case .guided(let last)? = w.blocks.last else { Issue.record("warm-up first, cool-down last"); return }
        #expect(last.allSatisfy { $0.textKey.hasPrefix("cooldown.") })
    }

    /// The evasions are counted; punches and the moves on trial are not. No kick, knee or teep anywhere.
    @Test func evasionsAreCountedAndNothingIsKicked() throws {
        let w = try Self.workout()
        #expect(Set(w.blocks.compactMap(\.exerciseId)) == ["slip", "duck", "bob_weave_left", "bob_weave_right", "squat", "pushup"])
        let keys = Set(w.blocks.flatMap(\.steps).map(\.textKey))
        #expect(!keys.contains { k in ["knee", "kick", "teep"].contains { k.contains($0) } } && !keys.contains("guided.shadow"))
    }

    /// Four rounds of three minutes, a call every 15 s, a minute's rest; no call twice in a row; the last round switches stance.
    @Test func roundsAreThreeMinutesWithAMinuteOfRest() throws {
        let rounds = try Self.workout().blocks.filter { $0.steps.contains { $0.textKey.hasPrefix("guided.combo_") } }
        #expect(rounds.count == 4 && rounds.allSatisfy(\.isGuidedSport))
        for r in rounds.map(\.steps) {
            let calls = r.dropLast()
            #expect(r.last?.textKey == GuidedStep.restKey && r.last?.durationSec == 60)
            #expect(calls.count == 12 && calls.allSatisfy { $0.isMove && $0.durationSec == 15 })
            #expect(zip(calls, calls.dropFirst()).allSatisfy { $0.textKey != $1.textKey })
        }
        #expect(rounds.last?.steps.first?.textKey == "guided.switch_stance")
    }

    /// AC-8.11: called combinations and shadowboxing are the sport; the core, the rope and the cool-down are not.
    @Test func onlyCombinationsAndShadowboxingAreTheSport() throws {
        let sport = try Self.workout().blocks.filter(\.isGuidedSport)
        #expect(sport.count == 5 && sport.last?.steps.first?.textKey == "guided.box_shadow")
        #expect(!Block.guided(steps: [GuidedStep(textKey: "warmup.shadow", durationSec: 60)]).isGuidedSport)
    }

    @Test func anUnknownSportIsRejected() throws {
        var j = try Repo.read(Repo.exercises.appendingPathComponent("workouts/evde_boks.json"))
        j["sport"] = "chess"
        #expect(throws: (any Error).self) { try Workout.parse(j) }
    }
}
