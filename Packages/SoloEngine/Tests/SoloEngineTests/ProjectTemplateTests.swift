import Foundation
import Testing
@testable import SoloEngine
import SoloEngineTesting

// This project's templates under `exercises/` (specs/04 "Şablon seti", T2.8):
// they run on Vision 2D only (H2), follow the drawing rules, and behave as
// specified on synthetic `vision19` sequences without world landmarks.

private let projectIds = ["slip_left", "slip_right", "slip", "duck", "bob_weave_left", "bob_weave_right", "lean_back",
                          "squat", "pushup", "reverse_lunge", "jumping_jack",
                          // specs/04 "Temel vücut ağırlığı hareketleri" (T8.21)
                          "jump_squat", "forward_lunge", "side_lunge", "knee_pushup", "pike_pushup", "chair_dips", "skater", "butt_kick",
                          // specs/04 "Ek hareketler" (T8.26)
                          "teep", "knee_strike", "check", "sumo_squat", "curtsy_lunge", "split_squat", "good_morning", "glute_bridge",
                          "donkey_kick", "incline_pushup", "decline_pushup", "crunch", "situp", "leg_raise", "mountain_climber",
                          "knee_drive", "tuck_jump", "burpee",
                          // specs/04 "Tutuş hareketleri" (T8.4)
                          "plank", "side_plank", "wall_sit", "single_leg_balance", "guard_hold", "superman",
                          // specs/04 "Ekipmanlı hareketler" (T8.37)
                          "db_shoulder_press", "db_curl", "db_row", "goblet_squat", "db_rdl",
                          "band_row", "band_chest_press", "band_lateral_raise", "band_squat", "band_pulldown"]

private func projectJSON(_ id: String) throws -> JSONValue {
    try Repo.read(Repo.exercises.appendingPathComponent("\(id).json"))
}

private let project: [String: LoadedRulePack] = Dictionary(uniqueKeysWithValues: projectIds.map {
    ($0, try! RulePackLoader.load(projectJSON($0), capabilities: .vision19TwoD).get())
})

/// The sequence as the app sees it under H2: Vision joints, no world.
private func vision(_ seq: LandmarkSequence) -> LandmarkSequence { toVision19(seq, world: false) }

private func run(_ loaded: LoadedRulePack, _ seq: LandmarkSequence, view: View? = nil) -> [EngineEvent] {
    let v = view ?? View(loaded.pack.camera.views[0])
    let near = v == .side ? chooseNearSide(seq.frames) : .left
    let engine = ExerciseEngine(loaded, setup: ExerciseSetup(view: v, nearSide: near))
    return playSequence(seq) { engine.push($0) }.map(\.event)
}

private func run(_ id: String, _ seq: LandmarkSequence) -> [EngineEvent] { run(project[id]!, vision(seq)) }

private struct Completed: Equatable, CustomStringConvertible {
    var outcome: RepOutcome
    var faults: [String]
    var description: String { "\(outcome.rawValue)\(faults.isEmpty ? "" : " \(faults)")" }
}

private func completed(_ ev: [EngineEvent]) -> [Completed] {
    ev.compactMap { if case .repCompleted(let o, let f, _) = $0 { Completed(outcome: o, faults: f) } else { nil } }
}

private func outcomes(_ ev: [EngineEvent]) -> [RepOutcome] { completed(ev).map(\.outcome) }

private func cues(_ ev: [EngineEvent]) -> [String] {
    ev.compactMap { if case .faultDetected(let id) = $0 { id } else { nil } }
}

private func evade(_ p: EvaderParams, _ ms: Double = 900) -> SyntheticRep<EvaderParams> { SyntheticRep(p, durationMs: ms) }
private let deepDuck = EvaderParams(kneeAngle: 110, torsoLean: 25)

