import Foundation
import Testing
@testable import SoloEngine
import SoloEngineTesting

// Movement Studio demo (specs/09 "Gösterim", T9.4): AC-9.13, AC-9.14.

/// Every attempt marked ±100 ms, as in playback.
private func marked<P>(_ build: ([SyntheticRep<P>], SequenceOptions) -> LandmarkSequence,
                       _ reps: [(P, Double)], seed: Int) -> LandmarkSequence {
    let o = SequenceOptions(noise: 0.002, seed: seed, leadInMs: 2000, restMs: 900, leadOutMs: 1500)
    var seq = build(reps.map { SyntheticRep($0.0, durationMs: $0.1) }, o)
    var cursor = o.leadInMs
    var labels: [RepLabel] = []
    for (i, r) in reps.enumerated() {
        if i > 0 { cursor += o.restMs }
        labels.append(RepLabel(outcome: .valid, faults: [], span: [cursor - 100, cursor + r.1 + 100]))
        cursor += r.1
    }
    seq.labels = labels
    return seq
}

private func squats(seed: Int) -> LandmarkSequence {
    marked({ squatSequence(view: .side, reps: $0, options: $1) },
           [(95, 1800), (88, 2000), (92, 2200), (98, 1700), (90, 1900), (93, 2000)]
               .map { (SquatParams(kneeAngle: $0.0, torsoLean: 30), $0.1) }, seed: seed)
}

private func jacks(seed: Int) -> LandmarkSequence {
    marked({ jackSequence(reps: $0, options: $1) },
           [170, 165, 175, 168, 172, 166].map { (JackParams(armRaise: $0, legSpread: 0.3), 900) }, seed: seed)
}

private func draft(_ id: String, _ view: CameraView, _ posture: Posture, _ seqs: [LandmarkSequence]) throws -> JSONValue {
    try Studio.build(id: id, name: id, view: view, posture: posture, sequences: seqs).pack
}

private func loaded(_ pack: JSONValue) throws -> LoadedRulePack { try RulePackLoader.load(pack, capabilities: .vision19TwoD).get() }

private func jump(_ a: [LandmarkName: GuidePoint], _ b: [LandmarkName: GuidePoint]) -> Double {
    ExerciseDemo.joints.map { hypot(a[$0]!.x - b[$0]!.x, a[$0]!.y - b[$0]!.y) }.max()!
}

@Suite struct StudioDemoExtractionTests {
    @Test(arguments: [("side squat", CameraView.side), ("front jack", .front)])
    func theExtractedDemoIsOneCountedRep(_ name: String, _ view: CameraView) throws {
        let seqs = view == .side ? [squats(seed: 3), squats(seed: 4)] : [jacks(seed: 3), jacks(seed: 4)]
        let pack = try draft("studio_\(view)", view, .standing, seqs)
        let x = try StudioDemo.extract(pack: pack, sequences: seqs)
        let demo = x.demo
        // stored as written: parse(json) is the same demo
        #expect(try ExerciseDemo.parse(JSONValue.parse(demo.json.serialized())) == demo)
        #expect(demo.exercise == "studio_\(view)" && demo.view == view && demo.extra == nil)
        #expect(demo.aspect == 1 && demo.frameMs == 100)
        let check = StudioDemo.check(demo, pack: try loaded(pack))
        #expect(check.counts, "\(name): \(check)")
        #expect(check.validPerLoop == 1 && check.otherPerLoop == 0 && check.faults == 0)
        // the box: centered, long side 0.8 (rounding to 0.001 aside)
        let all = demo.frames.flatMap(\.values)
        let minX = all.map(\.x).min()!, maxX = all.map(\.x).max()!, minY = all.map(\.y).min()!, maxY = all.map(\.y).max()!
        #expect(abs((minX + maxX) / 2 - 0.5) < 0.002 && abs((minY + maxY) / 2 - 0.5) < 0.002)
        #expect(abs(max(maxX - minX, maxY - minY) - 0.8) < 0.002)
        // the seam is no bigger than a step
        let steps = (0..<(demo.frames.count - 1)).map { jump(demo.frames[$0], demo.frames[$0 + 1]) }
        #expect(jump(demo.frames.last!, demo.frames[0]) <= steps.max()! + 1e-9)
        if view == .side {
            for f in demo.frames {
                for n in ExerciseDemo.joints where n.rawValue.hasPrefix("left_") {
                    #expect(f[n] == f[LandmarkName(rawValue: "right_" + n.rawValue.dropFirst(5))!])
                }
            }
        }
    }

