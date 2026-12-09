import Foundation

// Movement Studio (specs/09 "Hareket Stüdyosu", T9.2): a draft template from marked recordings.
// A fixed list of candidate metrics per camera view; the one that separates the marked attempts
// from rest best becomes the rep metric, and `Suggest` (specs/03) sets its thresholds.

public enum StudioError: Error, Equatable, CustomStringConvertible {
    /// A sequence without labels, or a label without a marked `span`.
    case unmarked
    /// Fewer than `Studio.minValid` valid marked attempts in all sequences.
    case tooFewValid(Int)
    /// No candidate tells the attempts from rest.
    case indistinct
    case invalidDraft(String)

    public var description: String {
        switch self {
        case .unmarked: "every attempt must be marked"
        case .tooFewValid(let n): "\(n) valid marked attempts; at least \(Studio.minValid) needed"
        case .indistinct: "no candidate metric tells the attempts from rest"
        case .invalidDraft(let m): "the draft does not load: \(m)"
        }
    }
}

public struct StudioCandidate: Sendable, Equatable {
    public var id: String
    /// The candidate and its helpers, helpers first.
    public var metrics: [(name: String, definition: JSONValue)]

    public static func == (a: Self, b: Self) -> Bool {
        a.id == b.id && a.metrics.map(\.name) == b.metrics.map(\.name) && a.metrics.map(\.definition) == b.metrics.map(\.definition)
    }
}

public struct StudioScore: Sendable, Equatable {
    public var metric: String
    public var score: Double
}

public struct StudioResult: Sendable {
    /// The draft template (specs/09 "Taslak şablon").
    public var pack: JSONValue
    public var metric: String
    /// Candidates that were not ruled out, best first.
    public var ranking: [StudioScore]
    public var suggestion: SuggestResult
}

public enum Studio {
    public static let minValid = 5
    public static let minScore = 4.0

    // MARK: Candidates

    private static func angle(_ a: String, _ b: String, _ c: String) -> JSONValue { ["angle2d": [.string(a), .string(b), .string(c)]] }
    private static func diffY(_ a: String, _ b: String) -> JSONValue { ["diffY": [.string(a), .string(b)]] }
    private static func pair(_ fn: String, _ a: String, _ b: String) -> JSONValue { [fn: [.string(a), .string(b)]] }

    /// The candidate list of a view, in the table's order (specs/09 "Aday metrikler").
    public static func candidates(_ view: CameraView) -> [StudioCandidate] {
        func one(_ id: String, _ d: JSONValue) -> StudioCandidate { StudioCandidate(id: id, metrics: [(id, d)]) }
        switch view {
        case .side:
            return [
                one("knee", angle("near_hip", "near_knee", "near_ankle")),
                one("hip", angle("near_shoulder", "near_hip", "near_knee")),
                one("elbow", angle("near_shoulder", "near_elbow", "near_wrist")),
                one("shoulder", angle("near_hip", "near_shoulder", "near_elbow")),
                one("body_line", angle("near_shoulder", "near_hip", "near_ankle")),
                one("torso_lean", pair("angleFromVertical", "near_hip", "near_shoulder")),
                one("wrist_up", diffY("near_wrist", "near_shoulder")),
                one("knee_up", diffY("near_knee", "near_hip")),
            ]
        case .front:
            func sided(_ base: String, _ side: (String) -> JSONValue, _ fns: [String]) -> [StudioCandidate] {
                let helpers: [(name: String, definition: JSONValue)] = [(base + "_l", side("left")), (base + "_r", side("right"))]
                return fns.map { fn in
                    let id = fns.count == 1 ? base : "\(base)_\(fn)"
                    return StudioCandidate(id: id, metrics: helpers + [(id, pair(fn, base + "_l", base + "_r"))])
                }
            }
            return sided("knee", { angle("\($0)_hip", "\($0)_knee", "\($0)_ankle") }, ["min", "max"])
                + sided("hip", { angle("\($0)_shoulder", "\($0)_hip", "\($0)_knee") }, ["min", "max"])
                + sided("elbow", { angle("\($0)_shoulder", "\($0)_elbow", "\($0)_wrist") }, ["min", "max"])
                + sided("shoulder", { angle("\($0)_hip", "\($0)_shoulder", "\($0)_elbow") }, ["min", "max"])
                + sided("arm_up", { diffY("\($0)_wrist", "nose") }, ["min", "max"])
                + sided("foot_up", { diffY("\($0)_ankle", $0 == "left" ? "right_ankle" : "left_ankle") }, ["max"])
                + sided("knee_up", { diffY("\($0)_knee", "\($0)_hip") }, ["max"])
        }
    }

    /// Every candidate's metrics, each name once.
    static func allMetrics(_ view: CameraView) -> [(name: String, definition: JSONValue)] {
        var seen = Set<String>()
        return candidates(view).flatMap(\.metrics).filter { seen.insert($0.name).inserted }
    }

