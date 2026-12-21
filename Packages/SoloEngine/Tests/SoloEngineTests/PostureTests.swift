import Foundation
import Testing
@testable import SoloEngine
import SoloEngineTesting

// specs/07: AC-7.1, AC-7.2, AC-7.3, AC-7.5, AC-7.7.

private func front(_ edit: (inout PostureBody.Front) -> Void = { _ in }, tilt: Double = 0, camera: Double = 0) -> [PostureMeasure: Double] {
    var b = PostureBody.Front()
    edit(&b)
    return PostureMath.measures(PostureBody.front(b, cameraTiltDeg: camera), view: .front, tiltDeg: tilt)
}
private func side(_ edit: (inout PostureBody.Side) -> Void) -> [PostureMeasure: Double] {
    var b = PostureBody.Side()
    edit(&b)
    return PostureMath.measures(PostureBody.side(b), view: .side)
}
private func near(_ v: Double?, _ want: Double, _ m: PostureMeasure, sourceLocation: SourceLocation = #_sourceLocation) {
    #expect(v.map { Swift.abs($0 - want) <= m.tolerance / 2 } == true, "\(m): \(v ?? .nan) vs \(want)", sourceLocation: sourceLocation)
}

@Suite("AC-7.1, AC-7.5, AC-7.7: posture measures") struct PostureMeasureTests {
    @Test func frontMeasuresMatchTheSyntheticBody() {
        let level = front()
        for m in PostureMeasure.of(.front) { near(level[m], 0, m) }
        near(front { $0.shoulderTiltDeg = 3 }[.shoulderTilt], 3, .shoulderTilt)
        near(front { $0.shoulderTiltDeg = -5 }[.shoulderTilt], 5, .shoulderTilt)
        near(front { $0.hipTiltDeg = 4.5 }[.hipTilt], 4.5, .hipTilt)
        near(front { $0.eyeTiltDeg = 7 }[.headTilt], 7, .headTilt)
        near(front { $0.headShift = 0.08 }[.headShift], 0.08, .headShift)
        near(front { $0.kneeIn = 0.05 }[.kneeInward], 0.05, .kneeInward)
        // a tilted shoulder line does not move the other measures
        let t = front { $0.shoulderTiltDeg = 4 }
        near(t[.hipTilt], 0, .hipTilt)
        near(t[.headTilt], 0, .headTilt)
    }

    @Test func theAspectDoesNotChangeAngles() {
        var b = PostureBody.Front()
        b.shoulderTiltDeg = 3
        for aspect in [9.0 / 16.0, 3.0 / 4.0, 1.0] {
            near(PostureMath.measures(PostureBody.front(b, aspect: aspect), view: .front)[.shoulderTilt], 3, .shoulderTilt)
        }
    }

    @Test func sideMeasuresMatchTheSyntheticBody() {
        let upright = side { _ in }
        for m in PostureMeasure.of(.side) { near(upright[m], 0, m) }
        near(side { $0.headForward = 0.15 }[.headForward], 0.15, .headForward)
        let lean = side { $0.trunkLeanDeg = 8 }
        near(lean[.trunkLean], 8, .trunkLean)
        near(lean[.shoulderForward], sin(8 * .pi / 180), .shoulderForward)
        near(side { $0.kneeBack = 0.03 }[.kneeLock], 0.03, .kneeLock)
    }

    /// AC-7.7: the forward direction comes from the nose; facing left or right gives the same result.
    @Test func facingLeftOrRightIsTheSame() {
        let set: (inout PostureBody.Side) -> Void = { $0.headForward = 0.12; $0.trunkLeanDeg = 6; $0.kneeBack = 0.025 }
        let r = side(set)
        let l = side { set(&$0); $0.facingRight = false }
        for m in PostureMeasure.of(.side) { #expect(Swift.abs(r[m]! - l[m]!) < 1e-9, "\(m)") }
        #expect(r[.headForward]! > 0.1)
    }

    /// AC-7.7: only a knee behind the hip–ankle line counts.
    @Test func aBentKneeIsNotALock() {
        #expect(side { $0.kneeBack = -0.05 }[.kneeLock] == 0)
        #expect(side { $0.kneeBack = 0.05 }[.kneeLock]! > 0.04)
    }

    /// AC-7.5: a phone turned 5° is corrected to within 0.5°.
    @Test func thePhoneTiltIsCorrected() {
        let uncorrected = front({ $0.shoulderTiltDeg = 0 }, camera: 5)[.shoulderTilt]!
        #expect(uncorrected > 4)
        #expect(Swift.abs(front({ $0.shoulderTiltDeg = 0 }, tilt: 5, camera: 5)[.shoulderTilt]!) <= 0.5)
        #expect(Swift.abs(front({ $0.shoulderTiltDeg = 3 }, tilt: 5, camera: 5)[.shoulderTilt]! - 3) <= 0.5)
        #expect(Swift.abs(front({ $0.shoulderTiltDeg = 0 }, tilt: -5, camera: -5)[.shoulderTilt]!) <= 0.5)
    }
}

@Suite("AC-7.2, AC-7.3, AC-7.7: posture window, repeatability, bands") struct PostureFlowTests {
    /// 30 fps samples from `make(t)`.
    func run(_ w: inout PostureWindow, ms: Double, from: Double = 0, _ make: (Double) -> PostureSample) {
        var t = from
        while t <= from + ms {
            w.push(make(t))
            t += 1000.0 / 30
        }
    }
    func still(_ t: Double) -> PostureSample {
        var b = PostureBody.Front()
        b.shoulderTiltDeg = 3
        return PostureSample(frame: PostureBody.front(b, t: t))
    }

