import Foundation

// Movement Studio demo (specs/09 "Gösterim", T9.4): the draft's demo animation extracted from the typical
// valid marked attempt, then adjusted by hand in the pose editor (X10).

public enum StudioDemoError: Error, Equatable, CustomStringConvertible {
    /// No valid marked attempt gives a demo the draft counts.
    case noUsableAttempt
    case invalidDraft(String)

    public var description: String {
        switch self {
        case .noUsableAttempt: "no marked attempt gives a demo the draft counts"
        case .invalidDraft(let m): "the draft does not load: \(m)"
        }
    }
}

/// The draft run on a demo, two loops (specs/09 "Gösterim" 8, AC-4.10).
public struct DemoCheck: Sendable, Equatable {
    public var validPerLoop: Double
    public var otherPerLoop: Double
    public var faults: Int

    /// Exactly one valid rep per loop and nothing else.
    public var counts: Bool { validPerLoop == 1 && otherPerLoop == 0 && faults == 0 }
}

public struct StudioDemoExtraction: Sendable {
    public var demo: ExerciseDemo
    /// The attempt it came from: the sequence's index and the mark's span.
    public var sequence: Int
    public var span: [Double]
}

public enum StudioDemo {
    public static let frameMs = 100
    public static let frameMsRange = 50...200
    static let minWindowMs = 500.0
    static let maxMissing = 0.2
    static let minVisibility = 0.5

    struct Candidate {
        var sequence: Int
        var span: [Double]
        var e: Double
    }

    // MARK: Extraction

    /// The valid marked attempts, the typical one first (specs/09 "Gösterim" 1).
    static func candidates(pack: JSONValue, sequences: [LandmarkSequence]) throws(StudioDemoError) -> [Candidate] {
        guard case .success(let loaded) = RulePackLoader.load(pack, capabilities: .vision19TwoD) else { throw .invalidDraft("rules") }
        // the studio makes rep templates; a hold template has no rep metric to cut attempts by
        guard let metric = loaded.pack.rep?.metric else { throw .invalidDraft("hold") }
        var out: [Candidate] = []
        for (si, seq) in sequences.enumerated() {
            let spans = (seq.labels ?? []).compactMap { l in l.span.flatMap { $0.count == 2 ? ($0, l.outcome == .valid) : nil } }
            guard spans.contains(where: \.1) else { continue }
            let view = seq.view ?? loaded.pack.camera.views[0]
            let engine = ExerciseEngine(loaded, setup: ExerciseSetup(view: View(view), nearSide: chooseNearSide(Array(seq.frames.prefix(30)))),
                                        options: ExerciseEngineOptions(safetyPause: false))
            var series: [(t: Double, v: Double)] = []
            for f in seq.frames {
                _ = engine.push(f)
                if let v = engine.metrics[metric], !v.isNaN { series.append((f.t, v)) }
            }
            let outside = series.filter { p in !spans.contains { p.t >= $0.0[0] && p.t <= $0.0[1] } }.map(\.v)
            guard !outside.isEmpty else { continue }
            let rest = Suggest.median(outside)
            for (span, valid) in spans where valid {
                let inside = series.filter { $0.t >= span[0] && $0.t <= span[1] }
                guard let far = inside.max(by: { abs($0.v - rest) < abs($1.v - rest) }) else { continue }
                out.append(Candidate(sequence: si, span: span, e: far.v - rest))
            }
        }
        let mid = out.isEmpty ? 0 : Suggest.median(out.map(\.e))
        return out.enumerated().sorted { a, b in
            let da = abs(a.element.e - mid), db = abs(b.element.e - mid)
            return da != db ? da < db : a.offset < b.offset
        }.map(\.element)
    }

    /// The demo from the movement's marked sequences and its draft (specs/09 "Gösterim").
    public static func extract(pack: JSONValue, sequences: [LandmarkSequence]) throws(StudioDemoError) -> StudioDemoExtraction {
        guard case .success(let loaded) = RulePackLoader.load(pack, capabilities: .vision19TwoD) else { throw .invalidDraft("rules") }
        let view = loaded.pack.camera.views[0]
        for c in try candidates(pack: pack, sequences: sequences) {
            let seq = sequences[c.sequence]
            let near = chooseNearSide(Array(seq.frames.prefix(30)))
            guard let frames = window(seq.frames, span: c.span, near: view == .side ? near : nil) else { continue }
            let finished = finish(frames, imageAspect: seq.frames.first?.imageAspect ?? 1)
            let made = ExerciseDemo(exercise: loaded.pack.id, view: view, aspect: 1, frameMs: frameMs, frames: finished)
            // as stored, so the check sees the file
            guard let demo = try? ExerciseDemo.parse(JSONValue.parse(made.json.serialized())) else { continue }
            if check(demo, pack: loaded).counts { return StudioDemoExtraction(demo: demo, sequence: c.sequence, span: c.span) }
        }
        throw .noUsableAttempt
    }

