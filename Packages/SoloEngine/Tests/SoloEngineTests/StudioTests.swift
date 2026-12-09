import Foundation
import Testing
@testable import SoloEngine
import SoloEngineTesting

// Movement Studio (specs/09 "Hareket Stüdyosu", T9.2): AC-9.10, AC-9.11.

private let valid = RepOutcome.valid, incomplete = RepOutcome.incomplete

/// Marks every attempt of a synthetic sequence the way a person would in playback: its window ±100 ms.
private func marked<P>(_ build: ([SyntheticRep<P>], SequenceOptions) -> LandmarkSequence,
                       _ reps: [(P, Double, RepOutcome)], seed: Int) -> LandmarkSequence {
    let o = SequenceOptions(noise: 0.002, seed: seed, leadInMs: 2000, restMs: 900, leadOutMs: 1500)
    var seq = build(reps.map { SyntheticRep($0.0, durationMs: $0.1) }, o)
    var cursor = o.leadInMs
    var labels: [RepLabel] = []
    for (i, r) in reps.enumerated() {
        if i > 0 { cursor += o.restMs }
        labels.append(RepLabel(outcome: r.2, faults: [], span: [cursor - 100, cursor + r.1 + 100]))
        cursor += r.1
    }
    seq.labels = labels
    return seq
}

private func squats(seed: Int) -> LandmarkSequence {
    marked({ squatSequence(view: .side, reps: $0, options: $1) },
           [(SquatParams(kneeAngle: 95, torsoLean: 30), 1800, valid), (SquatParams(kneeAngle: 88, torsoLean: 32), 2000, valid),
            (SquatParams(kneeAngle: 140, torsoLean: 15), 1500, incomplete), (SquatParams(kneeAngle: 92, torsoLean: 30), 2200, valid),
            (SquatParams(kneeAngle: 98, torsoLean: 28), 1700, valid), (SquatParams(kneeAngle: 90, torsoLean: 30), 1900, valid)], seed: seed)
}

private func pushups(seed: Int) -> LandmarkSequence {
    marked({ pushupSequence(reps: $0, options: $1) },
           [80, 85, 78, 90, 82, 84].map { (PushupParams(elbowAngle: $0), 1600, valid) }, seed: seed)
}

private func sideLunges(seed: Int) -> LandmarkSequence {
    marked({ sideLungeSequence(reps: $0, options: $1) },
           [(105, PersonSide.left), (110, .right), (100, .left), (108, .right), (104, .left), (112, .right)]
               .map { (SideLungeParams(kneeAngle: $0.0, side: $0.1), 1800, valid) }, seed: seed)
}

private func jacks(seed: Int) -> LandmarkSequence {
    marked({ jackSequence(reps: $0, options: $1) },
           [170, 165, 175, 168, 172, 166].map { (JackParams(armRaise: $0, legSpread: 0.3), 900, valid) }, seed: seed)
}

/// Every valid attempt counted, nothing more (AC-9.10).
private func countsEveryValid(_ pack: JSONValue, _ seqs: [LandmarkSequence]) throws {
    let summary = Calibration.summarize(try seqs.map { s throws(CalibrationError) in try Calibration.evaluate(pack, s) })
    #expect(summary.countAccuracy == 1, "\(summary)")
}

@Suite struct StudioSelectionTests {
    struct Case: Sendable, CustomStringConvertible {
        var name: String
        var view: CameraView
        var posture: Posture
        var expected: Set<String>
        var make: @Sendable (Int) -> LandmarkSequence
        var description: String { name }
    }

    static let cases = [
        Case(name: "squat", view: .side, posture: .standing, expected: ["knee", "hip"], make: squats),
        Case(name: "pushup", view: .side, posture: .horizontal, expected: ["elbow", "shoulder", "wrist_up"], make: pushups),
        Case(name: "side lunge", view: .front, posture: .standing, expected: ["knee_min", "hip_min"], make: sideLunges),
        Case(name: "jumping jack", view: .front, posture: .standing,
             expected: ["arm_up_min", "arm_up_max", "shoulder_min", "shoulder_max"], make: jacks),
    ]

