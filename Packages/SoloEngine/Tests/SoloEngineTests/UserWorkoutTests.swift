import Foundation
import Testing
@testable import SoloEngine

// AC-6.16 and AC-6.17 (specs/06 Bölüm 5): user workouts and the BMI wizard.

enum WizardFixtures {
    static let technique: Set<String> = ["slip", "slip_left", "slip_right", "duck", "bob_weave_left", "bob_weave_right", "lean_back",
                                         "teep", "knee_strike", "check"]
    static let trial: Set<String> = ["glute_bridge", "donkey_kick", "crunch", "situp", "leg_raise", "mountain_climber", "burpee", "superman"]

    /// Every project template's kind, as the app derives it.
    static let kinds: [String: UserWorkoutItem.Kind] = {
        var out: [String: UserWorkoutItem.Kind] = [:]
        for url in Repo.jsonFiles(in: Repo.exercises) {
            guard let pack = try? RulePackLoader.load(Repo.read(url)).get() else { continue }
            let id = url.deletingPathExtension().lastPathComponent
            out[id] = UserWorkout.kind(isTechnique: technique.contains(id), isHold: pack.isHold)
        }
        return out
    }()

    static let equipment: [String: Equipment.Kind] = {
        var out: [String: Equipment.Kind] = [:]
        for url in Repo.jsonFiles(in: Repo.exercises) {
            if let k = (try? RulePackLoader.load(Repo.read(url)).get())?.pack.equipment?.kind { out[url.deletingPathExtension().lastPathComponent] = k }
        }
        return out
    }()

    static let kondisyon: Workout = try! Workout.parse(Repo.read(Repo.exercises.appendingPathComponent("workouts/kondisyon.json")))
    static var warmup: [GuidedStep] { if case .warmup(let s) = kondisyon.blocks.first! { s } else { [] } }
    static var cooldown: [GuidedStep] { if case .guided(let s) = kondisyon.blocks.last! { s } else { [] } }
    static let config: WizardConfig = try! WizardConfig.parse(Repo.read(Repo.exercises.appendingPathComponent("programs/wizard.json")))
}

private typealias F = WizardFixtures

@Suite("AC-6.16: user workouts") struct UserWorkoutTests {
    func build(_ items: [UserWorkoutItem], name: String = "Benim", lowImpact: Bool = false) throws -> Workout {
        try UserWorkout.build(id: "user_1", name: name, items: items, warmup: F.warmup, cooldown: F.cooldown, lowImpact: lowImpact, kinds: F.kinds)
    }

    @Test func eachMoveGetsTheBlockOfItsKindBetweenWarmupAndCooldown() throws {
        #expect(F.kinds["slip"] == .technique && F.kinds["plank"] == .hold && F.kinds["squat"] == .reps)
        let w = try build([.defaults("slip", kind: .technique), .defaults("plank", kind: .hold), .defaults("squat", kind: .reps)])
        #expect(w.blocks.count == 5)
        guard case .warmup = w.blocks[0], case .guided = w.blocks[4] else { Issue.record("warm-up and cool-down"); return }
        #expect(w.blocks[1] == .technique(exerciseId: "slip", sets: 2, reps: 10, restSec: 30, mode: .lenient))
        #expect(w.blocks[2] == .conditioning(exerciseId: "plank", sets: 2, reps: nil, durationSec: 30, restSec: 30, mode: .lenient))
        #expect(w.blocks[3] == .conditioning(exerciseId: "squat", sets: 2, reps: 10, durationSec: nil, restSec: 30, mode: .lenient))
        #expect(w.usesCamera)
    }

    @Test func aSavedWorkoutReadsBackTheSame() throws {
        let w = try build([.defaults("pushup", kind: .reps), .defaults("wall_sit", kind: .hold)], name: "  Sabah  ")
        #expect(w.name.tr == "Sabah")
        let text = try w.json().serialized()
        let back = try Workout.parse(JSONValue.parse(text))
        #expect(back == w)
        #expect(UserWorkout.items(of: back) == [.defaults("pushup", kind: .reps), .defaults("wall_sit", kind: .hold)])
    }

