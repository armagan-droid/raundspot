import Foundation
import Testing
@testable import SoloEngine
import SoloEngineTesting

// specs/07 AC-7.8: the window must finish on data like Vision's, not only on a perfect body.

/// A person at 2.5 m (torso 14 % of the image), with per-joint noise and a slow sway of 1 % of the torso.
private struct Realistic {
    let rng: SeededRandom
    var scale = 0.56
    var noise = 0.002

    func callAsFunction(_ f: Frame) -> Frame {
        var f = f
        let sway = 0.01 * 0.14 * sin(f.t / 1000 * 2 * .pi * 0.4)
        for i in f.image.indices where !f.image[i].isMissing {
            let l = f.image[i]
            f.image[i].x = 0.5 + (l.x - 0.5) * scale + (sway + rng.gaussian(noise)) / f.imageAspect
            f.image[i].y = 0.5 + (l.y - 0.5) * scale + rng.gaussian(noise)
        }
        return f
    }
}

@Suite("AC-7.8: posture window on realistic data") struct PostureRealisticTests {
    func run(_ w: inout PostureWindow, ms: Double, from: Double = 0, _ make: (Double) -> Frame) {
        var t = from
        while t <= from + ms { w.push(PostureSample(frame: make(t))); t += 1000.0 / 30 }
    }

    @Test(arguments: [1, 7, 42]) func aStandingPersonIsMeasuredFromTheFront(_ seed: Int) {
        let real = Realistic(rng: SeededRandom(seed: seed))
        var b = PostureBody.Front()
        b.shoulderTiltDeg = 5
        var w = PostureWindow(view: .front)
        run(&w, ms: 8000) { real(PostureBody.front(b, t: $0)) }
        guard case .done(let r) = w.phase else { Issue.record("\(w.phase) \(String(describing: w.lastIssue))"); return }
        #expect(Swift.abs((r.values[.shoulderTilt] ?? .nan) - 5) <= 1.5)
    }

    /// Vision may give no joints at all for the far side: `FrameMapper` writes them as (0, 0) with visibility 0.
    @Test(arguments: [true, false]) func theSideIsMeasuredEvenWithoutTheFarJoints(_ farMissing: Bool) {
        let real = Realistic(rng: SeededRandom(seed: 3))
        var b = PostureBody.Side()
        b.headForward = 0.15
        var w = PostureWindow(view: .side)
        run(&w, ms: 8000) { t in
            var f = real(PostureBody.side(b, t: t))
            if farMissing {
                for n in [LandmarkName.rightShoulder, .rightHip, .rightKnee, .rightAnkle, .rightEar, .rightEye] {
                    f.image[n.index] = Landmark(x: 0, y: 0, z: 0, visibility: 0)
                }
            }
            return f
        }
        guard case .done(let r) = w.phase else { Issue.record("\(w.phase) \(String(describing: w.lastIssue))"); return }
        #expect(Swift.abs((r.values[.headForward] ?? .nan) - 0.15) <= 0.04)
    }

    @Test func theFrontIsNotTheSide() {
        let real = Realistic(rng: SeededRandom(seed: 5))
        var side = PostureWindow(view: .side)
        run(&side, ms: 8000) { real(PostureBody.front(.init(), t: $0)) }
        #expect(side.lastIssue == .wrongView && side.phase == .waiting(progress: 0))
        var front = PostureWindow(view: .front)
        run(&front, ms: 8000) { real(PostureBody.side(.init(), t: $0)) }
        #expect(front.lastIssue == .wrongView && front.phase == .waiting(progress: 0))
    }

    @Test func aShortDropoutDoesNotRestartTheWaitButALongOneDoes() {
        func hidden(_ t: Double) -> Frame {
            var f = PostureBody.front(.init(), t: t)
            f.image[LandmarkName.leftAnkle.index].visibility = 0
            return f
        }
        var short = PostureWindow(view: .front), long = PostureWindow(view: .front)
        run(&short, ms: 3300) { (1500..<1800).contains($0) ? hidden($0) : PostureBody.front(.init(), t: $0) }
        #expect({ if case .measuring = short.phase { true } else { false } }(), "\(short.phase)")
        run(&long, ms: 3300) { (1500..<2300).contains($0) ? hidden($0) : PostureBody.front(.init(), t: $0) }
        #expect({ if case .waiting = long.phase { true } else { false } }(), "\(long.phase)")
    }

    /// No person, or two: the window says so, and a person who leaves while being measured is measured again.
    @Test func framesWithoutAPersonCount() {
        var w = PostureWindow(view: .front)
        w.pushNoPerson(t: 0, ambiguous: false)
        #expect(w.lastIssue == .notVisible)
        w.pushNoPerson(t: 33, ambiguous: true)
        #expect(w.lastIssue == .ambiguousPerson)
        run(&w, ms: 3200, from: 66) { PostureBody.front(.init(), t: $0) }
        #expect({ if case .measuring = w.phase { true } else { false } }())
        var t = 3300.0
        while t < 6700 { w.pushNoPerson(t: t, ambiguous: false); t += 33 }
        #expect(w.phase == .retry)
    }

    /// The phone is still in the hand when the window opens: each frame uses the tilt of its moment.
    @Test func theTiltFollowsThePhone() {
        var w = PostureWindow(view: .front, tiltDeg: 30)
        w.tiltDeg = 5
        run(&w, ms: 6300) { PostureBody.front(.init(), t: $0, cameraTiltDeg: 5) }
        guard case .done(let r) = w.phase else { Issue.record("\(w.phase)"); return }
        #expect((r.values[.shoulderTilt] ?? .nan) <= 0.5)
    }
}