@Suite("Project templates — packs (specs/04)") struct ProjectPackTests {
    /// The app bundle gets exactly `exercises/*.json` and `exercises/demos/*.json` (specs/02, 04): the build
    /// script copies the files named in `scripts/xcode/exercises.xcfilelist`.
    @Test func theAppBuildListNamesEveryTemplate() throws {
        let list = try String(contentsOf: Repo.root.appendingPathComponent("scripts/xcode/exercises.xcfilelist"), encoding: .utf8)
        let listed = list.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        func json(_ dir: String) throws -> [String] {
            try FileManager.default.contentsOfDirectory(atPath: Repo.root.appendingPathComponent(dir).path)
                .filter { $0.hasSuffix(".json") }.map { "$(SRCROOT)/\(dir)/\($0)" }
        }
        #expect(listed.sorted() == (try json("exercises") + json("exercises/demos") + json("exercises/demos/steps") + json("exercises/workouts") + json("exercises/reflex") + json("exercises/energy") + json("exercises/programs")).sorted())
        let out = try String(contentsOf: Repo.root.appendingPathComponent("scripts/xcode/exercises-out.xcfilelist"), encoding: .utf8)
            .split(separator: "\n").map { String($0) }.filter { !$0.isEmpty }
        #expect(out.sorted() == listed.map {
            $0.replacingOccurrences(of: "$(SRCROOT)/exercises/", with: "$(TARGET_BUILD_DIR)/$(UNLOCALIZED_RESOURCES_FOLDER_PATH)/exercises/")
        }.sorted(), "the output list names the same files in the bundle")
    }

    @Test func everyTemplateRunsOnVision2DOnly() throws {
        let files = Repo.jsonFiles(in: Repo.exercises).map { $0.deletingPathExtension().lastPathComponent }
        #expect(files.sorted() == projectIds.sorted(), "templates not covered by these tests")
        for id in projectIds {
            #expect(throws: Never.self, "\(id)") { try RulePackLoader.load(projectJSON(id), capabilities: .vision19TwoD).get() }
        }
    }

    @Test func draftsWithHowToAndDerivedOrigin() {
        let derived = ["slip_left", "slip_right", "slip", "duck", "squat", "pushup", "teep", "knee_strike"]
        for id in projectIds {
            let p = project[id]!.pack
            #expect(p.status == .draft, "\(id)")
            #expect(p.howTo.map { !$0.tr.isEmpty && !$0.en.isEmpty } == true, "\(id)")
            #expect(p.camera.minVisibility == 0.5, "\(id)")
            if derived.contains(id) {
                #expect(p.derivedFrom == DerivedFrom(id: id, version: 1, commit: "c2fe3fd"), "\(id)")
                // the slips gained `too_wide` (specs/04, 2026-12-05)
                #expect(p.version == (id.hasPrefix("slip") ? 3 : 2), "\(id)")
            } else {
                // bob & weave: `never_in_rep` (specs/04, 2026-12-22)
                #expect(p.derivedFrom == nil && p.version == (id.hasPrefix("bob_weave") ? 2 : 1), "\(id)")
            }
        }
    }

    @Test func viewsFollowTheTemplateTable() {
        for id in projectIds {
            let side = ["lean_back", "squat", "pushup", "reverse_lunge",
                        "jump_squat", "forward_lunge", "knee_pushup", "pike_pushup", "chair_dips",
                        "teep", "knee_strike", "split_squat", "good_morning", "glute_bridge", "donkey_kick", "incline_pushup", "decline_pushup",
                        "crunch", "situp", "leg_raise", "mountain_climber", "burpee", "plank", "wall_sit", "superman",
                        "db_curl", "db_row", "goblet_squat", "db_rdl", "band_row", "band_chest_press", "band_squat"].contains(id)
            #expect(project[id]!.pack.camera.views == [side ? .side : .front], "\(id)")
        }
    }

    /// ref 04 / specs/04: the drawn threshold is the counting threshold.
    @Test func headTargetsMatchTheCountingThreshold() throws {
        for id in ["slip_left", "slip_right", "slip", "duck", "bob_weave_left", "bob_weave_right", "lean_back"] {
            let p = project[id]!.pack
            let ht = try #require(p.overlay?.headTarget, "\(id)")
            let drawn = id.hasPrefix("bob_weave") || id == "duck" ? ht.height : id == "lean_back" ? ht.back : ht.lateral
            #expect(drawn == p.rep!.target.enter, "\(id)")
        }
        #expect(project["bob_weave_left"]!.pack.overlay?.headTarget?.sides == [.left])
        #expect(project["bob_weave_right"]!.pack.overlay?.headTarget?.sides == [.right])
        #expect(project["bob_weave_left"]!.pack.overlay?.headTarget?.lateral == 0.15)  // the no_weave threshold
        #expect(project["slip_left"]!.pack.overlay?.headTarget?.sides == [.left])
        #expect(project["slip_right"]!.pack.overlay?.headTarget?.sides == [.right])
    }

    /// AC-4.13: slipping much wider than needed is cued after two such slips; the slips still count.
    @Test(arguments: [("slip_left", 1.0), ("slip_right", -1.0), ("slip", 1.0)])
    func slippingTooWideIsCued(_ id: String, _ side: Double) {
        func slips(_ deg: Double, _ n: Int) -> LandmarkSequence {
            evaderSequence(exerciseId: id, reps: Array(repeating: SyntheticRep(EvaderParams(slip: deg * side), durationMs: 700), count: n))
        }
        func cues(_ ev: [EngineEvent]) -> [String] { ev.compactMap { if case .faultDetected(let f) = $0 { f } else { nil } } }
        let usual = run(id, slips(25, 3))
        #expect(!cues(usual).contains("too_wide") && completed(usual).allSatisfy { $0.faults.isEmpty }, "\(id) \(completed(usual))")
        let wide = run(id, slips(50, 2))
        #expect(cues(wide).contains("too_wide"), "\(id) \(completed(wide))")
        #expect(completed(wide).map(\.outcome) == [.valid, .valid], "\(id) \(completed(wide))")
        // one wide slip alone is not cued
        #expect(!cues(run(id, slips(50, 1))).contains("too_wide"), "\(id)")
    }

    @Test func derivedEskivsKeepTheSourceMetricNamesAndFaultIds() throws {
        for id in ["slip_left", "slip_right", "slip", "duck"] {
            let source = try Repo.load(id).pack, p = project[id]!.pack
            #expect(p.metrics.map(\.name) == source.metrics.map(\.name), "\(id)")
            // the source's faults first, then this project's additions (specs/04 `too_wide`)
            let added = id.hasPrefix("slip") ? ["too_wide"] : []
            #expect(p.faults.map(\.id) == source.faults.map(\.id) + added, "\(id)")
            #expect(p.rep!.metric == source.rep!.metric, "\(id)")
        }
    }
}

// MARK: - AC-4.4 equivalence (synthetic sequences and the source golden's)

@Suite("Project templates — AC-4.4 equivalence") struct EquivalenceTests {
    static let dir = Repo.root.appendingPathComponent("fixtures/equivalence", isDirectory: true)

    static func frozen(_ id: String) throws -> LoadedRulePack {
        try RulePackLoader.load(Repo.read(dir.appendingPathComponent("\(id).json")), capabilities: .vision19TwoD).get()
    }

