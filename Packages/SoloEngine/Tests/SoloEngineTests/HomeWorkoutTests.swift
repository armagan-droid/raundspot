import Foundation
import Testing
@testable import SoloEngine

/// specs/06 "Evde Muay Thai" (AC-6.19).
@Suite("Muay Thai at home (AC-6.19)") struct HomeWorkoutTests {
    static func workout() throws -> Workout {
        try Workout.parse(Repo.read(Repo.exercises.appendingPathComponent("workouts/evde_muay_thai.json")))
    }

    @Test func isAboutFortyMinutesFromWarmupToCooldown() throws {
        let w = try Self.workout()
        #expect((38...45).contains(w.estimatedMinutes) && w.estimatedMinutes == UserWorkout.estimatedMinutes(w.blocks))
        guard case .warmup = w.blocks.first, case .guided(let last)? = w.blocks.last else { Issue.record("warm-up first, cool-down last"); return }
        #expect(last.allSatisfy { $0.textKey.hasPrefix("cooldown.") } && w.blocks.last?.isGuidedMoves == false)
    }

    /// Punches and the moves on trial are never counted; the counted moves are the calibratable ones.
    @Test func onlyMeasurableMovesAreCounted() throws {
        let w = try Self.workout()
        #expect(Set(w.blocks.compactMap(\.exerciseId)) == ["check", "teep", "knee_strike", "squat", "pushup"])
    }

    /// A combination round is two minutes of calls, 15 s each, then a rest; no call twice in a row; the last round switches stance.
    @Test func combinationRoundsAreCalled() throws {
        let rounds = try Self.workout().blocks.filter { $0.steps.contains { $0.textKey.hasPrefix("guided.combo_") } }.map(\.steps)
        #expect(rounds.count == 4)
        for r in rounds {
            let calls = r.dropLast()
            #expect(r.last?.textKey == GuidedStep.restKey && calls.allSatisfy { $0.isMove && $0.durationSec == 15 })
            #expect(calls.reduce(0) { $0 + $1.durationSec } == 120)
            #expect(zip(calls, calls.dropFirst()).allSatisfy { $0.textKey != $1.textKey })
        }
        #expect(rounds.last?.first?.textKey == "guided.switch_stance")
    }

    /// The engine speaks every call and records nothing for a guided block.
    @Test func aGuidedMoveBlockSpeaksItsStepsAndCountsNothing() throws {
        let block = try #require(try Self.workout().blocks.first(where: \.isGuidedMoves))
        #expect(!block.usesCamera && block.exerciseId == nil)
        #expect(block.steps.contains(where: \.isMove) && block.steps.contains { !$0.isMove })
    }
}