    /// The landmarks a candidate reads, in definition order, each once.
    static func landmarks(_ c: StudioCandidate) -> [String] {
        var out: [String] = []
        for m in c.metrics {
            guard case .object(let o) = m.definition, let args = o.entries.first?.value, case .array(let a) = args else { continue }
            for case .string(let s) in a where !c.metrics.contains(where: { $0.name == s }) && !out.contains(s) { out.append(s) }
        }
        return out
    }

    // MARK: Ids

    /// `studio_<name>`: lowercase ASCII, Turkish letters folded, other runs `_`; `_2`, `_3` … on a clash (specs/09 "Akış").
    public static func draftId(name: String, existing: Set<String>) -> String {
        let folded: [Character: Character] = ["ç": "c", "ğ": "g", "ı": "i", "ö": "o", "ş": "s", "ü": "u"]
        let lower = name.replacingOccurrences(of: "İ", with: "i").replacingOccurrences(of: "I", with: "i").lowercased()
        var slug = ""
        var gap = false
        for ch in lower {
            let c = folded[ch] ?? ch
            if c.isASCII, c.isLetter || c.isNumber {
                if gap, !slug.isEmpty { slug.append("_") }
                slug.append(c)
                gap = false
            } else {
                gap = true
            }
        }
        let base = "studio_" + (slug.isEmpty ? "move" : slug)
        guard existing.contains(base) else { return base }
        var n = 2
        while existing.contains("\(base)_\(n)") { n += 1 }
        return "\(base)_\(n)"
    }

    // MARK: Templates

    private static func header(id: String, name: String, view: CameraView, posture: Posture, landmarks: [String]) -> JSONValue {
        var o: JSONValue = ["id": .string(id), "version": 1, "status": "draft", "type": "reps"]
        o["name"] = ["tr": .string(name), "en": .string(name)]
        o["camera"] = ["views": [.string(view.rawValue)], "minVisibleLandmarks": .array(landmarks.map { .string($0) }),
                       "minVisibility": 0.5, "posture": .string(posture.rawValue), "setupHint": setupHint(view)]
        o["faults"] = []
        o["smoothing"] = ["method": "one_euro", "minCutoff": 2.0, "beta": 0.7]
        return o
    }

    /// The fixed setup hint of a view (specs/09 "Taslak şablon").
    static func setupHint(_ view: CameraView) -> JSONValue {
        switch view {
        case .side:
            ["tr": "Kamerayı yanına, kalça hizasına koy; 2–3 metre uzaklaş, tüm vücudun görünsün.",
             "en": "Place the camera beside you at hip height; step back 2–3 meters so your whole body is visible."]
        case .front:
            ["tr": "Kamerayı karşına, kalça hizasına koy; 2–3 metre uzaklaş, tüm vücudun görünsün.",
             "en": "Place the camera in front of you at hip height; step back 2–3 meters so your whole body is visible."]
        }
    }

    private static func metricsObject(_ ms: [(name: String, definition: JSONValue)]) -> JSONValue {
        var o: JSONValue = [:]
        for m in ms { o[m.name] = m.definition }
        return o
    }

    /// The recording placeholder (specs/09 "Akış" 2): every candidate, a rep that never counts, a ready pose held at once.
    public static func recordingPack(id: String, name: String, view: CameraView, posture: Posture) -> JSONValue {
        let first = candidates(view)[0]
        var o = header(id: id, name: name, view: view, posture: posture, landmarks: landmarks(first))
        o["metrics"] = metricsObject(allMetrics(view))
        // angles stay within 0…180 and diffY within a few torsos: 1000 is never left, 2000 never reached
        o["rep"] = ["metric": .string(first.id), "start": ["enter": 1000, "exit": 1001], "target": ["enter": 2000, "exit": 1999],
                    "attemptMinExcursion": 1, "minDurationMs": 100, "maxDurationMs": 20000]
        o["readyPose"] = .string("\(first.id) < 1000 for 500ms")
        return o
    }

    // MARK: Selection

    struct Measure {
        var rest: Double
        var depth: Double
        var direction: Double
        var score: Double
    }

    static func median(_ a: [Double]) -> Double { Suggest.median(a) }