    /// The frozen copy is the initial version; while `exercises/` still has that version they are the same file.
    @Test(arguments: ["slip_left", "duck"]) func frozenCopyIsTheInitialVersion(_ id: String) throws {
        let copy = try Repo.read(Self.dir.appendingPathComponent("\(id).json"))
        #expect(copy["version"] == 2)
        let current = try projectJSON(id)
        if current["version"] == copy["version"] { #expect(current == copy) }
    }

    static var slipCases: [[SyntheticRep<EvaderParams>]] { [
        [evade(EvaderParams(slip: 25), 700), evade(EvaderParams(slip: -25), 700), evade(EvaderParams(slip: 25), 700)],
        [evade(EvaderParams(slip: 15), 700)],
        [evade(EvaderParams(slip: 4, neckTilt: 80), 700), evade(EvaderParams(slip: 4, neckTilt: 80), 700)],
        [evade(EvaderParams(slip: 25, guardDrop: 1), 1200), evade(EvaderParams(slip: 30), 700)],
        [evade(deepDuck), evade(EvaderParams(slip: 35), 700)],
    ] }

    static var duckCases: [[SyntheticRep<EvaderParams>]] { [
        [evade(deepDuck), evade(deepDuck), evade(EvaderParams(kneeAngle: 125, torsoLean: 15))],
        [evade(EvaderParams(kneeAngle: 110, torsoLean: 25, guardDrop: 1), 1200)],
        [evade(EvaderParams(slip: 20), 700), evade(deepDuck)],
        [evade(EvaderParams(kneeAngle: 100, torsoLean: 30)), evade(EvaderParams(kneeAngle: 130, torsoLean: 10))],
    ] }

    private func check(_ id: String, _ cases: [[SyntheticRep<EvaderParams>]]) throws {
        let source = try Repo.load(id), v2 = try Self.frozen(id)
        for (i, reps) in cases.enumerated() {
            for seed in [1, 2] {
                let seq = evaderSequence(exerciseId: id, reps: reps, start: EvaderParams(dropSide: .right),
                                         options: SequenceOptions(noise: 0.002, seed: seed))
                let expected = completed(run(source, seq, view: .front))
                let actual = completed(run(v2, vision(seq), view: .front))
                #expect(actual == expected, "\(id) case \(i) seed \(seed)")
            }
        }
    }

    @Test func theScopeNamesGoldenCases() {
        for file in Self.outOfScope.keys { #expect(SourceGolden.caseFiles.contains(file), "\(file)") }
    }

    /// The source golden sequences of the template, reduced to vision19 without world: the frozen v2 gives the
    /// source engine's rep outcomes and faults, as the golden records them (specs/04 AC-4.4).
    /// Outside AC-4.4's golden scope (specs/04 open question 7, decision a): duck sequences with noise above 0.003
    /// (the 2D duck's noise limit, specs/04 "Duck") and threshold-boundary cases, where 2D and 3D measure differently.
    static let outOfScope: [String: String] = [
        "duck.clean_noisy_seed7.json": "noise 0.006",
        "duck.mirrored_seed3.json": "noise 0.006",
        "duck.tracking_lost.json": "noise 0.006",
        "duck.low_visibility.json": "noise 0.006",
        "duck.oscillation.json": "threshold oscillation, noise 0.008",
        "duck.faulty_2.json": "125° shallow duck at the attemptMinExcursion boundary",
        "slip_left.oscillation.json": "threshold oscillation, noise 0.008",
    ]

    static func goldenCases(_ id: String) -> [String] { SourceGolden.caseFiles.filter { $0.hasPrefix("\(id).") } }

    @Test(arguments: (goldenCases("slip_left") + goldenCases("duck")).filter { outOfScope[$0] == nil })
    func sourceGolden(_ file: String) throws {
        let golden = try EngineCase(json: Repo.read(SourceGolden.dir.appendingPathComponent(file)))
        let seq = try LandmarkSequence.parse(data: Data(contentsOf: SourceGolden.dir.appendingPathComponent(golden.sequence))).get()
        let expected = golden.expected.events.compactMap { e -> Completed? in
            if case .repCompleted(let o, let f, _) = e.event { Completed(outcome: o, faults: f) } else { nil }
        }
        let engine = ExerciseEngine(try Self.frozen(golden.rulePack), setup: golden.setup, options: golden.options)
        var switches = golden.cuesEnabled[...]
        let events = vision(seq).frames.flatMap { frame in
            while let s = switches.first, frame.t >= s.fromT { engine.setCuesEnabled(s.enabled); switches.removeFirst() }
            return engine.push(frame).map(\.event)
        }
        #expect(completed(events) == expected, "\(file): source \(expected), v2 \(completed(events))")
    }

    @Test func slipLeft() throws { try check("slip_left", Self.slipCases) }
    @Test func duck() throws { try check("duck", Self.duckCases) }

    /// The source test uses noise 0.006; the 2D duck stands 0.003 only: shoulder
    /// width is a short baseline that multiplies landmark noise (specs/04 "Duck", risk).
    @Test(arguments: [("slip_left", 0.006), ("duck", 0.003)]) func standingWithJitterCountsNothing(_ id: String, _ noise: Double) throws {
        for seed in [7, 8, 9] {
            let still = evaderSequence(exerciseId: id, reps: [], options: SequenceOptions(noise: noise, seed: seed, leadInMs: 6000))
            #expect(!run(try Self.frozen(id), vision(still), view: .front).contains(.repStarted), "\(id) seed \(seed)")
        }
    }

    @Test func theDuckNoiseLimit() throws {
        // pinned so that a change of the metric or the thresholds is noticed (specs/04 "Duck", risk)
        let still = evaderSequence(exerciseId: "duck", reps: [], options: SequenceOptions(noise: 0.006, seed: 7, leadInMs: 6000))
        let ev = run(try Self.frozen("duck"), vision(still), view: .front)
        #expect(outcomes(ev).contains(.incomplete))
    }
}

// MARK: - Eskiv

@Suite("Project templates — slips and duck") struct ProjectEskivTests {
    @Test func slipsCountTheirSideOnly() {
        let seq = evaderSequence(exerciseId: "slip", reps: [EvaderParams(slip: 25), EvaderParams(slip: -25)].map { evade($0, 700) })
        #expect(outcomes(run("slip", seq)) == [.valid, .valid])
        #expect(outcomes(run("slip_left", seq)) == [.valid])
        #expect(outcomes(run("slip_right", seq)) == [.valid])
    }

    @Test func aSlipIsNotADuckAndADuckIsNotASlip() {
        #expect(!run("duck", evaderSequence(exerciseId: "duck", reps: [evade(EvaderParams(slip: 30), 700)])).contains(.repStarted))
        #expect(!run("slip", evaderSequence(exerciseId: "slip", reps: [evade(deepDuck)])).contains(.repStarted))
    }

    @Test func aMirroredCameraGivesTheSameCount() {
        let seq = vision(evaderSequence(exerciseId: "slip_left", reps: [evade(EvaderParams(slip: 25), 700), evade(deepDuck)]))
        var flipped = seq
        flipped.frames = seq.frames.map { f in
            var g = f
            for i in g.image.indices where g.image[i].visibility > 0 { g.image[i].x = 1 - g.image[i].x }
            return g
        }
        for id in ["slip_left", "duck"] {
            #expect(completed(run(project[id]!, flipped)) == completed(run(project[id]!, seq)), "\(id)")
        }
    }
}

// MARK: - Bob & weave (AC-4.5)

@Suite("Project templates — bob & weave (AC-4.5)") struct BobWeaveTests {
    private func bw(_ slip: Double) -> SyntheticRep<EvaderParams> { evade(EvaderParams(slip: slip, kneeAngle: 110, torsoLean: 25), 1000) }

    @Test func aDipWithoutWeaveIsFaultyWeavingToTheSideIsValidTheOtherSideIsFaulty() {
        let seq = evaderSequence(exerciseId: "bob_weave_left", reps: [evade(deepDuck), bw(20), bw(-20)])
        #expect(completed(run("bob_weave_left", seq)) == [
            Completed(outcome: .faulty, faults: ["no_weave"]),
            Completed(outcome: .valid, faults: []),
            Completed(outcome: .faulty, faults: ["no_weave"]),
        ])
    }

    @Test func theRightPackIsTheMirror() {
        let seq = evaderSequence(exerciseId: "bob_weave_right", reps: [evade(deepDuck), bw(-20), bw(20)])
        #expect(outcomes(run("bob_weave_right", seq)) == [.faulty, .valid, .faulty])
    }

    @Test func aSlipWithoutDipIsNotAnAttempt() {
        let seq = evaderSequence(exerciseId: "bob_weave_left", reps: [evade(EvaderParams(slip: 30), 700)])
        #expect(!run("bob_weave_left", seq).contains(.repStarted))
    }

