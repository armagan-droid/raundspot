import Foundation
import Testing
@testable import SoloEngine
import SoloEngineTesting

// specs/04 `hold` type (T8.4): schema (AC-4.17), `HoldTracker`, and the hold templates (AC-4.18).

private func template(_ id: String) throws -> JSONValue { try Repo.read(Repo.exercises.appendingPathComponent("\(id).json")) }

@Suite("AC-4.17: hold schema") struct HoldSchemaTests {
    @Test func aHoldTemplateLoadsWithItsCondition() throws {
        let loaded = try RulePackLoader.load(template("plank"), capabilities: .vision19TwoD).get()
        #expect(loaded.isHold && loaded.pack.rep == nil && loaded.holdCondition != nil)
        #expect(loaded.pack.hold == HoldDefinition(condition: "hip_line > 150 and tilt > 55", enterMs: 1000, graceMs: 500, targetMs: 30000))
        #expect(loaded.faults.allSatisfy { $0.position == .duringHold && $0.fault.holdMs == 600 })
    }

    @Test func holdAndRepAreExclusive() throws {
        var p = try template("plank")
        p["rep"] = try Repo.squat()["rep"]
        #expect(hasIssue(p, "rep", "no rep"))
        p = try template("plank")
        p["hold"] = nil
        #expect(hasIssue(p, "hold"))
        var s = try Repo.squat()
        s["hold"] = ["condition": "knee_angle > 1", "enterMs": 1000, "graceMs": 500, "targetMs": 30000]
        #expect(hasIssue(s, "hold", "only hold"))
    }

    @Test func holdFaultsAreMinorDuringHoldChecksThatDoNotAffectValidity() throws {
        func with(_ change: (inout JSONValue) -> Void) throws -> JSONValue {
            var p = try template("plank")
            change(&p["faults"]![0]!)
            return p
        }
        #expect(hasIssue(try with { $0["check"] = "during_rep: hip_offset < -0.06" }, "faults.0.check", "during_hold"))
        #expect(hasIssue(try with { $0["severity"] = "major" }, "faults.0.severity"))
        #expect(hasIssue(try with { $0["affectsValidity"] = true }, "faults.0.affectsValidity"))
        #expect(hasIssue(try with { $0["minConsecutiveReps"] = 2 }, "faults.0.minConsecutiveReps"))
        // a reps template may not use during_hold
        var s = try Repo.squat()
        s["faults"]![0]!["check"] = "during_hold: knee_angle < 100"
        #expect(hasIssue(s, "faults.0.check", "only allowed in hold"))
    }

    @Test func holdTimesAreBounded() throws {
        for (key, value) in [("enterMs", 5001), ("graceMs", 3001), ("targetMs", 4999), ("targetMs", 600_001)] {
            var p = try template("plank")
            p["hold"]![key] = .number(Double(value))
            #expect(hasIssue(p, "hold.\(key)"), "\(key) \(value)")
        }
    }

    @Test func theConditionIsAnExpressionOverDefinedMetrics() throws {
        var p = try template("plank")
        p["hold"]!["condition"] = "nope > 1"
        #expect(RulePackLoader.load(p).failureIssues.contains { $0.path == "hold.condition" })
        p["hold"]!["condition"] = "hip_line > 150 for 100ms"
        #expect(RulePackLoader.load(p).failureIssues.contains { $0.path == "hold.condition" })
    }

    /// The source golden's message for an unknown position still lists only the source's three.
    @Test func theSourceCheckMessageIsUnchanged() {
        #expect(throws: ExpressionError.self) { try ExpressionParser.parseCheck("before: x > 1") }
        do { _ = try ExpressionParser.parseCheck("before: x > 1") } catch {
            #expect(error.description.contains("at_turn, at_start, during_rep") && !error.description.contains("during_hold"))
        }
    }
}

private extension Result where Failure == RulePackIssues {
    var failureIssues: [SchemaIssue] { if case .failure(let e) = self { e.issues } else { [] } }
}

@Suite("HoldTracker") struct HoldTrackerTests {
    let def = HoldDefinition(condition: "x", enterMs: 1000, graceMs: 500, targetMs: 30000)

    /// Feeds `holds` per 100 ms frame from t = 0; returns the transitions with their times.
    func run(_ pattern: [Bool]) -> [(Double, HoldTransition)] {
        var h = HoldTracker(def)
        var out: [(Double, HoldTransition)] = []
        for (i, v) in pattern.enumerated() { if let tr = h.push(Double(i) * 100, holds: v) { out.append((Double(i) * 100, tr)) } }
        return out
    }

    @Test func startsAfterEnterMsAndEndsAfterGraceMs() {
        let tr = run(Array(repeating: true, count: 31) + Array(repeating: false, count: 6))
        #expect(tr.count == 2)
        #expect(tr[0].0 == 1000 && tr[0].1 == .started)
        // broke at 3100, ended at 3600: held from 1000 to 3100
        #expect(tr[1].0 == 3600 && tr[1].1 == .ended(heldMs: 2100))
    }

