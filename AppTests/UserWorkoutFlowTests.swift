import Foundation
import SoloEngine
import SwiftData
import Testing
@testable import GymSpotSolo

/// specs/06 Bölüm 5, specs/12 H5–H8 (AC-6.16, AC-12.11): user workouts in the app.
@MainActor @Suite struct UserWorkoutFlowTests {
    let packs = ExerciseCatalog.load()

    @Test func picksKeepTheOrderTheyWereTickedAndTheLimit() {
        var p: [String] = []
        p = MovePicks.toggle(p, "squat", limit: 3)
        p = MovePicks.toggle(p, "plank", limit: 3)
        p = MovePicks.toggle(p, "slip", limit: 3)
        #expect(p == ["squat", "plank", "slip"])
        #expect(MovePicks.toggle(p, "pushup", limit: 3) == p)
        p = MovePicks.toggle(p, "plank", limit: 3)
        p = MovePicks.toggle(p, "pushup", limit: 3)
        #expect(p == ["squat", "slip", "pushup"])
    }

    @Test func theDraftAddsPicksInOrderWithTheirKinds() {
        let kinds = UserWorkoutLibrary.kinds(packs)
        #expect(kinds["slip"] == .technique && kinds["teep"] == .technique && kinds["plank"] == .hold && kinds["squat"] == .reps)
        let d = WorkoutDraft()
        d.add(["plank", "squat", "slip"], kinds: kinds)
        #expect(d.items.map(\.exerciseId) == ["plank", "squat", "slip"])
        #expect(d.items[0] == .defaults("plank", kind: .hold) && d.items[1].reps == 10)
        d.add(Array(repeating: "squat", count: 20), kinds: kinds)
        #expect(d.items.count == UserWorkoutLimits.moves.upperBound)
    }

    @Test func aSavedWorkoutStartsAsAWorkoutAndEditsBack() throws {
        let c = try SoloStore.container(inMemory: true)
        let d = WorkoutDraft()
        d.add(["squat", "plank"], kinds: UserWorkoutLibrary.kinds(packs))
        let r = try UserWorkoutLibrary.save(d, packs: packs, context: c.mainContext)
        #expect(r.name == String(localized: "builder.default_name \(1)"))
        let w = try #require(UserWorkoutLibrary.workout(r))
        #expect(w.id == "user_" + r.id.uuidString.lowercased())
        #expect(UserWorkoutLibrary.isStartable(w, packs: Set(packs.map(\.pack.id))))
        guard case .warmup(let steps) = w.blocks.first else { Issue.record("warm-up first"); return }
        #expect(steps == UserWorkoutLibrary.standardSteps().warmup && !steps.isEmpty)
        // editing keeps the record and its id
        let e = try #require(WorkoutDraft(editing: r))
        #expect(e.items == d.items)
        e.items[0].sets = 4
        e.name = "Sabah"
        try UserWorkoutLibrary.save(e, packs: packs, context: c.mainContext)
        #expect(try c.mainContext.fetchCount(FetchDescriptor<CustomWorkoutRecord>()) == 1)
        #expect(r.name == "Sabah" && UserWorkoutLibrary.workout(r).flatMap(UserWorkout.items)?.first?.sets == 4)
        // the second default name skips the first
        let d2 = WorkoutDraft()
        d2.add(["pushup"], kinds: UserWorkoutLibrary.kinds(packs))
        #expect(try UserWorkoutLibrary.save(d2, packs: packs, context: c.mainContext).name == String(localized: "builder.default_name \(2)"))
    }

    @Test func aWorkoutWithARemovedMoveCannotStart() throws {
        let d = WorkoutDraft()
        d.add(["squat"], kinds: UserWorkoutLibrary.kinds(packs))
        let c = try SoloStore.container(inMemory: true)
        let w = try #require(UserWorkoutLibrary.workout(try UserWorkoutLibrary.save(d, packs: packs, context: c.mainContext)))
        #expect(!UserWorkoutLibrary.isStartable(w, packs: Set(packs.map(\.pack.id)).subtracting(["squat"])))
    }

    @Test func historyNamesUserWorkouts() {
        let r = CustomWorkoutRecord(createdAt: Date(), name: "Sabah", source: "builder", workoutJSON: Data())
        let id = "user_" + r.id.uuidString.lowercased()
        #expect(WorkoutNames.name(id, custom: WorkoutNames.custom([r])) == "Sabah")
        #expect(WorkoutNames.name(id) == String(localized: "mine.deleted"))
    }

    /// AC-6.17 in the app: the bundled rules load and a low-impact workout uses the march.
    @Test func theWizardRunsOnTheBundledRules() throws {
        let url = try #require(Bundle.main.url(forResource: "wizard", withExtension: "json", subdirectory: "exercises/programs"))
        let config = try WizardConfig.parse(JSONValue.parse(contentsOf: url))
        let steps = UserWorkoutLibrary.standardSteps()
        let w = try WorkoutWizard.generate(WizardInput(heightCm: 170, weightKg: 95, level: .beginner, focus: .fullBody, minutes: 20),
                                           config: config, kinds: UserWorkoutLibrary.kinds(packs), excluded: ExerciseCatalog.trial,
                                           warmup: steps.warmup, cooldown: steps.cooldown, seed: 7, id: "user_w", name: "w")
        #expect(UserWorkoutLibrary.usesLowImpactWarmup(w))
        #expect(ExerciseCatalog.stepDemo(for: UserWorkout.marchStep) != nil)
        #expect(w.estimatedMinutes <= 20)
    }
}