    @Test(arguments: cases)
    func picksTheWorkingJointAndCountsEveryValidAttempt(_ c: Case) throws {
        let seqs = [c.make(3), c.make(4)]
        let r = try Studio.build(id: "studio_x", name: "X", view: c.view, posture: c.posture, sequences: seqs)
        #expect(c.expected.contains(r.metric), "picked \(r.metric): \(r.ranking)")
        #expect(r.ranking.first?.metric == r.metric && r.ranking.first!.score >= Studio.minScore)
        // the draft loads for Vision 2D and has the specs/09 shape
        #expect((try? RulePackLoader.load(r.pack, capabilities: .vision19TwoD).get()) != nil)
        #expect(r.pack["status"] == "draft" && r.pack["version"] == 1 && r.pack["faults"] == [])
        #expect(r.pack["camera"]?["views"] == [.string(c.view.rawValue)] && r.pack["camera"]?["posture"] == .string(c.posture.rawValue))
        #expect(r.pack["rep"]?["metric"] == .string(r.metric))
        #expect(r.pack["howTo"] == nil)
        // the same sequences and one from another seed
        try countsEveryValid(r.pack, seqs + [c.make(11)])
    }

    @Test func theReadyPoseIsTheStartZone() throws {
        let r = try Studio.build(id: "studio_squat", name: "Squat", view: .side, posture: .standing, sequences: [squats(seed: 3)])
        let start = r.suggestion.rep.start.enter
        // the knee angle falls toward the target: ready while above start.enter
        #expect(r.pack["readyPose"] == .string("\(r.metric) > \(Calibration.jsNumberString(start)) for 1000ms"))
    }

    @Test func minVisibleLandmarksAreTheMetricsPoints() throws {
        let front = Studio.candidates(.front).first { $0.id == "knee_min" }!
        #expect(Studio.landmarks(front) == ["left_hip", "left_knee", "left_ankle", "right_hip", "right_knee", "right_ankle"])
        let side = Studio.candidates(.side).first { $0.id == "torso_lean" }!
        #expect(Studio.landmarks(side) == ["near_hip", "near_shoulder"])
    }
}

@Suite struct StudioInputTests {
    @Test func tooFewValidAttempts() {
        var seq = pushups(seed: 3)
        seq.labels = Array(seq.labels!.prefix(4))
        #expect(throws: StudioError.tooFewValid(4)) {
            try Studio.build(id: "studio_p", name: "P", view: .side, posture: .horizontal, sequences: [seq])
        }
    }

    @Test func anUnmarkedSequence() {
        var seq = pushups(seed: 3)
        seq.labels = seq.labels!.map { RepLabel(outcome: $0.outcome, faults: []) }
        #expect(throws: StudioError.unmarked) {
            try Studio.build(id: "studio_p", name: "P", view: .side, posture: .horizontal, sequences: [pushups(seed: 4), seq])
        }
        var none = pushups(seed: 3)
        none.labels = nil
        #expect(throws: StudioError.unmarked) {
            try Studio.build(id: "studio_p", name: "P", view: .side, posture: .horizontal, sequences: [none])
        }
    }

    /// Standing still with marks on nothing: no candidate stands out (AC-9.11).
    @Test func noMovement() {
        let still = marked({ squatSequence(view: .side, reps: $0, options: $1) },
                           Array(repeating: (SquatParams(kneeAngle: 172, torsoLean: 5), 1800, valid), count: 6), seed: 5)
        #expect(throws: StudioError.indistinct) {
            try Studio.build(id: "studio_s", name: "S", view: .side, posture: .standing, sequences: [still])
        }
    }

    @Test func placeholderNeverCounts() throws {
        for view in CameraView.allCases {
            let p = Studio.recordingPack(id: "studio_x", name: "X", view: view, posture: .standing)
            #expect((try? RulePackLoader.load(p, capabilities: .vision19TwoD).get()) != nil)
            var seq = view == .side ? squats(seed: 3) : jacks(seed: 3)
            seq.labels = []
            let e = try Calibration.evaluate(p, seq)
            #expect(e.predictedCount == 0 && e.attempts.isEmpty)
        }
    }
}

@Suite struct StudioIdTests {
    @Test func turkishLettersFoldAndOtherRunsBecomeUnderscores() {
        #expect(Studio.draftId(name: "Yan yatış bacak kaldırma", existing: []) == "studio_yan_yatis_bacak_kaldirma")
        #expect(Studio.draftId(name: "İp atlama — ÇİFT", existing: []) == "studio_ip_atlama_cift")
        #expect(Studio.draftId(name: "  Öne Şınav 2 ", existing: []) == "studio_one_sinav_2")
        #expect(Studio.draftId(name: "Ğüı", existing: []) == "studio_gui")
    }

    @Test func emptyNameAndClashes() {
        #expect(Studio.draftId(name: "", existing: []) == "studio_move")
        #expect(Studio.draftId(name: "—!", existing: []) == "studio_move")
        #expect(Studio.draftId(name: "Squat", existing: ["studio_squat"]) == "studio_squat_2")
        #expect(Studio.draftId(name: "Squat", existing: ["studio_squat", "studio_squat_2"]) == "studio_squat_3")
    }
}
