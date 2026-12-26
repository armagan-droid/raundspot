import Foundation

// specs/06 Bölüm 5 "VKİ sihirbazı": a workout from height, weight, level,
// focus and duration. Pure and deterministic; the rules are data
// (`exercises/programs/wizard.json`).

public enum WizardFocus: String, CaseIterable, Sendable, Equatable { case fullBody = "full_body", lower, upperCore = "upper_core", cardio }
public enum WizardLevel: String, CaseIterable, Sendable, Equatable { case beginner, intermediate, advanced }

public struct WizardInput: Sendable, Equatable {
    public var heightCm: Double
    public var weightKg: Double
    public var level: WizardLevel
    public var focus: WizardFocus
    public var minutes: Int
    /// What the user has; empty: bodyweight only (AC-6.18).
    public var equipment: Set<Equipment.Kind>

    public init(heightCm: Double, weightKg: Double, level: WizardLevel, focus: WizardFocus, minutes: Int, equipment: Set<Equipment.Kind> = []) {
        self.heightCm = heightCm
        self.weightKg = weightKg
        self.level = level
        self.focus = focus
        self.minutes = minutes
        self.equipment = equipment
    }

    public static let heights = 120.0...230.0
    public static let weights = 30.0...250.0
    public static let durations = [15, 20, 30]

    public var isValid: Bool { Self.heights.contains(heightCm) && Self.weights.contains(weightKg) && Self.durations.contains(minutes) }

    /// kg / m², one decimal.
    public var bmi: Double { WorkoutWizard.bmi(heightCm: heightCm, weightKg: weightKg) }
}

/// What the BMI changes (specs/06 table): impact, then volume.
public enum WizardImpact: String, Sendable, Equatable { case normal, moderate, low }

public struct WizardConfig: Sendable, Equatable {
    public struct Volume: Sendable, Equatable {
        public var sets: Int
        public var reps: Int
        public var holdSec: Int
        public var restSec: Int
    }

    /// `high` and `floor_transfer` tags by exercise id.
    public var impact: [String: Set<String>]
    public var levels: [WizardLevel: Volume]
    public var moves: [Int: Int]
    public var pools: [String: [String]]
    public var focus: [WizardFocus: [String]]

    public static func parse(_ json: JSONValue) throws(Workout.ParseError) -> WizardConfig {
        func fail(_ p: String) -> Workout.ParseError { Workout.ParseError(path: p, message: "invalid") }
        guard json["formatVersion"]?.numberValue == 1 else { throw fail("formatVersion") }
        func ids(_ v: JSONValue?, _ p: String) throws(Workout.ParseError) -> [String] {
            guard let a = v?.arrayValue else { throw fail(p) }
            var out: [String] = []
            for x in a { guard let s = x.stringValue else { throw fail(p) }; out.append(s) }
            return out
        }
        var impact: [String: Set<String>] = [:]
        guard let imp = json["impact"]?.objectValue else { throw fail("impact") }
        for (tag, v) in imp.entries {
            guard ["high", "floor_transfer"].contains(tag) else { throw fail("impact.\(tag)") }
            for id in try ids(v, "impact.\(tag)") { impact[id, default: []].insert(tag) }
        }
        var levels: [WizardLevel: Volume] = [:]
        for l in WizardLevel.allCases {
            guard let o = json["levels"]?[l.rawValue], let s = o["sets"]?.numberValue, let r = o["reps"]?.numberValue,
                  let h = o["holdSec"]?.numberValue, let rest = o["restSec"]?.numberValue else { throw fail("levels.\(l.rawValue)") }
            levels[l] = Volume(sets: Int(s), reps: Int(r), holdSec: Int(h), restSec: Int(rest))
        }
        var moves: [Int: Int] = [:]
        for m in WizardInput.durations {
            guard let n = json["moves"]?["\(m)"]?.numberValue else { throw fail("moves.\(m)") }
            moves[m] = Int(n)
        }
        var pools: [String: [String]] = [:]
        guard let po = json["pools"]?.objectValue else { throw fail("pools") }
        for (k, v) in po.entries { pools[k] = try ids(v, "pools.\(k)") }
        var focus: [WizardFocus: [String]] = [:]
        for f in WizardFocus.allCases {
            let slots = try ids(json["focus"]?[f.rawValue], "focus.\(f.rawValue)")
            guard slots.count >= (moves.values.max() ?? 0), slots.allSatisfy({ pools[$0] != nil }) else { throw fail("focus.\(f.rawValue)") }
            focus[f] = slots
        }
        return WizardConfig(impact: impact, levels: levels, moves: moves, pools: pools, focus: focus)
    }
}

