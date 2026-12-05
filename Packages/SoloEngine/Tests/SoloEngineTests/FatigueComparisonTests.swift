import Testing
@testable import SoloEngine

// specs/06 "Dinç ve yorgun karşılaştırması" (AC-6.13): reflex sets before the first conditioning block against those after the last.

@Suite struct FatigueComparisonTests {
    let warmup = Block.warmup(steps: [])
    let reflex = Block.reflex(catalogId: "muay_thai", level: .fixed(1), cues: 4, restSec: 0, sets: 1)
    func conditioning(_ id: String) -> Block {
        .conditioning(exerciseId: id, sets: 1, reps: 10, durationSec: nil, restSec: 0, mode: .lenient)
    }

    func trial(_ r: ReflexResult, _ rt: Double?) -> ReflexTrialRecord {
        ReflexTrialRecord(index: 0, comboId: nil, comboIndex: nil, strikeId: "jab", isFeint: false, cueAt: 0, result: r,
                          responseExerciseId: nil, preferred: nil, reactionMs: rt, rtApproximate: false, faults: [])
    }

    @Test func freshAgainstFatigued() throws {
        let blocks = [warmup, reflex, conditioning("squat"), conditioning("pushup"), reflex, Block.guided(steps: [])]
        let fresh = [trial(.correct, 380), trial(.correct, 360), trial(.correct, 400), trial(.missed, nil)]
        let tired = [trial(.correct, 450), trial(.wrong, 500), trial(.missed, nil), trial(.correct, 430)]
        let c = try #require(ReflexFatigueComparison.compare(blocks: blocks, sets: [(1, fresh), (4, tired)]))
        #expect(c.fresh == .init(hits: 3, total: 4, medianRtMs: 380))
        #expect(c.tired == .init(hits: 2, total: 4, medianRtMs: 450))
        #expect(c.hitPointsChange == -25 && c.rtChangeMs == 70)
    }

    @Test func noComparisonWithoutReflexOnBothSides() {
        // "Hızlı karma": reflex only before conditioning
        let blocks = [warmup, reflex, conditioning("squat"), Block.guided(steps: [])]
        #expect(ReflexFatigueComparison.compare(blocks: blocks, sets: [(1, [trial(.correct, 300)])]) == nil)
        // no conditioning at all
        #expect(ReflexFatigueComparison.compare(blocks: [reflex, reflex], sets: [(0, [trial(.correct, 300)]), (1, [trial(.correct, 300)])]) == nil)
        // the fatigued set was left before any trial
        let both = [reflex, conditioning("squat"), reflex]
        #expect(ReflexFatigueComparison.compare(blocks: both, sets: [(0, [trial(.correct, 300)]), (2, [])]) == nil)
    }

    @Test func aSideWithoutReactionTimesHasNoRtChange() throws {
        let blocks = [reflex, conditioning("squat"), reflex]
        let c = try #require(ReflexFatigueComparison.compare(blocks: blocks, sets: [(0, [trial(.correct, 300)]), (2, [trial(.missed, nil)])]))
        #expect(c.tired.medianRtMs == nil && c.rtChangeMs == nil && c.hitPointsChange == -100)
    }

    /// Reflex sets between two conditioning blocks belong to neither side.
    @Test func onlyBeforeTheFirstAndAfterTheLastConditioning() throws {
        let blocks = [reflex, conditioning("squat"), reflex, conditioning("pushup"), reflex]
        let c = try #require(ReflexFatigueComparison.compare(blocks: blocks, sets: [(0, [trial(.correct, 300)]), (2, [trial(.missed, nil)]),
                                                                                   (4, [trial(.correct, 340)])]))
        #expect(c.fresh.total == 1 && c.tired.total == 1 && c.hitPointsChange == 0 && c.rtChangeMs == 40)
    }
}
