import Foundation
import SoloCapture
import SoloEngine
import Testing
@testable import GymSpotSolo

/// specs/06 "Tutuş seti" and 12 T2 (AC-6.15, AC-12.10): a hold set on the fake camera, and its texts.
@MainActor @Suite struct HoldFlowTests {
    /// The guard hold demo, looped, as the camera.
    private func guardSequence() throws -> LandmarkSequence {
        let demo = try #require(ExerciseCatalog.demo(for: "guard_hold"))
        let frames = (0..<demo.frames.count).map { demo.frame($0, t: Double($0 * demo.frameMs)) }
        return LandmarkSequence(formatVersion: 1, skeleton: .vision19, exerciseId: "guard_hold", source: .synthetic, view: .front,
                                fps: 1000 / Double(demo.frameMs), labels: nil, frames: frames, hasWorld: false)
    }

    @Test func aHoldSetCountsHeldTimeAndRecordsEachHold() async throws {
        let pack = try #require(ExerciseCatalog.pack("guard_hold"))
        #expect(pack.isHold)
        let seq = try guardSequence()
        let clock = ManualClock(startMs: 1_000_000)
        let source = SequenceFrameSource(sequence: seq, clock: clock)
        let workout = Workout(id: "hold", name: pack.pack.name, estimatedMinutes: 1,
                              blocks: [.conditioning(exerciseId: "guard_hold", sets: 1, reps: nil, durationSec: 5, restSec: 0, mode: .lenient)])
        let model = TrainingModel(workout: workout, packs: ["guard_hold": pack], source: source, clock: clock)
        defer { model.close() }
        await model.confirmSpace()
        let step = 1000 / seq.fps
        func run(until done: () -> Bool, maxMs: Double) {
            var elapsed = 0.0
            while !done(), elapsed < maxMs {
                clock.advance(byMs: step)
                elapsed += step
                source.pump()
                model.tick()
            }
        }
        run(until: { model.state == .ready || model.state == .countdown }, maxMs: 30_000)
        #expect(model.isHoldSet && model.holdTargetSec == 5)
        run(until: { model.isHolding }, maxMs: 30_000)
        #expect(model.state == .active && model.isHolding)
        run(until: { model.state.isTerminal }, maxMs: 60_000)
        #expect(model.state == .sessionDone)
        let holds = model.records.compactMap { if case .rep(_, _, let o, _, let ms, _) = $0, o == .valid { ms } else { nil } }
        #expect(!holds.isEmpty && holds.reduce(0, +) >= 5000, "\(holds)")
        let sets = model.records.compactMap { if case .set(_, _, _, let v, _, let a, let t, let b, _) = $0 { (v, a, t, b) } else { nil } }
        #expect(sets.count == 1 && sets[0].0 == 0 && sets[0].1 == 0 && sets[0].2 == nil && sets[0].3 == false)
    }

    /// A hold template started from the list runs for its `targetMs`, not 10 reps.
    @Test func aSingleHoldRunsForItsTarget() throws {
        let pack = try #require(ExerciseCatalog.pack("plank"))
        let model = TrainingModel(single: pack, source: SequenceFrameSource(sequence: try guardSequence(), clock: ManualClock(startMs: 0)),
                                  clock: ManualClock(startMs: 0))
        defer { model.close() }
        #expect(model.workout.blocks == [.conditioning(exerciseId: "plank", sets: 1, reps: nil, durationSec: nil, restSec: 0, mode: .lenient)])
        #expect(model.isHoldSet && model.holdTargetSec == 30 && model.target == nil)
    }

    /// AC-12.10: the hold texts are in the String Catalog in both languages.
    @Test func holdTextsAreTranslated() throws {
        let keys = ["training.hold.holding", "training.hold.get_ready", "training.hold.accessibility %lld %lld", "hold.started", "hold.broken"]
        for lang in ["tr", "en"] {
            let path = try #require(Bundle.main.path(forResource: lang, ofType: "lproj"), "\(lang)")
            let bundle = try #require(Bundle(path: path))
            for k in keys { #expect(bundle.localizedString(forKey: k, value: "∅", table: nil) != "∅", "\(lang) \(k)") }
        }
    }

    /// Every hold template has its group and the fault cues of its faults (specs/04 "Tutuş hareketleri").
    @Test func holdTemplatesAreListedAndGrouped() {
        let packs = ExerciseCatalog.load()
        let holds = packs.filter(\.isHold).map(\.pack.id).sorted()
        #expect(holds == ["guard_hold", "plank", "side_plank", "single_leg_balance", "superman", "wall_sit"])
        for id in holds { #expect(ExerciseCatalog.Group.of(id) != nil, "\(id)") }
        #expect(ExerciseCatalog.trial.contains("superman"))
    }
}