    @Test func outOfRangeValuesAndTooManyMovesAreRejected() {
        func codes(_ items: [UserWorkoutItem], name: String = "a") -> [UserWorkoutIssue.Code] {
            UserWorkout.issues(name: name, items: items, kinds: F.kinds).map(\.code)
        }
        let ok = UserWorkoutItem.defaults("squat", kind: .reps)
        #expect(codes([ok]).isEmpty)
        #expect(codes([]) == [.moveCount])
        #expect(codes(Array(repeating: ok, count: 13)) == [.moveCount])
        #expect(codes(Array(repeating: ok, count: 12)).isEmpty)
        #expect(codes([ok], name: "   ") == [.name])
        #expect(codes([ok], name: String(repeating: "x", count: 41)) == [.name])
        var b = ok; b.sets = 6
        #expect(codes([b]) == [.sets])
        b = ok; b.reps = 2
        #expect(codes([b]) == [.reps])
        b = ok; b.restSec = 20
        #expect(codes([b]) == [.restSec])
        var h = UserWorkoutItem.defaults("plank", kind: .hold); h.holdSec = 125
        #expect(codes([h]) == [.holdSec])
        h.holdSec = 12
        #expect(codes([h]) == [.holdSec])
        #expect(codes([.defaults("plank", kind: .reps)]).contains(.kind))
        #expect(codes([.defaults("gone", kind: .reps)]) == [.unknownExercise])
    }

    @Test func aWorkoutWithARemovedTemplateDoesNotBuild() {
        var kinds = F.kinds
        kinds["squat"] = nil
        #expect(throws: UserWorkoutIssue(code: .unknownExercise, index: 0)) {
            try UserWorkout.build(id: "u", name: "a", items: [.defaults("squat", kind: .reps)], warmup: F.warmup, cooldown: F.cooldown, kinds: kinds)
        }
    }

    @Test func lowImpactSwapsTheJumpStepForMarching() throws {
        #expect(F.warmup.contains { $0.textKey == UserWorkout.jumpStep })
        let w = try build([.defaults("squat", kind: .reps)], lowImpact: true)
        guard case .warmup(let s) = w.blocks[0] else { Issue.record("warm-up"); return }
        #expect(!s.contains { $0.textKey == UserWorkout.jumpStep } && s.contains { $0.textKey == UserWorkout.marchStep })
        #expect(s.count == F.warmup.count)
    }

    @Test func theEstimateCountsStepsWorkAndRest() throws {
        // kondisyon steps: 180 + 120 s; 2 × (10 × 3 s) + 30 s rest = 90 s → 390 s → 7 min
        let w = try build([.defaults("squat", kind: .reps)])
        #expect(w.estimatedMinutes == 7)
    }
}

@Suite("AC-6.17: BMI wizard") struct WorkoutWizardTests {
    func gen(_ input: WizardInput, seed: UInt64 = 1) throws -> Workout {
        try WorkoutWizard.generate(input, config: F.config, kinds: F.kinds, excluded: F.trial, equipment: F.equipment, warmup: F.warmup, cooldown: F.cooldown,
                                   seed: seed, id: "user_w", name: "Sihirbaz")
    }
    func input(_ h: Double = 175, _ w: Double = 70, level: WizardLevel = .intermediate, focus: WizardFocus = .fullBody, minutes: Int = 30) -> WizardInput {
        WizardInput(heightCm: h, weightKg: w, level: level, focus: focus, minutes: minutes)
    }
    func moves(_ w: Workout) -> [UserWorkoutItem] { UserWorkout.items(of: w) ?? [] }

    @Test func bmiAndItsBands() {
        #expect(WorkoutWizard.bmi(heightCm: 180, weightKg: 81) == 25.0)
        #expect(WorkoutWizard.bmi(heightCm: 170, weightKg: 65) == 22.5)
        #expect(WorkoutWizard.impact(bmi: 24.9) == .normal)
        #expect(WorkoutWizard.impact(bmi: 25.0) == .moderate)
        #expect(WorkoutWizard.impact(bmi: 29.9) == .moderate)
        #expect(WorkoutWizard.impact(bmi: 30.0) == .low)
        #expect(input(175, 70).isValid && !input(110, 70).isValid && !input(175, 260).isValid && !input(minutes: 25).isValid)
    }