    @Test func weavingBeforeTheDipIsCued() {
        // the head is already to the side (but still high enough to be in the start zone) when the dip starts
        let early = SyntheticRep(EvaderParams(slip: 30, kneeAngle: 110, torsoLean: 25), durationMs: 1000)
        let seq = evaderSequence(exerciseId: "bob_weave_left", reps: [early], start: EvaderParams(slip: 14))
        #expect(cues(run("bob_weave_left", seq)).contains("weave_before_dip"))
        let clean = evaderSequence(exerciseId: "bob_weave_left", reps: [bw(20), bw(20)])
        #expect(!cues(run("bob_weave_left", clean)).contains("weave_before_dip"))
    }
}

// MARK: - Lean back (side)

@Suite("Project templates — lean back") struct LeanBackTests {
    private func lean(_ deg: Double, guardDrop: Double = 0) -> SyntheticRep<FighterParams> {
        SyntheticRep(FighterParams(guardDrop: guardDrop, torsoLean: deg), durationMs: 1200)
    }
    private func seq(_ reps: [SyntheticRep<FighterParams>], facing: FrameOptions.Facing = .right,
                     start: FighterParams = FighterParams(kneeAngle: 175)) -> LandmarkSequence {
        fighterSequence(exerciseId: "lean_back", reps: reps, start: start, options: SequenceOptions(facing: facing, noise: 0.002, seed: 4))
    }

    @Test(arguments: [FrameOptions.Facing.left, .right]) func deepLeansCountAShallowOneDoesNot(_ facing: FrameOptions.Facing) {
        #expect(outcomes(run("lean_back", seq([lean(30), lean(15), lean(35)], facing: facing))) == [.valid, .incomplete, .valid])
    }

    @Test func leaningTooFarIsAMajorFaultAndPausesTheSecondTime() {
        let ev = run("lean_back", seq([lean(70), lean(70)]))
        #expect(completed(ev).first?.faults == ["too_far"])
        #expect(ev.contains(.safetyPause(faultId: "too_far")))
    }

    @Test func droppingTheHandsIsCued() {
        #expect(cues(run("lean_back", seq([lean(30, guardDrop: 1)]))).contains("guard_dropped"))
    }

    /// `forward_lean_start` was dropped (specs/04): the ready pose asks for an upright start instead.
    @Test func theReadyPoseNeedsAnUprightTorso() {
        func ready(_ lean: Double) -> Bool {
            run("lean_back", seq([], start: FighterParams(kneeAngle: 175, torsoLean: lean))).contains(.readyPoseHeld)
        }
        #expect(ready(0))
        #expect(!ready(-12))
    }
}

// MARK: - Conditioning

@Suite("Project templates — squat and push-up (side, 2D)") struct SideConditioningTests {
    @Test func squatCountsFullDepthFlagsShallow() {
        let seq = squatSequence(view: .side, reps: [squatRep(kneeAngle: 90), squatRep(kneeAngle: 120), squatRep(kneeAngle: 92)],
                                options: SequenceOptions(noise: 0.002, seed: 2))
        #expect(completed(run("squat", seq)) == [
            Completed(outcome: .valid, faults: []),
            Completed(outcome: .faulty, faults: ["insufficient_depth"]),
            Completed(outcome: .valid, faults: []),
        ])
    }

    @Test func squatWithTheSourceTemplateOnTheSameRepsAgrees() throws {
        let seq = squatSequence(view: .side, reps: [squatRep(kneeAngle: 90), squatRep(kneeAngle: 120), squatRep(kneeAngle: 90, torsoLean: 60)],
                                options: SequenceOptions(noise: 0.002, seed: 5))
        let source = completed(run(try Repo.load("squat"), seq, view: .side))
        #expect(completed(run("squat", seq)) == source)
    }

    @Test func pushupCountsFullRangeFlagsPartialAndSag() {
        let seq = pushupSequence(reps: [PushupParams(elbowAngle: 80), PushupParams(elbowAngle: 120),
                                        PushupParams(elbowAngle: 80, hipOffset: -0.1), PushupParams(elbowAngle: 80, hipOffset: -0.1)]
            .map { SyntheticRep($0, durationMs: 1500) }, options: SequenceOptions(noise: 0.002, seed: 2))
        let c = completed(run("pushup", seq))
        #expect(c.map(\.outcome) == [.valid, .faulty, .valid, .valid])
        #expect(c[1].faults == ["partial_range"])
        #expect(c[3].faults.contains("hip_sag"))
    }
}

@Suite("Project templates — reverse lunge and jumping jack") struct NewConditioningTests {
    private func lunge(_ knee: Double, back: PersonSide, lean: Double = 5) -> SyntheticRep<LungeParams> {
        SyntheticRep(LungeParams(kneeAngle: knee, torsoLean: lean, backLeg: back), durationMs: 2000)
    }

    @Test(arguments: [FrameOptions.Facing.left, .right]) func alternatingLegsCountBoth(_ facing: FrameOptions.Facing) {
        let seq = lungeSequence(reps: [lunge(90, back: .right), lunge(90, back: .left), lunge(92, back: .right)],
                                options: SequenceOptions(facing: facing, noise: 0.002, seed: 3))
        #expect(outcomes(run("reverse_lunge", seq)) == [.valid, .valid, .valid])
    }

    @Test func shallowIsFaultyLeaningForwardIsCued() {
        let seq = lungeSequence(reps: [lunge(120, back: .right), lunge(90, back: .left, lean: 40), lunge(90, back: .right, lean: 40)],
                                options: SequenceOptions(noise: 0.002, seed: 3))
        let ev = run("reverse_lunge", seq)
        let c = completed(ev)
        #expect(c.map(\.outcome) == [.faulty, .valid, .valid])
        #expect(c[0].faults == ["insufficient_depth"])
        #expect(c[2].faults.contains("torso_forward"))
        #expect(cues(ev).contains("torso_forward"))
    }

    @Test func jumpingJacksCountArmsOverheadOnly() {
        let full = SyntheticRep(JackParams(armRaise: 175, legSpread: 0.25), durationMs: 700)
        let half = SyntheticRep(JackParams(armRaise: 100, legSpread: 0.25), durationMs: 700)
        let seq = jackSequence(reps: [full, full, half, full], options: SequenceOptions(noise: 0.002, seed: 6, restMs: 200))
        #expect(outcomes(run("jumping_jack", seq)) == [.valid, .valid, .incomplete, .valid])
    }

    @Test func armsDownIsTheReadyPose() {
        let seq = jackSequence(reps: [], options: SequenceOptions(leadInMs: 1500))
        #expect(run("jumping_jack", seq).contains(.readyPoseHeld))
    }
}

