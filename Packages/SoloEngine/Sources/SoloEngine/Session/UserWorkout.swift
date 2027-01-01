import Foundation

// specs/06 Bölüm 5: workouts the user builds from the library, and the
// writer for the ready-made workout format (Bölüm 1) they are stored in.

public enum UserWorkoutLimits {
    public static let moves = 1...12
    public static let sets = 1...5
    public static let reps = 3...30
    public static let holdSec = 10...120
    public static let holdStep = 5
    public static let restSec = 0...120
    public static let restStep = 15
    public static let nameLength = 1...40
}

/// One move of a user workout.
public struct UserWorkoutItem: Sendable, Equatable, Hashable {
    public enum Kind: String, Sendable, Equatable, Hashable { case technique, reps, hold }

    public var exerciseId: String
    public var kind: Kind
    public var sets: Int
    /// `technique` and `reps` moves.
    public var reps: Int?
    /// `hold` moves.
    public var holdSec: Int?
    public var restSec: Int

    public init(exerciseId: String, kind: Kind, sets: Int, reps: Int? = nil, holdSec: Int? = nil, restSec: Int) {
        self.exerciseId = exerciseId
        self.kind = kind
        self.sets = sets
        self.reps = reps
        self.holdSec = holdSec
        self.restSec = restSec
    }

    /// The builder's defaults: 2 sets of 10 (or 30 s), 30 s rest.
    public static func defaults(_ exerciseId: String, kind: Kind) -> UserWorkoutItem {
        UserWorkoutItem(exerciseId: exerciseId, kind: kind, sets: 2, reps: kind == .hold ? nil : 10, holdSec: kind == .hold ? 30 : nil,
                        restSec: 30)
    }

    /// Seconds of work in one set (a rep is about 3 s).
    var workSec: Int { kind == .hold ? (holdSec ?? 0) : (reps ?? 0) * 3 }

    var block: Block {
        switch kind {
        case .technique: .technique(exerciseId: exerciseId, sets: sets, reps: reps ?? 0, restSec: restSec, mode: .lenient)
        case .reps: .conditioning(exerciseId: exerciseId, sets: sets, reps: reps, durationSec: nil, restSec: restSec, mode: .lenient)
        case .hold: .conditioning(exerciseId: exerciseId, sets: sets, reps: nil, durationSec: holdSec, restSec: restSec, mode: .lenient)
        }
    }
}

public struct UserWorkoutIssue: Error, Sendable, Equatable, CustomStringConvertible {
    public enum Code: String, Sendable, Equatable {
        case name, moveCount, sets, reps, holdSec, restSec, unknownExercise, kind
    }

    public var code: Code
    /// The move's index, for per-move issues.
    public var index: Int?
    public var description: String { index.map { "\(code.rawValue) at \($0)" } ?? code.rawValue }
}

public enum UserWorkout {
    /// The step of the standard warm-up a low-impact warm-up replaces, and its replacement (specs/06 Bölüm 5).
    public static let jumpStep = "warmup.light_jumps"
    public static let marchStep = "warmup.march"

    /// The block kind a template gets: technique templates, hold templates, the rest.
    public static func kind(isTechnique: Bool, isHold: Bool) -> UserWorkoutItem.Kind {
        isTechnique ? .technique : isHold ? .hold : .reps
    }

    /// Every issue of `items` and `name` against the limits; `kinds` is each known template's kind.
    public static func issues(name: String, items: [UserWorkoutItem], kinds: [String: UserWorkoutItem.Kind]) -> [UserWorkoutIssue] {
        var out: [UserWorkoutIssue] = []
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !UserWorkoutLimits.nameLength.contains(trimmed.count) { out.append(.init(code: .name)) }
        if !UserWorkoutLimits.moves.contains(items.count) { out.append(.init(code: .moveCount)) }
        for (i, item) in items.enumerated() {
            guard let kind = kinds[item.exerciseId] else {
                out.append(.init(code: .unknownExercise, index: i))
                continue
            }
            if kind != item.kind { out.append(.init(code: .kind, index: i)) }
            if !UserWorkoutLimits.sets.contains(item.sets) { out.append(.init(code: .sets, index: i)) }
            if item.kind == .hold {
                let s = item.holdSec ?? -1
                if item.reps != nil || !UserWorkoutLimits.holdSec.contains(s) || s % UserWorkoutLimits.holdStep != 0 {
                    out.append(.init(code: .holdSec, index: i))
                }
            } else if item.holdSec != nil || !UserWorkoutLimits.reps.contains(item.reps ?? -1) {
                out.append(.init(code: .reps, index: i))
            }
            if !UserWorkoutLimits.restSec.contains(item.restSec) || item.restSec % UserWorkoutLimits.restStep != 0 {
                out.append(.init(code: .restSec, index: i))
            }
        }
        return out
    }