    @Test func theTypicalAttemptComesFirst() throws {
        let seqs = [squats(seed: 3), squats(seed: 4)]
        let pack = try draft("studio_squat", .side, .standing, seqs)
        let order = try StudioDemo.candidates(pack: pack, sequences: seqs)
        #expect(order.count == 12)
        let dev = order.map { abs($0.e - Suggest.median(order.map(\.e))) }
        #expect(dev == dev.sorted())
    }

    @Test func anAttemptMissingAJointIsSkipped() throws {
        var seqs = [squats(seed: 3), squats(seed: 4)]
        let pack = try draft("studio_squat", .side, .standing, seqs)
        let first = try #require(try StudioDemo.candidates(pack: pack, sequences: seqs).first)
        // the near wrist goes missing in most of the typical attempt
        let wrist = LandmarkName.leftWrist.index, wristR = LandmarkName.rightWrist.index
        for i in seqs[first.sequence].frames.indices {
            let t = seqs[first.sequence].frames[i].t
            if t >= first.span[0], t <= first.span[0] + 0.6 * (first.span[1] - first.span[0]) {
                seqs[first.sequence].frames[i].image[wrist] = .missing
                seqs[first.sequence].frames[i].image[wristR] = .missing
            }
        }
        let x = try StudioDemo.extract(pack: pack, sequences: seqs)
        #expect(!(x.sequence == first.sequence && x.span == first.span))
    }

    @Test func aShortGapIsFilled() throws {
        var seqs = [squats(seed: 3), squats(seed: 4)]
        let pack = try draft("studio_squat", .side, .standing, seqs)
        let first = try #require(try StudioDemo.candidates(pack: pack, sequences: seqs).first)
        let knee = LandmarkName.leftKnee.index, kneeR = LandmarkName.rightKnee.index
        let inside = seqs[first.sequence].frames.indices.filter {
            let t = seqs[first.sequence].frames[$0].t
            return t >= first.span[0] && t <= first.span[1]
        }
        for i in inside.prefix(inside.count / 10) {
            seqs[first.sequence].frames[i].image[knee] = .missing
            seqs[first.sequence].frames[i].image[kneeR] = .missing
        }
        let x = try StudioDemo.extract(pack: pack, sequences: seqs)
        #expect(x.sequence == first.sequence && x.span == first.span)
        #expect(x.demo.frames.allSatisfy { $0.values.allSatisfy { $0.x.isFinite && $0.y.isFinite } })
    }

    @Test func withoutAUsableAttemptThereIsNoDemo() throws {
        var seqs = [squats(seed: 3), squats(seed: 4)]
        let pack = try draft("studio_squat", .side, .standing, seqs)
        for s in seqs.indices {
            for i in seqs[s].frames.indices { seqs[s].frames[i].image[LandmarkName.nose.index] = .missing }
        }
        #expect(throws: StudioDemoError.noUsableAttempt) { try StudioDemo.extract(pack: pack, sequences: seqs) }
    }
}

@Suite struct StudioDemoEditingTests {
    /// A small side demo with distinct frames.
    private func demo(_ view: CameraView = .side, frames n: Int = 12) -> ExerciseDemo {
        let frames = (0..<n).map { i in
            Dictionary(uniqueKeysWithValues: ExerciseDemo.joints.enumerated().map { j, name in
                (name, GuidePoint(x: 0.3 + 0.01 * Double(i), y: 0.1 + 0.04 * Double(j % 9)))
            })
        }
        return ExerciseDemo(exercise: "studio_x", view: view, aspect: 1, frameMs: 100, frames: frames)
    }

    private func diff(_ a: ExerciseDemo, _ b: ExerciseDemo, _ n: LandmarkName) -> [Double] {
        zip(a.frames, b.frames).map { hypot($0.0[n]!.x - $0.1[n]!.x, $0.0[n]!.y - $0.1[n]!.y) }
    }