// MARK: - Basic bodyweight movements (specs/04, T8.21)

@Suite("Project templates — basic bodyweight movements (T8.21)") struct BodyweightTemplateTests {
    // Shallow reps go past the confirmation point (`start.exit − attemptMinExcursion`) but stop short of the target.
    private func noisy(_ seed: Int, facing: FrameOptions.Facing = .right) -> SequenceOptions { SequenceOptions(facing: facing, noise: 0.002, seed: seed) }

    @Test(arguments: [2, 7]) func jumpSquatCountsTheDipFlagsShallowOnesAndIgnoresTheJump(_ seed: Int) {
        let stand = Lifted(SquatParams(kneeAngle: 172, torsoLean: 5))
        func jump(_ knee: Double) -> SyntheticRep<Lifted<SquatParams>> { SyntheticRep(Lifted(SquatParams(kneeAngle: knee, torsoLean: 30)), durationMs: 900) }
        let seq = buildSequence(exerciseId: "jump_squat", view: .side, start: stand, reps: [jump(100), jump(121), jump(100)], options: noisy(seed))
        #expect(completed(run("jump_squat", seq)) == [
            Completed(outcome: .valid, faults: []),
            Completed(outcome: .faulty, faults: ["insufficient_depth"]),
            Completed(outcome: .valid, faults: []),
        ])
        // the flight: knees straight, off the floor, nothing counts
        let flight = buildSequence(exerciseId: "jump_squat", view: .side, start: stand,
                                   reps: [SyntheticRep(Lifted(SquatParams(kneeAngle: 178), lift: 0.3), durationMs: 600)], options: noisy(seed))
        #expect(completed(run("jump_squat", flight)).isEmpty)
    }

    @Test(arguments: [FrameOptions.Facing.left, .right]) func forwardLungeCountsBothLegsAndFlagsShallow(_ facing: FrameOptions.Facing) {
        let reps = [LungeParams(kneeAngle: 90, backLeg: .left), LungeParams(kneeAngle: 125, backLeg: .right), LungeParams(kneeAngle: 92, backLeg: .right)]
            .map { SyntheticRep($0, durationMs: 2000) }
        let c = completed(run("forward_lunge", lungeSequence(exerciseId: "forward_lunge", reps: reps, options: noisy(3, facing: facing))))
        #expect(c.map(\.outcome) == [.valid, .faulty, .valid], "\(c)")
        #expect(c[1].faults == ["insufficient_depth"])
    }

    @Test(arguments: [3, 9]) func sideLungeCountsEachSideFlagsShallow(_ seed: Int) {
        let reps = [SideLungeParams(kneeAngle: 100, side: .left), SideLungeParams(kneeAngle: 100, side: .right),
                    SideLungeParams(kneeAngle: 123, side: .left)].map { SyntheticRep($0, durationMs: 2000) }
        let c = completed(run("side_lunge", sideLungeSequence(reps: reps, options: noisy(seed))))
        #expect(c == [Completed(outcome: .valid, faults: []), Completed(outcome: .valid, faults: []),
                      Completed(outcome: .faulty, faults: ["insufficient_depth"])], "\(c)")
    }

    @Test func sideLungeStandingWideIsReady() {
        #expect(run("side_lunge", sideLungeSequence(reps: [], options: SequenceOptions(leadInMs: 2000))).contains(.readyPoseHeld))
    }

    @Test(arguments: [2, 5]) func kneePushupCountsFlagsPartialAndSag(_ seed: Int) {
        let seq = kneePushupSequence(reps: [KneePushupParams(elbowAngle: 80), KneePushupParams(elbowAngle: 120),
                                            KneePushupParams(elbowAngle: 80, hipOffset: -0.1), KneePushupParams(elbowAngle: 80, hipOffset: -0.1)]
            .map { SyntheticRep($0, durationMs: 1500) }, options: noisy(seed))
        let c = completed(run("knee_pushup", seq))
        #expect(c.map(\.outcome) == [.valid, .faulty, .valid, .valid], "\(c)")
        #expect(c[1].faults == ["partial_range"])
        #expect(c[3].faults.contains("hip_sag"))
    }

    @Test func kneePushupNeedsTheKneesDown() {
        // the same arms on a full push-up body do not hold the ready pose: the knee is straight
        let full = pushupSequence(reps: [], options: SequenceOptions(leadInMs: 2500))
        #expect(!run("knee_pushup", full).contains(.readyPoseHeld))
        #expect(run("knee_pushup", kneePushupSequence(reps: [], options: SequenceOptions(leadInMs: 2500))).contains(.readyPoseHeld))
    }

    @Test(arguments: [2, 4]) func pikePushupCountsFlagsPartialAndDroppedHips(_ seed: Int) {
        let reps = [PikePushupParams(elbowAngle: 90), PikePushupParams(elbowAngle: 117),
                    PikePushupParams(elbowAngle: 90, hipRise: 8), PikePushupParams(elbowAngle: 90, hipRise: 8)]
            .map { SyntheticRep($0, durationMs: 1500) }
        let ev = run("pike_pushup", pikePushupSequence(reps: reps, options: noisy(seed)))
        let c = completed(ev)
        #expect(c.map(\.outcome) == [.valid, .faulty, .valid, .valid], "\(c)")
        #expect(c[1].faults == ["partial_range"])
        #expect(cues(ev).contains("hips_dropped"))
    }

    @Test(arguments: [2, 6]) func chairDipsCountFlagPartialAndTooDeep(_ seed: Int) {
        let reps = [DipParams(elbowAngle: 90), DipParams(elbowAngle: 115), DipParams(elbowAngle: 60)].map { SyntheticRep($0, durationMs: 1500) }
        let c = completed(run("chair_dips", dipSequence(reps: reps, options: noisy(seed))))
        #expect(c == [Completed(outcome: .valid, faults: []), Completed(outcome: .faulty, faults: ["partial_range"]),
                      Completed(outcome: .valid, faults: ["too_deep"])], "\(c)")
    }

    @Test(arguments: [4, 8]) func skaterCountsEveryLanding(_ seed: Int) {
        let reps = [OneLegParams.skater(landingOn: .left), .skater(landingOn: .right), .skater(landingOn: .left),
                    OneLegParams(liftSide: .left, thigh: -10, kneeBend: 20, stanceKnee: 150)]  // a small hop: the foot barely leaves the floor
            .map { SyntheticRep($0, durationMs: 800) }
        let seq = oneLegSequence(exerciseId: "skater", reps: reps, options: SequenceOptions(noise: 0.002, seed: seed, restMs: 300))
        #expect(outcomes(run("skater", seq)).filter { $0 == .valid }.count == 3)
    }

    @Test(arguments: [4, 8]) func buttKicksCountEachHeel(_ seed: Int) {
        let reps = [OneLegParams.buttKick(.left), .buttKick(.right), .buttKick(.left), .buttKick(.right)].map { SyntheticRep($0, durationMs: 600) }
        let seq = oneLegSequence(exerciseId: "butt_kick", reps: reps, options: SequenceOptions(noise: 0.002, seed: seed, restMs: 200))
        #expect(outcomes(run("butt_kick", seq)) == [.valid, .valid, .valid, .valid])
    }

    @Test func standingStillCountsNothingOnTheOneLegTemplates() {
        for id in ["skater", "butt_kick"] {
            let ev = run(id, oneLegSequence(exerciseId: id, reps: [], options: SequenceOptions(noise: 0.002, seed: 1, leadInMs: 3000)))
            #expect(completed(ev).isEmpty && ev.contains(.readyPoseHeld), "\(id)")
        }
    }
}