/// SplitMix64: the same seed gives the same picks on every platform.
struct WizardRandom {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
    mutating func index(_ n: Int) -> Int { Int(next() % UInt64(n)) }
}

public enum WorkoutWizard {
    public static func bmi(heightCm: Double, weightKg: Double) -> Double {
        let m = heightCm / 100
        return (weightKg / (m * m) * 10).rounded() / 10
    }

    public static func impact(bmi: Double) -> WizardImpact { bmi < 25 ? .normal : bmi < 30 ? .moderate : .low }

    /// The moves the impact rule leaves in.
    static func allowed(_ id: String, _ impact: WizardImpact, _ config: WizardConfig) -> Bool {
        let tags = config.impact[id] ?? []
        switch impact {
        case .normal: return true
        case .moderate: return !tags.contains("high")
        case .low: return !tags.contains("high") && !tags.contains("floor_transfer")
        }
    }

    /// The volume of a level after the BMI rule: × 0.75 reps and holds (to the lower limits), × 1.5 rest at low impact.
    static func volume(_ level: WizardLevel, _ impact: WizardImpact, _ config: WizardConfig) -> WizardConfig.Volume {
        var v = config.levels[level]!
        guard impact == .low else { return v }
        v.reps = max(UserWorkoutLimits.reps.lowerBound, Int((Double(v.reps) * 0.75).rounded(.down)))
        let step = UserWorkoutLimits.holdStep
        v.holdSec = max(UserWorkoutLimits.holdSec.lowerBound, Int((Double(v.holdSec) * 0.75 / Double(step)).rounded(.down)) * step)
        let rstep = UserWorkoutLimits.restStep
        v.restSec = min(UserWorkoutLimits.restSec.upperBound, Int((Double(v.restSec) * 1.5 / Double(rstep)).rounded(.up)) * rstep)
        return v
    }

    /// - Parameters:
    ///   - kinds: every template's block kind (technique, reps, hold).
    ///   - excluded: templates never picked ("ölçüm denemede", `ExerciseCatalog.trial`).
    ///   - equipment: the moves that need equipment, and which (specs/04).
    ///   - name: the workout's name for the focus and minutes.
    public static func generate(_ input: WizardInput, config: WizardConfig, kinds: [String: UserWorkoutItem.Kind], excluded: Set<String>,
                                equipment: [String: Equipment.Kind] = [:],
                                warmup: [GuidedStep], cooldown: [GuidedStep], seed: UInt64, id: String, name: String) throws -> Workout {
        let impact = impact(bmi: input.bmi)
        let v = volume(input.level, impact, config)
        var rng = WizardRandom(state: seed)
        let count = config.moves[input.minutes] ?? 4
        var picked: [String] = []
        func candidates(_ slot: String) -> [String] {
            let pool = (config.pools[slot] ?? []).filter {
                kinds[$0] != nil && !excluded.contains($0) && !picked.contains($0) && allowed($0, impact, config)
                    && (equipment[$0].map(input.equipment.contains) ?? true)
            }
            // what the user has comes first
            let equipped = pool.filter { equipment[$0] != nil }
            return equipped.isEmpty ? pool : equipped
        }
        var pushes = 0
        for slot in config.focus[input.focus]!.prefix(count) {
            var pool = candidates(slot)
            if slot == "push" {
                pushes += 1
                let pull = candidates("pull")
                if pushes % 2 == 0, !pull.isEmpty { pool = pull }
            }
            guard !pool.isEmpty else { continue }
            picked.append(pool[rng.index(pool.count)])
        }
        var items = picked.map { id -> UserWorkoutItem in
            let kind = kinds[id]!
            return UserWorkoutItem(exerciseId: id, kind: kind, sets: v.sets, reps: kind == .hold ? nil : v.reps,
                                   holdSec: kind == .hold ? v.holdSec : nil, restSec: v.restSec)
        }
        func make() throws -> Workout {
            try UserWorkout.build(id: id, name: name, items: items, warmup: warmup, cooldown: cooldown, lowImpact: impact == .low, kinds: kinds)
        }
        var w = try make()
        // fit the minutes: one set less per move from the last back (round after round), then drop the last move (two stay)
        var cursor = items.count - 1
        while w.estimatedMinutes > input.minutes {
            let order = (0..<items.count).map { (cursor - $0 + items.count) % items.count }
            if let i = order.first(where: { items[$0].sets > 1 }) {
                items[i].sets -= 1
                cursor = i - 1
            } else if items.count > 2 {
                items.removeLast()
            } else {
                break
            }
            w = try make()
        }
        return w
    }
}