    @Test func aShortEntryDoesNotStart() {
        #expect(run(Array(repeating: true, count: 9) + [false] + Array(repeating: true, count: 9)).isEmpty)
    }

    @Test func aBreakShorterThanGraceDoesNotEndTheHold() {
        let tr = run(Array(repeating: true, count: 20) + Array(repeating: false, count: 4) + Array(repeating: true, count: 20)
                     + Array(repeating: false, count: 6))
        #expect(tr.map(\.1) == [.started, .ended(heldMs: 3400)])
    }

    @Test func heldTimeAndReset() {
        var h = HoldTracker(def)
        for i in 0...25 { _ = h.push(Double(i) * 100, holds: true) }
        #expect(h.state == .holding && h.heldMs(at: 2500) == 1500)
        h.reset()
        #expect(h.state == .out && h.heldMs(at: 2600) == nil)
        #expect(h.push(2600, holds: true) == nil && h.state == .entering)
    }
}

// MARK: - Templates (AC-4.18)

private let holdIds = ["plank", "side_plank", "wall_sit", "single_leg_balance", "guard_hold", "superman"]
private let views: [String: CameraView] = ["plank": .side, "side_plank": .front, "wall_sit": .side, "single_leg_balance": .front,
                                           "guard_hold": .front, "superman": .side]

private struct HoldRun {
    var events: [EngineEvent]
    var holds: [(heldMs: Int, faults: [String])] {
        events.compactMap { if case .holdEnded(let h, let f) = $0 { (h, f) } else { nil } }
    }
    var started: Int { events.filter { $0 == .holdStarted }.count }
    var cues: [String] { events.compactMap { if case .faultDetected(let id) = $0 { id } else { nil } } }
}

private func run<P: SyntheticPose>(_ id: String, _ start: P, _ path: [(P, Double)], seed: Int = 3) throws -> HoldRun {
    let loaded = try RulePackLoader.load(template(id), capabilities: .vision19TwoD).get()
    let view = views[id]!
    let seq = toVision19(pathSequence(exerciseId: id, view: view, start: start, path, seed: seed), world: false)
    let near: PersonSide = view == .side ? chooseNearSide(seq.frames) : .left
    let engine = ExerciseEngine(loaded, setup: ExerciseSetup(view: View(view), nearSide: near))
    return HoldRun(events: playSequence(seq) { engine.push($0) }.map(\.event))
}

/// Rest, into the pose, hold `ms`, out, rest: one hold of about `ms` (the move in and out half counts, less `enterMs`).
private func holdOnce<P: SyntheticPose>(_ id: String, rest: P, pose: P, ms: Double = 4000, seed: Int) throws -> HoldRun {
    try run(id, rest, [(rest, 1000), (pose, 600), (pose, ms), (rest, 600), (rest, 1500)], seed: seed)
}

@Suite("AC-4.18: hold templates") struct HoldTemplateTests {
    @Test(arguments: holdIds) func loadsInItsViewOnVision2D(_ id: String) throws {
        let loaded = try RulePackLoader.load(template(id), capabilities: .vision19TwoD).get()
        #expect(loaded.isHold && loaded.pack.camera.views == [views[id]!] && loaded.pack.status == .draft)
        #expect(loaded.pack.readyPose == loaded.pack.hold!.condition + " for 800ms")
    }

    /// One hold, timed within the move in and out, no faults.
    private func timed<P: SyntheticPose>(_ id: String, rest: P, pose: P, seed: Int) throws {
        let r = try holdOnce(id, rest: rest, pose: pose, seed: seed)
        #expect(r.started == 1 && r.holds.count == 1, "\(id): \(r.events)")
        if let h = r.holds.first {
            // 4000 ms held, the 600 ms moves add up to about one on top, enterMs (1000) off
            #expect(h.heldMs > 2700 && h.heldMs < 4300, "\(id): \(h.heldMs)")
            #expect(h.faults.isEmpty && r.cues.isEmpty, "\(id): \(h.faults) \(r.cues)")
        }
    }

    @Test(arguments: [3, 8]) func plank(_ seed: Int) throws {
        try timed("plank", rest: PlankParams.floor, pose: PlankParams(), seed: seed)
        // sagging and raised hips: still a hold, with the cue and the fault
        let sag = try holdOnce("plank", rest: PlankParams.floor, pose: PlankParams(hip: -0.12), seed: seed)
        #expect(sag.holds.count == 1 && sag.holds.first?.faults == ["hip_sag"] && sag.cues == ["hip_sag"], "\(sag.events)")
        let high = try holdOnce("plank", rest: PlankParams.floor, pose: PlankParams(hip: 0.12), seed: seed)
        #expect(high.holds.count == 1 && high.holds.first?.faults == ["hip_high"], "\(high.events)")
        // standing straight is not a plank
        let stand = SquatParams(kneeAngle: 178)
        #expect(try run("plank", stand, [(stand, 4000)], seed: seed).started == 0)
    }