    /// specs/09 "Metrik seçimi" for one candidate; nil when ruled out.
    static func measure(values: [[(t: Double, v: Double)]], spans: [[(span: [Double], valid: Bool)]]) -> Measure? {
        var outside: [Double] = [], diffs: [Double] = []
        for (series, marks) in zip(values, spans) {
            diffs += Suggest.noise(series.map(\.v))
            for p in series where !marks.contains(where: { p.t >= $0.span[0] && p.t <= $0.span[1] }) { outside.append(p.v) }
        }
        guard outside.count >= 3 else { return nil }
        let rest = median(outside)
        let spread = median(outside.map { abs($0 - rest) }) * 1.4826
        let sigma = median(diffs) * 1.4826 / 2.0.squareRoot()
        var e: [Double] = []
        for (series, marks) in zip(values, spans) {
            for m in marks where m.valid {
                let inside = series.filter { $0.t >= m.span[0] && $0.t <= m.span[1] }
                guard let far = inside.max(by: { abs($0.v - rest) < abs($1.v - rest) }) else { return nil }
                e.append(far.v - rest)
            }
        }
        let direction: Double = median(e) > 0 ? 1 : -1
        guard median(e) != 0, e.allSatisfy({ $0 * direction > 0 }) else { return nil }
        let depth = e.map(abs).min()!
        let alarms = outside.filter { ($0 - rest) * direction >= 0.5 * depth }.count
        guard Double(alarms) <= 0.05 * Double(outside.count) else { return nil }
        return Measure(rest: rest, depth: depth, direction: direction, score: depth / max(spread, 3 * sigma, 1e-6))
    }

    /// The draft template from the movement's marked sequences (specs/09 "Metrik seçimi", "Taslak şablon").
    public static func build(id: String, name: String, view: CameraView, posture: Posture,
                             sequences: [LandmarkSequence]) throws(StudioError) -> StudioResult {
        var marks: [[(span: [Double], valid: Bool)]] = []
        for seq in sequences {
            guard let labels = seq.labels, !labels.isEmpty else { throw .unmarked }
            var m: [(span: [Double], valid: Bool)] = []
            for l in labels {
                guard let s = l.span, s.count == 2 else { throw .unmarked }
                m.append((s, l.outcome == .valid))
            }
            marks.append(m)
        }
        let valid = marks.joined().filter(\.valid).count
        guard valid >= minValid else { throw .tooFewValid(valid) }

        // one pass per sequence with every candidate
        let placeholder = recordingPack(id: id, name: name, view: view, posture: posture)
        let caps = PoseCapabilities(skeleton: sequences[0].skeleton, worldAvailable: false)
        guard case .success(let loaded) = RulePackLoader.load(placeholder, capabilities: caps) else { throw .invalidDraft("placeholder") }
        let names = candidates(view).map(\.id)
        var values: [String: [[(t: Double, v: Double)]]] = [:]
        for seq in sequences {
            let engine = ExerciseEngine(loaded, setup: ExerciseSetup(view: View(view), nearSide: chooseNearSide(Array(seq.frames.prefix(30)))),
                                        options: ExerciseEngineOptions(safetyPause: false))
            var per: [String: [(t: Double, v: Double)]] = [:]
            for f in seq.frames {
                _ = engine.push(f)
                for n in names { if let v = engine.metrics[n], !v.isNaN { per[n, default: []].append((f.t, v)) } }
            }
            for n in names { values[n, default: []].append(per[n] ?? []) }
        }

        var measured: [(StudioCandidate, Measure)] = []
        for c in candidates(view) {
            if let m = measure(values: values[c.id] ?? [], spans: marks) { measured.append((c, m)) }
        }
        let ranked = measured.enumerated().sorted { a, b in
            a.element.1.score != b.element.1.score ? a.element.1.score > b.element.1.score : a.offset < b.offset
        }.map(\.element)
        guard let (best, m) = ranked.first, m.score >= minScore else { throw .indistinct }

        // a draft with the right direction, then the suggestion (specs/03) on the same sequences
        var pack = header(id: id, name: name, view: view, posture: posture, landmarks: landmarks(best))
        pack["metrics"] = metricsObject(best.metrics)
        func at(_ f: Double) -> JSONValue { .number(m.rest + m.direction * f * m.depth) }
        pack["rep"] = ["metric": .string(best.id), "start": ["enter": at(0.2), "exit": at(0.3)], "target": ["enter": at(0.8), "exit": at(0.7)],
                       "attemptMinExcursion": .number(0.15 * m.depth), "minDurationMs": 100, "maxDurationMs": 20000]
        pack["readyPose"] = .string("\(best.id) \(m.direction > 0 ? "<" : ">") 0 for 1000ms")
        let suggestion: SuggestResult
        do { suggestion = try Suggest.suggest(pack: pack, sequences: sequences) } catch { throw .invalidDraft("\(error)") }
        var out = suggestion.pack
        out["version"] = 1
        let enter = Calibration.jsNumberString(suggestion.rep.start.enter)
        out["readyPose"] = .string("\(best.id) \(m.direction > 0 ? "<" : ">") \(enter) for 1000ms")
        if case .failure(let issues) = RulePackLoader.load(out, capabilities: .vision19TwoD) { throw .invalidDraft(issues.description) }
        return StudioResult(pack: out, metric: best.id, ranking: ranked.map { StudioScore(metric: $0.0.id, score: $0.1.score) },
                            suggestion: suggestion)
    }
}