    /// The attempt's frames, gaps filled, sampled every `frameMs` (specs/09 "Gösterim" 2–5); nil when unusable.
    /// With `near` (side view) the far side is read from the near side: one line, and its visibility does not matter.
    static func window(_ all: [Frame], span: [Double], near: PersonSide? = nil) -> [[LandmarkName: GuidePoint]]? {
        let raw = all.filter { $0.t >= span[0] && $0.t <= span[1] }
        guard let t0 = raw.first?.t, let t1 = raw.last?.t, t1 - t0 >= minWindowMs else { return nil }
        var tracks: [LandmarkName: [GuidePoint]] = [:]
        for n in ExerciseDemo.joints {
            let source = near.flatMap { n.rawValue.hasPrefix($0.opposite.rawValue + "_") ? twin(n) : nil } ?? n
            let seen = raw.map { f -> GuidePoint? in
                let l = f[image: source]
                return l.visibility >= minVisibility && l.x.isFinite && l.y.isFinite ? GuidePoint(x: l.x, y: l.y) : nil
            }
            let present = seen.indices.filter { seen[$0] != nil }
            guard Double(seen.count - present.count) <= maxMissing * Double(seen.count), let firstPresent = present.first,
                  let lastPresent = present.last else { return nil }
            var track: [GuidePoint] = []
            for i in seen.indices {
                if let p = seen[i] { track.append(p); continue }
                if i < firstPresent { track.append(seen[firstPresent]!); continue }
                if i > lastPresent { track.append(seen[lastPresent]!); continue }
                let a = present.last { $0 < i }!, b = present.first { $0 > i }!
                let s = (raw[i].t - raw[a].t) / (raw[b].t - raw[a].t)
                track.append(lerp(seen[a]!, seen[b]!, s))
            }
            tracks[n] = track
        }
        var out: [[LandmarkName: GuidePoint]] = []
        var j = 0
        var t = t0
        while t <= t1 + 1e-9 {
            while j + 1 < raw.count - 1, raw[j + 1].t <= t { j += 1 }
            let k = min(j + 1, raw.count - 1)
            let s = raw[k].t > raw[j].t ? min(max((t - raw[j].t) / (raw[k].t - raw[j].t), 0), 1) : 0
            out.append(Dictionary(uniqueKeysWithValues: ExerciseDemo.joints.map { n in (n, lerp(tracks[n]![j], tracks[n]![k], s)) }))
            t += Double(frameMs)
        }
        return out
    }

    /// Seam, smoothing and the box (specs/09 "Gösterim" 6, 7).
    static func finish(_ input: [[LandmarkName: GuidePoint]], imageAspect: Double) -> [[LandmarkName: GuidePoint]] {
        var f = input
        let n = f.count
        if n >= 2 {
            let first = f[0], last = f[n - 1]
            for i in 0..<n {
                let w = Double(i) / Double(n - 1)
                for j in ExerciseDemo.joints {
                    f[i][j] = GuidePoint(x: f[i][j]!.x + (first[j]!.x - last[j]!.x) * w, y: f[i][j]!.y + (first[j]!.y - last[j]!.y) * w)
                }
            }
            f.removeLast()
        }
        let m = f.count
        f = (0..<m).map { i in
            let a = f[(i + m - 1) % m], b = f[i], c = f[(i + 1) % m]
            return Dictionary(uniqueKeysWithValues: ExerciseDemo.joints.map { j in
                (j, GuidePoint(x: (a[j]!.x + b[j]!.x + c[j]!.x) / 3, y: (a[j]!.y + b[j]!.y + c[j]!.y) / 3))
            })
        }
        let pts = f.flatMap(\.values).map { GuidePoint(x: $0.x * imageAspect, y: $0.y) }
        let minX = pts.map(\.x).min() ?? 0, maxX = pts.map(\.x).max() ?? 1
        let minY = pts.map(\.y).min() ?? 0, maxY = pts.map(\.y).max() ?? 1
        let k = 0.8 / max(maxX - minX, maxY - minY, 1e-9)
        let cx = (minX + maxX) / 2, cy = (minY + maxY) / 2
        return f.map { pose in
            pose.mapValues { GuidePoint(x: 0.5 + ($0.x * imageAspect - cx) * k, y: 0.5 + ($0.y - cy) * k) }
        }
    }

    // MARK: Check