    @Test(arguments: [3, 8]) func sidePlank(_ seed: Int) throws {
        try timed("side_plank", rest: SidePlankParams.floor, pose: SidePlankParams(), seed: seed)
        let drop = try holdOnce("side_plank", rest: SidePlankParams.floor, pose: SidePlankParams(sag: 0.2), seed: seed)
        #expect(drop.holds.count == 1 && drop.holds.first?.faults == ["hip_drop"], "\(drop.events)")
        let stand = OneLegParams()
        #expect(try run("side_plank", stand, [(stand, 4000)], seed: seed).started == 0)
    }

    @Test(arguments: [3, 8]) func wallSit(_ seed: Int) throws {
        try timed("wall_sit", rest: SquatParams.wallSit(178), pose: SquatParams.wallSit(90), seed: seed)
        let high = try holdOnce("wall_sit", rest: SquatParams.wallSit(178), pose: SquatParams.wallSit(110), seed: seed)
        #expect(high.holds.count == 1 && high.holds.first?.faults == ["too_high"], "\(high.events)")
    }

    @Test(arguments: [3, 8]) func singleLegBalanceCountsEitherFoot(_ seed: Int) throws {
        try timed("single_leg_balance", rest: OneLegParams(), pose: OneLegParams.balance(.left), seed: seed)
        try timed("single_leg_balance", rest: OneLegParams(), pose: OneLegParams.balance(.right), seed: seed)
    }

    @Test(arguments: [3, 8]) func guardHold(_ seed: Int) throws {
        try timed("guard_hold", rest: GuardParams(up: 0), pose: GuardParams(), seed: seed)
        // hands half down is not a guard
        #expect(try holdOnce("guard_hold", rest: GuardParams(up: 0), pose: GuardParams(up: 0.5), seed: seed).started == 0)
    }

    @Test(arguments: [3, 8]) func superman(_ seed: Int) throws {
        try timed("superman", rest: SupermanParams(), pose: SupermanParams(lift: 1), seed: seed)
        #expect(try holdOnce("superman", rest: SupermanParams(), pose: SupermanParams(lift: 0.2), seed: seed).started == 0)
        let stand = SquatParams(kneeAngle: 178)
        #expect(try run("superman", stand, [(stand, 4000)], seed: seed).started == 0)
    }

    /// A short dip (under graceMs) keeps the hold; a long one splits it.
    @Test func graceKeepsAShortBreakAndALongOneSplits() throws {
        let up = GuardParams(), down = GuardParams(up: 0)
        let short = try run("guard_hold", down, [(down, 1000), (up, 500), (up, 3000), (down, 150), (up, 150), (up, 3000), (down, 500), (down, 1500)])
        #expect(short.started == 1 && short.holds.count == 1, "\(short.events)")
        let long = try run("guard_hold", down, [(down, 1000), (up, 500), (up, 3000), (down, 500), (down, 1500), (up, 500), (up, 3000),
                                                (down, 500), (down, 1500)])
        #expect(long.started == 2 && long.holds.count == 2, "\(long.events)")
    }

    /// The fault is cued again once it has cleared and its cooldown has passed.
    @Test func aClearedFaultIsCuedAgainAfterItsCooldown() throws {
        let flat = PlankParams(), sag = PlankParams(hip: -0.12)
        let r = try run("plank", PlankParams.floor, [(PlankParams.floor, 1000), (flat, 600), (flat, 1500), (sag, 400), (sag, 2000),
                                                      (flat, 400), (flat, 3500), (sag, 400), (sag, 2000), (PlankParams.floor, 600),
                                                      (PlankParams.floor, 1500)])
        #expect(r.cues == ["hip_sag", "hip_sag"], "\(r.events)")
        #expect(r.holds.count == 1 && r.holds.first?.faults == ["hip_sag"])
    }

    /// reset() (a new set) ends the hold silently; it starts again after enterMs.
    @Test func resetEndsTheHoldSilently() throws {
        let loaded = try RulePackLoader.load(template("guard_hold"), capabilities: .vision19TwoD).get()
        let up = GuardParams()
        let seq = toVision19(pathSequence(exerciseId: "guard_hold", view: .front, start: up, [(up, 6000)]), world: false)
        let engine = ExerciseEngine(loaded, setup: ExerciseSetup(view: .front, nearSide: .left))
        var ev: [TimedEvent] = []
        for f in seq.frames {
            if f.t >= 3000, ev.contains(where: { $0.event == .holdStarted }), engine.holdState == .holding, !ev.contains(where: { $0.t >= 3000 }) {
                engine.reset()
                #expect(engine.holdState == .out && engine.heldMs == nil)
            }
            ev += engine.push(f)
        }
        let starts = ev.filter { $0.event == .holdStarted }.map(\.t)
        #expect(starts.count == 2 && !ev.contains { if case .holdEnded = $0.event { true } else { false } }, "\(ev)")
        if starts.count == 2 { #expect(starts[1] - 3000 >= 1000 && starts[1] - 3000 < 1100) }
    }
}