// MARK: - Additional movements (specs/04 "Ek hareketler", T8.26, AC-4.15)

@Suite("Project templates — additional movements (T8.26)") struct MoreMovesTemplateTests {
    private func noisy(_ seed: Int, facing: FrameOptions.Facing = .right, rest: Double = 800) -> SequenceOptions {
        SequenceOptions(facing: facing, noise: 0.002, seed: seed, restMs: rest)
    }
    private func seq<P: SyntheticPose>(_ id: String, _ view: CameraView, _ start: P, _ reps: [P], ms: Double, _ o: SequenceOptions) -> LandmarkSequence {
        buildSequence(exerciseId: id, view: view, start: start, reps: reps.map { SyntheticRep($0, durationMs: ms) }, options: o)
    }
    /// Full, shallow, full: valid, faulty with the template's depth fault, valid.
    private func fullShallowFull<P: SyntheticPose>(_ id: String, _ view: CameraView, _ start: P, full: P, shallow: P, ms: Double,
                                                   seed: Int, facing: FrameOptions.Facing = .right, fault: String = "insufficient_depth") {
        let c = completed(run(id, seq(id, view, start, [full, shallow, full], ms: ms, noisy(seed, facing: facing))))
        #expect(c == [Completed(outcome: .valid, faults: []), Completed(outcome: .faulty, faults: [fault]), Completed(outcome: .valid, faults: [])],
                "\(id): \(c)")
    }
    private func stillIsReadyAndCountsNothing<P: SyntheticPose>(_ id: String, _ view: CameraView, _ start: P) {
        let ev = run(id, seq(id, view, start, [], ms: 1000, SequenceOptions(noise: 0.002, seed: 1, leadInMs: 3000)))
        #expect(completed(ev).isEmpty && ev.contains(.readyPoseHeld), "\(id)")
    }

    @Test(arguments: [2, 7]) func teepCountsTheExtensionNotTheChamber(_ seed: Int) {
        let rest = OneLegParams(guardUp: true)
        let ext = OneLegParams(liftSide: .left, thigh: 85, kneeBend: 2, guardUp: true)
        let chamber = OneLegParams(liftSide: .left, thigh: 85, kneeBend: 95, guardUp: true)
        let c = completed(run("teep", seq("teep", .side, rest, [ext, chamber, ext], ms: 900, noisy(seed))))
        #expect(c.map(\.outcome) == [.valid, .incomplete, .valid] || c.map(\.outcome) == [.valid, .valid], "\(c)")
        #expect(c.filter { $0.outcome == .valid }.count == 2)
        stillIsReadyAndCountsNothing("teep", .side, rest)
    }

    @Test(arguments: [2, 7]) func kneeStrikeCountsAKneeAboveTheHip(_ seed: Int) {
        let rest = OneLegParams(guardUp: true)
        let knee = OneLegParams(liftSide: .left, thigh: 100, kneeBend: 125, guardUp: true)
        let low = OneLegParams(liftSide: .left, thigh: 60, kneeBend: 90, guardUp: true)
        let c = completed(run("knee_strike", seq("knee_strike", .side, rest, [knee, low, knee], ms: 900, noisy(seed))))
        #expect(c.filter { $0.outcome == .valid }.count == 2, "\(c)")
        stillIsReadyAndCountsNothing("knee_strike", .side, rest)
    }

    @Test(arguments: [3, 8]) func checkCountsAndCuesAKneeThatStaysIn(_ seed: Int) {
        let rest = OneLegParams(guardUp: true)
        let good = OneLegParams(liftSide: .left, thigh: 80, kneeBend: 75, thighOut: 35, guardUp: true)
        let straight = OneLegParams(liftSide: .right, thigh: 80, kneeBend: 75, guardUp: true)
        let ev = run("check", seq("check", .front, rest, [good, straight], ms: 900, noisy(seed)))
        let c = completed(ev)
        #expect(c.map(\.outcome) == [.valid, .valid], "\(c)")
        #expect(c[0].faults.isEmpty && c[1].faults == ["knee_not_out"], "\(c)")
        stillIsReadyAndCountsNothing("check", .front, rest)
    }

    @Test(arguments: [3, 9]) func sumoSquat(_ seed: Int) {
        fullShallowFull("sumo_squat", .front, SumoParams(), full: SumoParams(kneeAngle: 100), shallow: SumoParams(kneeAngle: 123), ms: 2000, seed: seed)
        stillIsReadyAndCountsNothing("sumo_squat", .front, SumoParams())
    }

    @Test(arguments: [3, 9]) func curtsyLungeCountsBothLegs(_ seed: Int) {
        let reps = [CurtsyParams(depth: 1, backLeg: .right), CurtsyParams(depth: 1, backLeg: .left), CurtsyParams(depth: 0.85, backLeg: .right)]
        let c = completed(run("curtsy_lunge", seq("curtsy_lunge", .front, CurtsyParams(), reps, ms: 2000, noisy(seed))))
        #expect(c == [Completed(outcome: .valid, faults: []), Completed(outcome: .valid, faults: []),
                      Completed(outcome: .faulty, faults: ["insufficient_depth"])], "\(c)")
        stillIsReadyAndCountsNothing("curtsy_lunge", .front, CurtsyParams())
    }

    @Test(arguments: [FrameOptions.Facing.left, .right]) func splitSquatIsTheLungeRule(_ facing: FrameOptions.Facing) {
        let reps = [LungeParams(kneeAngle: 90, backLeg: .right), LungeParams(kneeAngle: 125, backLeg: .right), LungeParams(kneeAngle: 92, backLeg: .right)]
        let c = completed(run("split_squat", lungeSequence(exerciseId: "split_squat", reps: reps.map { SyntheticRep($0, durationMs: 2000) },
                                                          options: noisy(4, facing: facing))))
        #expect(c.map(\.outcome) == [.valid, .faulty, .valid], "\(c)")
    }

    @Test(arguments: [2, 6]) func goodMorningCountsTheHingeAndCuesBentKnees(_ seed: Int) {
        fullShallowFull("good_morning", .side, HingeParams(), full: HingeParams(hipAngle: 95, kneeAngle: 162),
                        shallow: HingeParams(hipAngle: 117, kneeAngle: 165), ms: 2000, seed: seed)
        let bent = [HingeParams(hipAngle: 95, kneeAngle: 125), HingeParams(hipAngle: 95, kneeAngle: 125)]
        #expect(cues(run("good_morning", seq("good_morning", .side, HingeParams(), bent, ms: 2000, noisy(seed)))).contains("knees_bent"))
        stillIsReadyAndCountsNothing("good_morning", .side, HingeParams())
    }

    @Test(arguments: [2, 6]) func gluteBridge(_ seed: Int) {
        fullShallowFull("glute_bridge", .side, BridgeParams(), full: BridgeParams(hipAngle: 172), shallow: BridgeParams(hipAngle: 158),
                        ms: 1800, seed: seed)
        stillIsReadyAndCountsNothing("glute_bridge", .side, BridgeParams())
    }

    /// Both sides are read for counting; the far side is too faint for a fault, so a short kick is incomplete.
    @Test(arguments: [2, 6]) func donkeyKick(_ seed: Int) {
        let reps = [QuadrupedParams(kick: 90), QuadrupedParams(kick: 74), QuadrupedParams(kick: 90, kickSide: .right)]
        let c = completed(run("donkey_kick", seq("donkey_kick", .side, QuadrupedParams(), reps, ms: 1400, noisy(seed))))
        #expect(c.map(\.outcome) == [.valid, .incomplete, .valid], "\(c)")
        stillIsReadyAndCountsNothing("donkey_kick", .side, QuadrupedParams())
    }

    @Test(arguments: [2, 5]) func inclineAndDeclinePushups(_ seed: Int) {
        fullShallowFull("incline_pushup", .side, SlopePushupParams.incline(168), full: .incline(80), shallow: .incline(120), ms: 1600,
                        seed: seed, fault: "partial_range")
        fullShallowFull("decline_pushup", .side, SlopePushupParams.decline(168), full: .decline(80), shallow: .decline(120), ms: 1600,
                        seed: seed, fault: "partial_range")
        stillIsReadyAndCountsNothing("incline_pushup", .side, SlopePushupParams.incline(168))
        stillIsReadyAndCountsNothing("decline_pushup", .side, SlopePushupParams.decline(168))
    }

    @Test func aFlatPushupIsNotReadyForTheSlopedOnes() {
        let flat = pushupSequence(reps: [], options: SequenceOptions(leadInMs: 2500))
        for id in ["incline_pushup", "decline_pushup"] { #expect(!run(id, flat).contains(.readyPoseHeld), "\(id)") }
        #expect(!run("incline_pushup", seq("p", .side, SlopePushupParams.decline(168), [], ms: 1000, SequenceOptions(leadInMs: 2500))).contains(.readyPoseHeld))
    }

    @Test(arguments: [2, 6]) func crunchSitupAndLegRaise(_ seed: Int) {
        fullShallowFull("crunch", .side, SitupParams(), full: SitupParams(rise: 32), shallow: SitupParams(rise: 20), ms: 1400, seed: seed)
        fullShallowFull("situp", .side, SitupParams(), full: SitupParams(rise: 75), shallow: SitupParams(rise: 50), ms: 2000, seed: seed)
        fullShallowFull("leg_raise", .side, LegRaiseParams(), full: LegRaiseParams(raise: 85), shallow: LegRaiseParams(raise: 55), ms: 2000, seed: seed)
        stillIsReadyAndCountsNothing("crunch", .side, SitupParams())
        stillIsReadyAndCountsNothing("leg_raise", .side, LegRaiseParams())
    }

    @Test(arguments: [2, 6]) func mountainClimberCountsEachKnee(_ seed: Int) {
        let reps = [ClimberParams(drive: 85, driveSide: .left), ClimberParams(drive: 85, driveSide: .right),
                    ClimberParams(drive: 85, driveSide: .left), ClimberParams(drive: 60, driveSide: .right)]
        let c = completed(run("mountain_climber", seq("mountain_climber", .side, ClimberParams(), reps, ms: 700, noisy(seed, rest: 250))))
        #expect(c == [Completed(outcome: .valid, faults: []), Completed(outcome: .valid, faults: []), Completed(outcome: .valid, faults: []),
                      Completed(outcome: .incomplete, faults: [])], "\(c)")
        stillIsReadyAndCountsNothing("mountain_climber", .side, ClimberParams())
    }

    @Test(arguments: [4, 8]) func highKneesCountEachKnee(_ seed: Int) {
        let reps = [OneLegParams.kneeDrive(.left), .kneeDrive(.right), .kneeDrive(.left), OneLegParams(liftSide: .right, thigh: 63, kneeBend: 60)]
        let c = completed(run("knee_drive", oneLegSequence(exerciseId: "knee_drive", reps: reps.map { SyntheticRep($0, durationMs: 600) },
                                                           options: noisy(seed, rest: 200))))
        #expect(c.map(\.outcome) == [.valid, .valid, .valid, .faulty], "\(c)")
        stillIsReadyAndCountsNothing("knee_drive", .front, OneLegParams())
    }

    @Test(arguments: [4, 8]) func tuckJumpNeedsBothKnees(_ seed: Int) {
        let stand = Lifted(TuckParams())
        let tuck = Lifted(TuckParams(thigh: 85, kneeBend: 110), lift: 0.35)
        let oneKnee = Lifted(TuckParams(thigh: 66, kneeBend: 80), lift: 0.3)
        let c = completed(run("tuck_jump", seq("tuck_jump", .front, stand, [tuck, oneKnee, tuck], ms: 800, noisy(seed, rest: 400))))
        #expect(c == [Completed(outcome: .valid, faults: []), Completed(outcome: .faulty, faults: ["insufficient_depth"]),
                      Completed(outcome: .valid, faults: [])], "\(c)")
        // one knee up (a high knee) is not a tuck jump
        let single = completed(run("tuck_jump", oneLegSequence(exerciseId: "tuck_jump", reps: [SyntheticRep(.kneeDrive(.left), durationMs: 600)],
                                                               options: noisy(seed))))
        #expect(single.allSatisfy { $0.outcome != .valid }, "\(single)")
    }

    @Test(arguments: [2, 6]) func burpeeCountsThePlankNotTheSquatThrust(_ seed: Int) {
        let c = completed(run("burpee", seq("burpee", .side, BurpeeParams(), [BurpeeParams(phase: 1), BurpeeParams(phase: 0.5), BurpeeParams(phase: 1)],
                                            ms: 2600, noisy(seed))))
        #expect(c.map(\.outcome) == [.valid, .faulty, .valid], "\(c)")
        stillIsReadyAndCountsNothing("burpee", .side, BurpeeParams())
    }
}