    @Test func thisFrameOnly() {
        let d = demo(.front)
        let to = GuidePoint(x: d.frames[5][.leftWrist]!.x + 0.1, y: d.frames[5][.leftWrist]!.y)
        let e = StudioDemo.move(d, frame: 5, joint: .leftWrist, to: to, spread: .frame)
        let w = diff(d, e, .leftWrist)
        #expect(abs(w[5] - 0.1) < 1e-12 && w.enumerated().allSatisfy { $0.offset == 5 || $0.element == 0 })
        #expect(diff(d, e, .rightWrist).allSatisfy { $0 == 0 })
        #expect(e.frames[5][.leftWrist] == to)
    }

    @Test func nearbyFramesWithCosineWeightsWrapping() {
        let d = demo(.front)
        let at = 1, delta = 0.08
        let to = GuidePoint(x: d.frames[at][.leftKnee]!.x, y: d.frames[at][.leftKnee]!.y + delta)
        let e = StudioDemo.move(d, frame: at, joint: .leftKnee, to: to, spread: .near)
        let w = diff(d, e, .leftKnee)
        for i in 0..<12 {
            let k = min(abs(i - at), 12 - abs(i - at))
            let expected = k <= 3 ? delta * 0.5 * (1 + cos(Double.pi * Double(k) / 4)) : 0
            #expect(abs(w[i] - expected) < 1e-12, "frame \(i)")
        }
        #expect(w[10] > 0 && w[11] > 0)  // wrapped past the start
    }

    @Test func wholeLoop() {
        let d = demo(.front)
        let to = GuidePoint(x: d.frames[3][.nose]!.x - 0.05, y: d.frames[3][.nose]!.y + 0.02)
        let e = StudioDemo.move(d, frame: 3, joint: .nose, to: to, spread: .loop)
        for (a, b) in zip(d.frames, e.frames) {
            #expect(abs(b[.nose]!.x - a[.nose]!.x + 0.05) < 1e-12 && abs(b[.nose]!.y - a[.nose]!.y - 0.02) < 1e-12)
        }
    }

    @Test func sideViewMovesTheTwin() {
        let d = demo(.side)
        let to = GuidePoint(x: 0.9, y: 0.9)
        let e = StudioDemo.move(d, frame: 2, joint: .rightElbow, to: to, spread: .frame)
        #expect(e.frames[2][.rightElbow] == to)
        let delta = (to.x - d.frames[2][.rightElbow]!.x, to.y - d.frames[2][.rightElbow]!.y)
        #expect(abs(e.frames[2][.leftElbow]!.x - d.frames[2][.leftElbow]!.x - delta.0) < 1e-12)
        #expect(abs(e.frames[2][.leftElbow]!.y - d.frames[2][.leftElbow]!.y - delta.1) < 1e-12)
        // front view: the twin stays
        let f = StudioDemo.move(demo(.front), frame: 2, joint: .rightElbow, to: to, spread: .frame)
        #expect(f.frames[2][.leftElbow] == demo(.front).frames[2][.leftElbow])
    }

    @Test func speedIsBounded() {
        #expect(StudioDemo.withFrameMs(demo(), 10).frameMs == 50)
        #expect(StudioDemo.withFrameMs(demo(), 500).frameMs == 200)
        #expect(StudioDemo.withFrameMs(demo(), 134).frameMs == 130)
        #expect(StudioDemo.withFrameMs(demo(), 135).frameMs == 140)
    }

    @Test func undoReturnsToThePreviousState() {
        let d = demo()
        var ed = DemoEditor(d)
        #expect(!ed.canUndo)
        ed.move(frame: 0, joint: .nose, to: GuidePoint(x: 0.5, y: 0.5), spread: .near)
        ed.setFrameMs(150)
        #expect(ed.demo.frameMs == 150 && ed.canUndo)
        ed.undo()
        #expect(ed.demo.frameMs == 100 && ed.demo != d)
        ed.undo()
        #expect(ed.demo == d && !ed.canUndo)
        // at most 20 steps back
        for i in 0..<25 { ed.move(frame: i % 12, joint: .nose, to: GuidePoint(x: 0.4, y: 0.01 * Double(i)), spread: .frame) }
        var n = 0
        while ed.canUndo { ed.undo(); n += 1 }
        #expect(n == 20)
    }
}
