import Foundation

/// Fresh against fatigued reflex (specs/06 "Dinç ve yorgun karşılaştırması"): the reflex sets before the session's first
/// conditioning block against those after its last. Numbers only, no comment (AC-6.13).
public struct ReflexFatigueComparison: Sendable, Equatable {
    public struct Side: Sendable, Equatable {
        public var hits: Int
        public var total: Int
        public var medianRtMs: Double?

        public init(hits: Int, total: Int, medianRtMs: Double?) {
            self.hits = hits
            self.total = total
            self.medianRtMs = medianRtMs
        }

        init(_ trials: [ReflexTrialRecord]) {
            let s = ReflexSetSummary(trials)
            self.init(hits: s.hits, total: s.total, medianRtMs: s.medianRtMs)
        }

        var rate: Double { Double(hits) / Double(total) }
    }

    public var fresh: Side
    public var tired: Side
    /// Fatigued hit rate − fresh, in percentage points, rounded.
    public var hitPointsChange: Int
    /// Fatigued median RT − fresh (ms, rounded); nil when either side has none.
    public var rtChangeMs: Int?

    public init(fresh: Side, tired: Side, hitPointsChange: Int, rtChangeMs: Int?) {
        self.fresh = fresh
        self.tired = tired
        self.hitPointsChange = hitPointsChange
        self.rtChangeMs = rtChangeMs
    }

    /// - Parameter sets: each reflex set's block index and its trials, in order.
    public static func compare(blocks: [Block], sets: [(blockIndex: Int, trials: [ReflexTrialRecord])]) -> ReflexFatigueComparison? {
        let conditioning = blocks.indices.filter { if case .conditioning = blocks[$0] { true } else { false } }
        guard let first = conditioning.first, let last = conditioning.last else { return nil }
        let before = sets.filter { $0.blockIndex < first }.flatMap(\.trials)
        let after = sets.filter { $0.blockIndex > last }.flatMap(\.trials)
        guard !before.isEmpty, !after.isEmpty else { return nil }
        let fresh = Side(before), tired = Side(after)
        let rt = fresh.medianRtMs.flatMap { f in tired.medianRtMs.map { Int(($0 - f).rounded()) } }
        return ReflexFatigueComparison(fresh: fresh, tired: tired, hitPointsChange: Int(((tired.rate - fresh.rate) * 100).rounded()),
                                       rtChangeMs: rt)
    }
}