    /// The workout: the standard warm-up, one block per move, the standard cool-down (specs/06 Bölüm 5).
    public static func build(id: String, name: String, items: [UserWorkoutItem], warmup: [GuidedStep], cooldown: [GuidedStep],
                             lowImpact: Bool = false, kinds: [String: UserWorkoutItem.Kind]) throws(UserWorkoutIssue) -> Workout {
        if let first = issues(name: name, items: items, kinds: kinds).first { throw first }
        let warm = lowImpact ? warmup.map { $0.textKey == jumpStep ? GuidedStep(textKey: marchStep, durationSec: $0.durationSec) : $0 } : warmup
        let blocks = [Block.warmup(steps: warm)] + items.map(\.block) + [.guided(steps: cooldown)]
        let n = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return Workout(id: id, name: LocalizedText(tr: n, en: n), estimatedMinutes: estimatedMinutes(blocks), blocks: blocks)
    }

    /// Steps, then per set the work (reps × 3 s or the hold) and the rest between sets; rounded up.
    public static func estimatedMinutes(_ blocks: [Block]) -> Int {
        max(1, (blocks.reduce(0) { $0 + estimatedSeconds($1) } + 59) / 60)
    }

    /// One block of `estimatedMinutes`.
    public static func estimatedSeconds(_ b: Block) -> Int {
        switch b {
        case .warmup(let s), .guided(let s): s.reduce(0) { $0 + $1.durationSec }
        case .technique(_, let sets, let reps, let rest, _): sets * reps * 3 + (sets - 1) * rest
        case .conditioning(_, let sets, let reps, let dur, let rest, _): sets * ((reps ?? 0) * 3 + (dur ?? 0)) + (sets - 1) * rest
        case .reflex(_, _, let cues, let rest, let sets): sets * (cues ?? 20) * 3 + (sets - 1) * rest
        }
    }

    /// The moves of a user workout, for editing; nil when it is not one (other block types between warm-up and cool-down).
    public static func items(of w: Workout) -> [UserWorkoutItem]? {
        guard w.choices.isEmpty, w.restAfterBlock.isEmpty, w.timedRounds.isEmpty, w.blocks.count >= 2,
              case .warmup = w.blocks.first, case .guided = w.blocks.last else { return nil }
        var out: [UserWorkoutItem] = []
        for b in w.blocks.dropFirst().dropLast() {
            switch b {
            case .technique(let id, let sets, let reps, let rest, _):
                out.append(UserWorkoutItem(exerciseId: id, kind: .technique, sets: sets, reps: reps, restSec: rest))
            case .conditioning(let id, let sets, let reps, let dur, let rest, _):
                out.append(UserWorkoutItem(exerciseId: id, kind: dur != nil ? .hold : .reps, sets: sets, reps: reps, holdSec: dur, restSec: rest))
            default:
                return nil
            }
        }
        return out
    }
}

// MARK: - Writer

extension Workout {
    public enum WriteError: Error, Equatable { case notFlat }

    /// The ready-made workout file (specs/06 Bölüm 1) of a flat workout: no circuits, choices or round timers.
    public func json() throws(WriteError) -> JSONValue {
        guard choices.isEmpty, restAfterBlock.isEmpty, timedRounds.isEmpty else { throw .notFlat }
        func steps(_ s: [GuidedStep]) -> JSONValue {
            .array(s.map { st in
                var o: JSONValue = ["textKey": .string(st.textKey), "durationSec": .number(Double(st.durationSec))]
                if let a = st.audioKey { o["audioKey"] = .string(a) }
                return o
            })
        }
        func n(_ i: Int) -> JSONValue { .number(Double(i)) }
        let list: [JSONValue] = blocks.map { b in
            switch b {
            case .warmup(let s): return ["type": "warmup", "steps": steps(s)]
            case .guided(let s): return ["type": "guided", "steps": steps(s)]
            case .technique(let id, let sets, let reps, let rest, let mode):
                return ["type": "technique", "exerciseId": .string(id), "sets": n(sets), "reps": n(reps), "restSec": n(rest),
                        "mode": .string(mode.rawValue)]
            case .conditioning(let id, let sets, let reps, let dur, let rest, let mode):
                var o: JSONValue = ["type": "conditioning", "exerciseId": .string(id), "sets": n(sets), "restSec": n(rest),
                                    "mode": .string(mode.rawValue)]
                if let reps { o["reps"] = n(reps) }
                if let dur { o["durationSec"] = n(dur) }
                return o
            case .reflex(let catalog, let level, let cues, let rest, let sets):
                var o: JSONValue = ["type": "reflex", "catalogId": .string(catalog), "restSec": n(rest), "sets": n(sets)]
                switch level {
                case .fixed(let l): o["level"] = n(l)
                case .chosen: o["level"] = "chosen"
                }
                if let cues { o["cues"] = n(cues) }
                return o
            }
        }
        return ["formatVersion": 1, "id": .string(id), "name": ["tr": .string(name.tr), "en": .string(name.en)], "sport": .string(sport),
                "estimatedMinutes": n(estimatedMinutes), "blocks": .array(list)]
    }
}