// MARK: - Dumbbells and bands (specs/04 "Ekipmanlı hareketler", T8.37, AC-4.21)

@Suite("Project templates — equipment (AC-4.21)") struct EquipmentTemplateTests {
    typealias P = EquippedParams
    static let ids = P.moves.keys.sorted()

    private func seq(_ id: String, _ reps: [P], seed: Int = 3, facing: FrameOptions.Facing = .right, ms: Double = 1900) -> LandmarkSequence {
        let m = P.moves[id]!
        return buildSequence(exerciseId: id, view: m.view, start: m.start, reps: reps.map { SyntheticRep($0, durationMs: ms) },
                             options: SequenceOptions(facing: facing, noise: 0.002, seed: seed, leadInMs: 2500, restMs: 800))
    }

    /// Between the start and the full pose: past the attempt's excursion, short of the target.
    static let short: [String: P] = [
        "db_shoulder_press": P(arm: 118, elbow: 125, out: 90), "db_curl": P(arm: 8, elbow: 88), "db_row": P(knee: 158, lean: 60, arm: -20, elbow: 120),
        "goblet_squat": P(knee: 116, lean: 20, arm: 30, elbow: 35), "db_rdl": P(knee: 164, lean: 46, arm: 4, elbow: 174),
        "band_row": P(arm: 25, elbow: 118), "band_chest_press": P(arm: 58, elbow: 165), "band_lateral_raise": P(arm: 53, elbow: 172, out: 90),
        "band_squat": P(knee: 116, lean: 20, arm: 30, elbow: 25), "band_pulldown": P(arm: 85, elbow: 75, out: 90),
    ]

    @Test(arguments: ids, [2, 9]) func fullShortFull(_ id: String, _ seed: Int) {
        let full = P.moves[id]!.full
        for facing in [FrameOptions.Facing.right, .left] {
            let c = completed(run(id, seq(id, [full, Self.short[id]!, full], seed: seed, facing: facing)))
            #expect(c == [Completed(outcome: .valid, faults: []), Completed(outcome: .faulty, faults: ["insufficient_depth"]), Completed(outcome: .valid, faults: [])], "\(id): \(c)")
        }
    }

    @Test(arguments: ids) func standingStillIsReadyAndCountsNothing(_ id: String) {
        let ev = run(id, seq(id, []))
        #expect(completed(ev).isEmpty && ev.contains(.readyPoseHeld), "\(id)")
    }

    @Test(arguments: [
        ("db_shoulder_press", P(arm: 168, elbow: 170, out: 90, uneven: -38), "uneven_arms"), ("db_curl", P(lean: -28, arm: 10, elbow: 42), "torso_swing"),
        ("db_row", P(knee: 165, lean: 18, arm: -48, elbow: 85), "torso_up"), ("db_rdl", P(knee: 122, lean: 85, arm: 2, elbow: 174), "knees_bent"),
        ("band_row", P(lean: -28, arm: -22, elbow: 72), "torso_swing"), ("band_chest_press", P(arm: 84, elbow: 125), "elbow_short"),
        ("band_lateral_raise", P(arm: 135, elbow: 172, out: 90), "too_high"), ("band_pulldown", P(arm: 40, elbow: 40, out: 90, uneven: 80), "uneven_arms"),
        ("goblet_squat", P(knee: 85, lean: 65, arm: 40, elbow: 35), "excessive_forward_lean"), ("band_squat", P(knee: 85, lean: 65, arm: 45, elbow: 25), "excessive_forward_lean"),
    ]) func faultsAreCued(_ id: String, _ wrong: P, _ fault: String) {
        let found = cues(run(id, seq(id, [wrong, wrong, wrong])))
        #expect(found.contains(fault), "\(id): \(found)")
        #expect(!cues(run(id, seq(id, Array(repeating: P.moves[id]!.full, count: 3)))).contains(fault), "\(id)")
    }

    /// Putting the weights down after the set is not a rep.
    @Test(arguments: ["db_shoulder_press", "band_chest_press", "band_pulldown", "band_row"]) func loweringTheArmsIsNotARep(_ id: String) {
        let m = P.moves[id]!
        var down = P(arm: 4, elbow: 172, out: m.start.out)
        down.knee = m.start.knee
        let set = seq(id, [m.full])
        let end = buildSequence(exerciseId: id, view: m.view, start: down, reps: [], options: SequenceOptions(leadInMs: 1500)).frames
        var all = set
        // half a second from the start pose to hanging arms, then still
        let step = 1000 / set.fps, t0 = set.frames.last!.t
        for i in 1...15 { all.frames.append(toFrame(P.lerp(m.start, down, Double(i) / 15).body, FrameOptions(view: m.view, t: t0 + Double(i) * step))) }
        for (i, f) in end.enumerated() { var g = f; g.t = t0 + Double(16 + i) * step; all.frames.append(g) }
        #expect(outcomes(run(id, all)).filter { $0 != .incomplete } == [.valid], "\(id): \(outcomes(run(id, all)))")
    }

    @Test func theEquipmentIsInTheTemplate() throws {
        for id in projectIds {
            let kind = project[id]!.pack.equipment?.kind
            #expect(kind == (id.hasPrefix("db_") || id == "goblet_squat" ? .dumbbell : id.hasPrefix("band_") ? .band : nil), "\(id)")
        }
        func rejects(_ text: String) throws -> Bool {
            let raw = try projectJSON("db_curl").serialized().replacingOccurrences(of: #""equipment":\s*\{[^}]*\}"#, with: "\"equipment\": \(text)", options: .regularExpression)
            #expect(raw.contains(text))
            if case .failure = RulePackParser.parse(try JSONValue.parse(raw)) { return true }
            return false
        }
        #expect(try rejects(#"{"type": "band"}"#) && rejects(#"{"type": "dumbbell", "anchor": "feet"}"#) && rejects(#"{"type": "rope"}"#))
        #expect(try !rejects(#"{"type": "band", "anchor": "top"}"#))
    }
}