    @Test func theImpactRuleLeavesOutJumpsAndFloorTransfers() throws {
        for seed in UInt64(0)..<40 {
            for focus in WizardFocus.allCases {
                let moderate = moves(try gen(input(180, 85, focus: focus), seed: seed)).map(\.exerciseId)  // 26.2
                #expect(!moderate.contains { F.config.impact[$0]?.contains("high") == true }, "\(moderate)")
                let low = moves(try gen(input(170, 95, focus: focus), seed: seed)).map(\.exerciseId)  // 32.9
                #expect(!low.contains { F.config.impact[$0] != nil }, "\(low)")
                for id in moderate + low { #expect(!F.trial.contains(id)) }
            }
        }
    }

    @Test func normalBMIMayPickJumps() throws {
        let ids = Set((UInt64(0)..<40).flatMap { try! moves(gen(input(focus: .cardio), seed: $0)).map(\.exerciseId) })
        #expect(ids.contains { F.config.impact[$0]?.contains("high") == true })
        #expect(ids.isDisjoint(with: F.trial))
    }

    @Test func lowImpactScalesVolumeAndWarmup() throws {
        let w = try gen(input(170, 95, level: .intermediate, minutes: 30))
        for m in moves(w) {
            if m.kind == .hold { #expect(m.holdSec == 20) } else { #expect(m.reps == 7) }  // 30 × 0.75 → 20 (5 s step), 10 × 0.75 → 7
            #expect(m.restSec == 45)  // 30 × 1.5
        }
        guard case .warmup(let s) = w.blocks[0] else { Issue.record("warm-up"); return }
        #expect(s.contains { $0.textKey == UserWorkout.marchStep })
        let b = moves(try gen(input(170, 95, level: .beginner, minutes: 30)))
        for m in b where m.kind == .reps { #expect(m.reps == 6) }  // 8 × 0.75
    }

    @Test func theLevelTableSetsTheVolume() throws {
        for m in moves(try gen(input(level: .advanced, minutes: 30))) {
            #expect(m.reps == (m.kind == .hold ? nil : 12) && m.holdSec == (m.kind == .hold ? 45 : nil) && m.restSec == 15)
        }
    }

    @Test func moveCountFollowsTheMinutesAndTheWorkoutFits() throws {
        for seed in UInt64(0)..<20 {
            for minutes in WizardInput.durations {
                for level in WizardLevel.allCases {
                    for focus in WizardFocus.allCases {
                        let w = try gen(input(level: level, focus: focus, minutes: minutes), seed: seed)
                        #expect(w.estimatedMinutes <= minutes, "\(minutes) \(level) \(focus): \(w.estimatedMinutes)")
                        let n = moves(w).count
                        #expect(n >= 2 && n <= F.config.moves[minutes]!)
                        #expect(Set(moves(w).map(\.exerciseId)).count == n)
                    }
                }
            }
        }
        // the beginner full-body 30 min workout has room for all seven moves
        #expect(moves(try gen(input(level: .beginner, minutes: 30))).count == 7)
    }

    @Test func fittingTakesSetsFromTheLastMoveFirst() throws {
        let w = moves(try gen(input(level: .advanced, minutes: 15)))
        let sets = w.map(\.sets)
        #expect(sets.last! <= sets.first!, "\(sets)")
    }

    @Test func theSameSeedGivesTheSameWorkout() throws {
        let a = try gen(input(), seed: 42), b = try gen(input(), seed: 42)
        #expect(a == b)
        let others = (UInt64(0)..<10).map { try! gen(input(), seed: $0) }
        #expect(Set(others.map { moves($0).map(\.exerciseId) }).count > 1)
    }

    @Test func theFocusDecidesThePools() throws {
        let lower = moves(try gen(input(focus: .lower, minutes: 15)))
        #expect(F.config.pools["legs"]!.contains(lower[0].exerciseId) && F.config.pools["legs"]!.contains(lower[1].exerciseId))
        let upper = moves(try gen(input(focus: .upperCore, minutes: 15)))
        #expect(F.config.pools["push"]!.contains(upper[0].exerciseId) && F.config.pools["core"]!.contains(upper[1].exerciseId))
    }

    /// AC-6.18
    @Test func onlyOwnedEquipmentIsPicked() throws {
        let sets: [Set<Equipment.Kind>] = [[], [.dumbbell], [.band], [.dumbbell, .band]]
        for owned in sets {
            for seed in UInt64(0)..<30 {
                for focus in WizardFocus.allCases {
                    var i = input(focus: focus)
                    i.equipment = owned
                    let ids = moves(try gen(i, seed: seed)).map(\.exerciseId)
                    #expect(ids.allSatisfy { F.equipment[$0].map(owned.contains) ?? true }, "\(owned) \(ids)")
                    if !owned.isEmpty, focus != .cardio { #expect(ids.contains { F.equipment[$0] != nil }, "\(ids)") }
                    if !owned.isEmpty, focus == .upperCore { #expect(ids.contains { F.config.pools["pull"]!.contains($0) }, "\(ids)") }
                }
            }
        }
    }

    /// AC-6.18: without equipment the new moves change nothing.
    @Test func withoutEquipmentTheResultIsTheOldOne() throws {
        var old = F.config
        for (k, v) in old.pools { old.pools[k] = v.filter { F.equipment[$0] == nil } }
        for seed in UInt64(0)..<20 {
            let a = try gen(input(), seed: seed)
            let b = try WorkoutWizard.generate(input(), config: old, kinds: F.kinds, excluded: F.trial, warmup: F.warmup, cooldown: F.cooldown,
                                               seed: seed, id: "user_w", name: "Sihirbaz")
            #expect(a == b)
        }
    }
}
