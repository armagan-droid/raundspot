import Foundation
import Testing
@testable import SoloEngine

// AC-6.15: hold sets (specs/06 "Tutuş seti").

private func w(_ blocks: [Block], timedRounds: [ClosedRange<Int>] = []) -> Workout {
    Workout(id: "w", name: LocalizedText(tr: "w", en: "w"), estimatedMinutes: 5, blocks: blocks, timedRounds: timedRounds)
}
private func plank(sets: Int = 1, sec: Int? = nil) -> Block {
    .conditioning(exerciseId: "plank", sets: sets, reps: nil, durationSec: sec, restSec: 10, mode: .lenient)
}
private let targets = ["plank": 10_000]

private func holds(_ d: Driver) -> [(ms: Int, faults: [String])] {
    d.records.compactMap { if case .rep(_, _, let o, let f, let ms, let c) = $0, o == .valid, c { (ms, f) } else { nil } }
}
private func sets(_ d: Driver) -> [(valid: Int, attempts: Int, target: Int?, below: Bool)] {
    d.records.compactMap { if case .set(_, _, _, let v, _, let a, let t, let b, _) = $0 { (v, a, t, b) } else { nil } }
}

@Suite("AC-6.15: hold sets") struct HoldSessionTests {
    @Test func theSetEndsWhenTheHeldTimeReachesTheTemplateTarget() {
        var d = Driver(w([plank()]), holds: targets)
        d.begin()
        d.countdown()
        d.engine(.holdStarted)
        #expect(d.spoken.last == "hold.started" && d.m.isHolding)
        d.wait(4000)
        d.engine(.holdEnded(heldMs: 3800, faults: ["hip_sag"]))
        #expect(d.spoken.last == "hold.broken" && !d.m.isHolding)
        d.wait(2000)
        #expect(d.state == .active && abs(d.m.heldMs - 3800) < 1)
        d.engine(.holdStarted)
        d.wait(6100)
        #expect(d.state == .active)
        d.wait(100)
        // 3800 + 6200 ≥ 10 000: the hold in progress ends the set and is recorded at its time so far
        #expect(d.state == .sessionDone)
        #expect(holds(d).map(\.ms) == [3800, 6200] && holds(d).first?.faults == ["hip_sag"])
        #expect(sets(d).count == 1 && sets(d)[0].valid == 0 && sets(d)[0].attempts == 0 && sets(d)[0].target == nil && !sets(d)[0].below)
    }

    @Test func theBlocksDurationOverridesTheTarget() {
        var d = Driver(w([plank(sec: 5)]), holds: targets)
        d.begin()
        d.countdown()
        d.engine(.holdStarted)
        d.wait(4900)
        #expect(d.state == .active)
        d.wait(200)
        #expect(d.state == .sessionDone && holds(d).map(\.ms) == [5000])
    }

    @Test func withoutAHoldItAsksAfterTenSecondsAndEndsBelowTargetAfterTwenty() {
        var d = Driver(w([plank()]), holds: targets)
        d.begin()
        d.countdown()
        d.wait(10_000)
        #expect(d.state == .confirm)
        d.wait(10_000)
        #expect(d.state == .sessionDone && sets(d).map(\.below) == [true] && holds(d).isEmpty)
    }

    @Test func holdingKeepsTheIdleClockOff() {
        var d = Driver(w([plank(sec: 60)]), holds: targets)
        d.begin()
        d.countdown()
        d.engine(.holdStarted)
        d.wait(30_000)
        #expect(d.state == .active && abs(d.m.heldMs - 30_000) < 1)
    }

    @Test func endingTheSetByHandRecordsTheHoldInProgressBelowTarget() {
        var d = Driver(w([plank()]), holds: targets)
        d.begin()
        d.countdown()
        d.engine(.holdStarted)
        d.wait(3000)
        d.user(.endSet)
        #expect(holds(d).map(\.ms) == [3000] && sets(d).map(\.below) == [true])
    }

    @Test func aPauseEndsTheHoldAndALateHoldEndedIsIgnored() {
        var d = Driver(w([plank()]), holds: targets)
        d.begin()
        d.countdown()
        d.engine(.holdStarted)
        d.wait(2000)
        d.user(.pause)
        #expect(holds(d).map(\.ms) == [2000] && !d.m.isHolding)
        d.engine(.holdEnded(heldMs: 2500, faults: []))
        #expect(holds(d).count == 1)
        d.user(.resume)
        d.wait(3000)
        d.engine(.holdStarted)
        d.wait(8000)
        #expect(d.state == .sessionDone && holds(d).map(\.ms) == [2000, 8000])
    }

    /// In a `roundTimer` circuit the round's clock ends the hold block; the held time is still recorded.
    @Test func aTimedRoundEndsTheHoldOnTheWallClock() {
        var d = Driver(w([plank(sec: 20), plank(sec: 20)], timedRounds: [0...1]), holds: targets)
        d.begin()
        d.countdown()
        d.engine(.holdStarted)
        d.wait(5000)
        d.engine(.holdEnded(heldMs: 5000, faults: []))
        d.wait(15_100)
        #expect(d.m.s.blockIndex == 1 && holds(d).map(\.ms) == [5000])
    }

    /// Reps blocks are untouched: a template that is not a hold counts reps as before.
    @Test func repTemplatesIgnoreHoldEvents() {
        var d = Driver(w([.conditioning(exerciseId: "squat", sets: 1, reps: 2, durationSec: nil, restSec: 0, mode: .lenient)]), holds: targets)
        d.begin()
        d.countdown()
        d.engine(.holdStarted)
        d.rep()
        d.rep()
        #expect(d.state == .sessionDone && !d.spoken.contains("hold.started"))
    }
}