    @Test func aStillBodyIsMeasuredAfterTheWait() {
        var w = PostureWindow(view: .front)
        run(&w, ms: 2900, still)
        guard case .waiting(let p) = w.phase else { Issue.record("waiting \(w.phase)"); return }
        #expect(p > 0.9)
        run(&w, ms: 3300, from: 2933, still)
        guard case .done(let r) = w.phase else { Issue.record("done \(w.phase)"); return }
        #expect(r.quality == 1)
        near(r.values[.shoulderTilt], 3, .shoulderTilt)
    }

    /// AC-7.2: moving, partly seen and wrong-view sequences measure nothing.
    @Test func theGateStopsBadSequences() {
        var moving = PostureWindow(view: .front)
        run(&moving, ms: 8000) { t in PostureSample(frame: PostureBody.front(.init(), t: t, jitter: 0.02 * sin(t / 80))) }
        #expect(moving.phase == .waiting(progress: 0) && moving.lastIssue == .moving)

        var hidden = PostureWindow(view: .front)
        run(&hidden, ms: 8000) { t in
            var f = PostureBody.front(.init(), t: t)
            f.image[LandmarkName.leftAnkle.index].visibility = 0.2
            return PostureSample(frame: f)
        }
        #expect(hidden.phase == .waiting(progress: 0) && hidden.lastIssue == .notVisible)

        var wrong = PostureWindow(view: .front)
        run(&wrong, ms: 8000) { t in PostureSample(frame: PostureBody.side(.init(), t: t)) }
        #expect(wrong.lastIssue != nil && { if case .waiting = wrong.phase { true } else { false } }())

        var crowd = PostureWindow(view: .front)
        run(&crowd, ms: 8000) { t in PostureSample(frame: PostureBody.front(.init(), t: t), ambiguousPerson: true) }
        #expect(crowd.lastIssue == .ambiguousPerson)
    }

    /// Under 80 % passing frames in the window: measure again.
    @Test func aPoorWindowIsRetried() {
        var w = PostureWindow(view: .front)
        run(&w, ms: 3100, still)
        var n = 0
        run(&w, ms: 3300, from: 3133) { t in
            n += 1
            var s = still(t)
            if n % 3 == 0 { s.frame.image[LandmarkName.nose.index].visibility = 0.1 }
            return s
        }
        #expect(w.phase == .retry)
    }

    @Test func bandBoundsAreInclusiveBelow() {
        #expect(PostureBand(.shoulderTilt, 1.99) == .balanced)
        #expect(PostureBand(.shoulderTilt, 2.0) == .mild)
        #expect(PostureBand(.shoulderTilt, 4.0) == .mild)
        #expect(PostureBand(.shoulderTilt, 4.01) == .marked)
        #expect(PostureBand(.headForward, 0.2) == .mild && PostureBand(.headForward, 0.21) == .marked)
        #expect(PostureBand(.kneeLock, nil) == .unclear && PostureBand(.kneeLock, .nan) == .unclear)
    }

    func runFront(_ shoulder: Double, _ head: Double = 0) -> PostureRun {
        PostureRun(view: .front, values: [.shoulderTilt: shoulder, .hipTilt: 0, .headTilt: head, .headShift: 0.01, .kneeInward: 0], quality: 0.9)
    }

    /// AC-7.3: apart twice → a third; still apart → "belirsiz", no flag.
    @Test func repeatability() {
        #expect(PostureAssessor.resolveFront([runFront(5)]) == .needsAnother)
        guard case .resolved(let agree) = PostureAssessor.resolveFront([runFront(5), runFront(6)]) else { Issue.record("agree"); return }
        #expect(agree[.shoulderTilt] == 5.5)
        #expect(PostureAssessor.resolveFront([runFront(5), runFront(7)]) == .needsAnother)
        guard case .resolved(let third) = PostureAssessor.resolveFront([runFront(5), runFront(7.5), runFront(6.8)]) else { Issue.record("third"); return }
        #expect(Swift.abs((third[.shoulderTilt] ?? nil)! - 7.15) < 1e-9)
        guard case .resolved(let apart) = PostureAssessor.resolveFront([runFront(1), runFront(5), runFront(9)]) else { Issue.record("apart"); return }
        #expect(apart[.shoulderTilt] == .some(nil))
        let r = PostureAssessor.result(front: apart, side: nil, quality: 0.9)
        #expect(r.bands[.shoulderTilt] == .unclear && !r.flags.contains(.shoulderTilt))
        #expect(r.bands[.headForward] == .unclear)
    }

    @Test func onlyMarkedFlaggingMeasuresFlag() {
        guard case .resolved(let f) = PostureAssessor.resolveFront([runFront(5, 8), runFront(5, 8)]) else { Issue.record("front"); return }
        let side = PostureRun(view: .side, values: [.headForward: 0.25, .shoulderForward: 0.1, .trunkLean: 12, .kneeLock: 0.01], quality: 0.85)
        let r = PostureAssessor.result(front: f, side: side, quality: 0.85)
        #expect(r.flags == [.shoulderTilt, .headForward])  // head_tilt and trunk_lean are marked but information only
        #expect(r.bands[.headTilt] == .marked && r.bands[.trunkLean] == .marked && r.bands[.shoulderForward] == .mild)
    }
}