    /// specs/09 "Gösterim" 8: two loops through the draft, as AC-4.10.
    public static func check(_ demo: ExerciseDemo, pack: LoadedRulePack) -> DemoCheck {
        let n = demo.frames.count
        let frames = (0..<(2 * n)).map { demo.frame($0 % n, t: Double($0 * demo.frameMs)) }
        let near: PersonSide = demo.view == .side ? chooseNearSide(frames) : .left
        let engine = ExerciseEngine(pack, setup: ExerciseSetup(view: View(demo.view), nearSide: near))
        var valid = 0, other = 0, faults = 0
        for f in frames {
            for e in engine.push(f) {
                switch e.event {
                case .repCompleted(let o, let fs, _):
                    if o == .valid { valid += 1 } else { other += 1 }
                    faults += fs.count
                case .faultDetected: faults += 1
                default: break
                }
            }
        }
        return DemoCheck(validPerLoop: Double(valid) / 2, otherPerLoop: Double(other) / 2, faults: faults)
    }

    // MARK: Editing

    public enum Spread: String, CaseIterable, Sendable {
        /// The frame only.
        case frame
        /// ±3 frames, cosine weights, wrapping.
        case near
        /// The same shift on every frame.
        case loop
    }

    /// The left/right counterpart; nil for the nose.
    static func twin(_ n: LandmarkName) -> LandmarkName? {
        for (a, b) in [("left_", "right_"), ("right_", "left_")] where n.rawValue.hasPrefix(a) {
            return LandmarkName(rawValue: b + n.rawValue.dropFirst(a.count))
        }
        return nil
    }

    /// The weight of a frame `k` frames away (specs/09 "Poz düzenleyici").
    static func weight(_ k: Int, _ spread: Spread) -> Double {
        switch spread {
        case .frame: k == 0 ? 1 : 0
        case .near: k <= 3 ? 0.5 * (1 + cos(Double.pi * Double(k) / 4)) : 0
        case .loop: 1
        }
    }

    /// One joint dragged to `to` on `frame`; the shift spreads by `spread`, the twin follows in side view.
    public static func move(_ demo: ExerciseDemo, frame: Int, joint: LandmarkName, to: GuidePoint, spread: Spread) -> ExerciseDemo {
        guard demo.frames.indices.contains(frame), let from = demo.frames[frame][joint] else { return demo }
        let dx = to.x - from.x, dy = to.y - from.y
        let joints = [joint] + (demo.view == .side ? [twin(joint)].compactMap { $0 } : [])
        var out = demo
        let n = demo.frames.count
        for i in 0..<n {
            let k = min(abs(i - frame), n - abs(i - frame))
            let w = weight(k, spread)
            guard w > 0 else { continue }
            for j in joints {
                guard let p = out.frames[i][j] else { continue }
                out.frames[i][j] = j == joint && i == frame ? to : GuidePoint(x: p.x + dx * w, y: p.y + dy * w)
            }
        }
        return out
    }

    /// Speed: `frameMs` within 50…200, in steps of 10.
    public static func withFrameMs(_ demo: ExerciseDemo, _ ms: Int) -> ExerciseDemo {
        var out = demo
        let stepped = Int((Double(ms) / 10).rounded(.toNearestOrAwayFromZero)) * 10
        out.frameMs = min(max(stepped, frameMsRange.lowerBound), frameMsRange.upperBound)
        return out
    }

    static func lerp(_ a: GuidePoint, _ b: GuidePoint, _ s: Double) -> GuidePoint {
        GuidePoint(x: a.x + (b.x - a.x) * s, y: a.y + (b.y - a.y) * s)
    }
}

/// The pose editor's state (X10): the demo and up to 20 steps back.
public struct DemoEditor: Sendable {
    public private(set) var demo: ExerciseDemo
    private var history: [ExerciseDemo] = []
    public static let maxUndo = 20

    public init(_ demo: ExerciseDemo) { self.demo = demo }

    public var canUndo: Bool { !history.isEmpty }

    public mutating func move(frame: Int, joint: LandmarkName, to: GuidePoint, spread: StudioDemo.Spread) {
        apply(StudioDemo.move(demo, frame: frame, joint: joint, to: to, spread: spread))
    }

    public mutating func setFrameMs(_ ms: Int) { apply(StudioDemo.withFrameMs(demo, ms)) }

    /// A whole new demo (re-extracted), undoable.
    public mutating func replace(_ new: ExerciseDemo) { apply(new) }

    public mutating func undo() {
        if let last = history.popLast() { demo = last }
    }

    private mutating func apply(_ new: ExerciseDemo) {
        guard new != demo else { return }
        history.append(demo)
        if history.count > Self.maxUndo { history.removeFirst(history.count - Self.maxUndo) }
        demo = new
    }
}
