import Foundation

// specs/07: the posture observation. Pure Swift: per-frame measures, the
// quality gate, the measuring window's median, repeatability, bands and
// flags. The camera and the motion sensor stay in the app.

public enum PostureMeasure: String, CaseIterable, Sendable, Hashable, Comparable {
    case shoulderTilt = "shoulder_tilt", hipTilt = "hip_tilt", headTilt = "head_tilt", headShift = "head_shift", kneeInward = "knee_inward"
    case headForward = "head_forward", shoulderForward = "shoulder_forward", trunkLean = "trunk_lean", kneeLock = "knee_lock"

    public static func < (a: Self, b: Self) -> Bool { allCases.firstIndex(of: a)! < allCases.firstIndex(of: b)! }

    public var view: CameraView {
        switch self {
        case .shoulderTilt, .hipTilt, .headTilt, .headShift, .kneeInward: .front
        case .headForward, .shoulderForward, .trunkLean, .kneeLock: .side
        }
    }

    /// The draft bands' bounds (specs/07 table): `mild` is where "hafif fark" starts (inclusive), above `marked` is "belirgin".
    public var bands: (mild: Double, marked: Double) {
        switch self {
        case .shoulderTilt, .hipTilt: (2, 4)
        case .headTilt: (3, 6)
        case .headShift: (0.05, 0.10)
        case .kneeInward: (0.03, 0.06)
        case .headForward: (0.10, 0.20)
        case .shoulderForward: (0.08, 0.15)
        case .trunkLean: (5, 10)
        case .kneeLock: (0.02, 0.04)
        }
    }

    public var tolerance: Double {
        switch self {
        case .shoulderTilt, .hipTilt: 1.5
        case .headTilt, .trunkLean: 2
        case .headShift: 0.03
        case .kneeInward: 0.02
        case .headForward, .shoulderForward: 0.04
        case .kneeLock: 0.015
        }
    }

    /// Only these become program flags (specs/07 "Bayraklar"); the others are information.
    public var flags: Bool { ![.headTilt, .headShift, .trunkLean].contains(self) }

    public static func of(_ view: CameraView) -> [PostureMeasure] { allCases.filter { $0.view == view } }
}

public enum PostureBand: String, Sendable, Equatable, CaseIterable {
    case balanced, mild, marked, unclear

    public init(_ m: PostureMeasure, _ value: Double?) {
        guard let v = value, v.isFinite else { self = .unclear; return }
        let b = m.bands
        self = v < b.mild ? .balanced : v <= b.marked ? .mild : .marked
    }
}

public enum PostureRules {
    /// The 2D confidence threshold (specs/03, the templates' `minVisibility`).
    public static let minVisibility = 0.5
    public static let stillWaitMs = 3000.0
    public static let measureMs = 3000.0
    /// Stillness: the largest joint drift over the last second stays under this share of the torso.
    public static let stillWindowMs = 1000.0
    public static let stillShare = 0.02
    /// A window needs at least this share of passing frames.
    public static let minPassing = 0.8
    /// "Telefonu dik koy" above this tilt (°).
    public static let tiltWarningDeg = 3.0

    /// The joints a view's gate needs visible.
    public static func joints(_ view: CameraView, near: PersonSide = .left) -> [LandmarkName] {
        switch view {
        case .front:
            return [.nose, .leftEye, .rightEye, .leftShoulder, .rightShoulder, .leftHip, .rightHip, .leftKnee, .rightKnee, .leftAnkle, .rightAnkle]
        case .side:
            return [.nose] + ["ear", "shoulder", "hip", "knee", "ankle"].compactMap { LandmarkName(side: near, joint: $0) }
        }
    }
}

public enum PostureMath {
    struct P { var x: Double; var y: Double }

    /// Image points with x in y's unit (specs/04 "En-boy düzeltmesi"), turned back by the phone's tilt (clockwise positive, °).
    static func points(_ frame: Frame, tiltDeg: Double) -> [LandmarkName: P] {
        let k = frame.imageAspect, a = tiltDeg * .pi / 180
        let cx = 0.5 * k, cy = 0.5
        var out: [LandmarkName: P] = [:]
        for n in LandmarkName.allCases {
            let l = frame[image: n]
            guard !l.isMissing, l.x.isFinite, l.y.isFinite else { continue }
            let x = l.x * k - cx, y = l.y - cy
            // a phone turned clockwise shows the scene turned counter-clockwise: turn it back clockwise
            out[n] = P(x: cx + x * cos(a) - y * sin(a), y: cy + x * sin(a) + y * cos(a))
        }
        return out
    }

    static func dist(_ a: P, _ b: P) -> Double { ((a.x - b.x) * (a.x - b.x) + (a.y - b.y) * (a.y - b.y)).squareRoot() }
    static func mid(_ a: P, _ b: P) -> P { P(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2) }

    /// The line's angle from horizontal, unsigned (°).
    static func tilt(_ a: P, _ b: P) -> Double {
        let dx = Swift.abs(b.x - a.x), dy = Swift.abs(b.y - a.y)
        return dx == 0 && dy == 0 ? .nan : atan2(dy, dx) * 180 / .pi
    }

    /// The near side for a side view: the one whose gate joints are more visible.
    public static func nearSide(_ frame: Frame) -> PersonSide {
        func vis(_ s: PersonSide) -> Double {
            ["ear", "shoulder", "hip", "knee", "ankle"].compactMap { LandmarkName(side: s, joint: $0) }.reduce(0) { $0 + frame[image: $1].visibility }
        }
        return vis(.right) > vis(.left) ? .right : .left
    }

    /// The view's measures in one frame (specs/07 "Uygulama"); NaN where a joint is missing.
    public static func measures(_ frame: Frame, view: CameraView, tiltDeg: Double = 0) -> [PostureMeasure: Double] {
        let p = points(frame, tiltDeg: tiltDeg)
        var out: [PostureMeasure: Double] = [:]
        for m in PostureMeasure.of(view) { out[m] = .nan }
        switch view {
        case .front:
            guard let ls = p[.leftShoulder], let rs = p[.rightShoulder], let lh = p[.leftHip], let rh = p[.rightHip] else { return out }
            out[.shoulderTilt] = tilt(rs, ls)
            out[.hipTilt] = tilt(rh, lh)
            if let le = p[.leftEye], let re = p[.rightEye] { out[.headTilt] = tilt(re, le) }
            let width = dist(ls, rs)
            if let nose = p[.nose], width > 0 { out[.headShift] = Swift.abs(nose.x - mid(ls, rs).x) / width }
            if let lk = p[.leftKnee], let rk = p[.rightKnee], let la = p[.leftAnkle], let ra = p[.rightAnkle] {
                let midX = mid(lh, rh).x
                func inward(_ h: P, _ k: P, _ a: P) -> Double {
                    // specs/04 kneeInwardRatio on the corrected points
                    guard h.y != a.y else { return .nan }
                    let t = (k.y - h.y) / (a.y - h.y)
                    let lineX = h.x + t * (a.x - h.x)
                    let sign: Double = midX > lineX ? 1 : midX < lineX ? -1 : 0
                    let len = dist(h, k) + dist(k, a)
                    return sign == 0 || len == 0 ? .nan : sign * (k.x - lineX) / len
                }
                out[.kneeInward] = Swift.max(inward(lh, lk, la), inward(rh, rk, ra))
            }
        case .side:
            let s = nearSide(frame)
            func j(_ name: String) -> P? { LandmarkName(side: s, joint: name).flatMap { p[$0] } }
            guard let ear = j("ear"), let sh = j("shoulder"), let hip = j("hip"), let nose = p[.nose] else { return out }
            let fwd: Double = nose.x >= ear.x ? 1 : -1
            // torso: shoulder midpoint to hip midpoint when the far side is seen, else the near side
            let far = s.opposite
            let torso: Double
            if let fs = LandmarkName(side: far, joint: "shoulder"), let fh = LandmarkName(side: far, joint: "hip"),
               frame[image: fs].visibility >= PostureRules.minVisibility, frame[image: fh].visibility >= PostureRules.minVisibility,
               let fsp = p[fs], let fhp = p[fh] {
                torso = dist(mid(sh, fsp), mid(hip, fhp))
            } else {
                torso = dist(sh, hip)
            }
            guard torso > 0 else { return out }
            out[.headForward] = (ear.x - sh.x) * fwd / torso
            out[.shoulderForward] = (sh.x - hip.x) * fwd / torso
            out[.trunkLean] = Swift.abs(atan2(sh.x - hip.x, hip.y - sh.y) * 180 / .pi)
            if let knee = j("knee"), let ankle = j("ankle") {
                let wx = ankle.x - hip.x, wy = ankle.y - hip.y
                let len = (wx * wx + wy * wy).squareRoot()
                if len > 0 {
                    let t = ((knee.x - hip.x) * wx + (knee.y - hip.y) * wy) / (len * len)
                    let ox = knee.x - (hip.x + t * wx), oy = knee.y - (hip.y + t * wy)
                    let d = (ox * ox + oy * oy).squareRoot() / len
                    out[.kneeLock] = ox * fwd < 0 ? d : 0  // only behind the line counts
                }
            }
        }
        return out
    }
}

// MARK: - Window

/// One frame for the window, with the app's person-selection verdict.
public struct PostureSample: Sendable {
    public var frame: Frame
    public var ambiguousPerson: Bool

    public init(frame: Frame, ambiguousPerson: Bool = false) {
        self.frame = frame
        self.ambiguousPerson = ambiguousPerson
    }
}

/// The 3 s still wait, then the 3 s measuring window (specs/07 "Ölçüm protokolü" 2–5).
public struct PostureWindow: Sendable {
    public enum Phase: Sendable, Equatable {
        /// Waiting for 3 s of passing frames; `progress` 0–1.
        case waiting(progress: Double)
        /// Measuring; `progress` 0–1.
        case measuring(progress: Double)
        case done(PostureRun)
        /// Fewer than 80 % of the window's frames passed: start again ("Kıpırdamadan dur").
        case retry
    }

    public enum Issue: String, Sendable, Equatable { case notVisible, wrongView, moving, ambiguousPerson }

    public let view: CameraView
    public let tiltDeg: Double
    public private(set) var phase: Phase = .waiting(progress: 0)
    /// The last frame's gate failure, for the screen's hint.
    public private(set) var lastIssue: Issue?
    private var recent: [Frame] = []
    private var stillSince: Double?
    private var measureStart: Double?
    private var passed: [[PostureMeasure: Double]] = []
    private var total = 0

    public init(view: CameraView, tiltDeg: Double = 0) {
        self.view = view
        self.tiltDeg = tiltDeg
    }

    /// The quality gate of one frame (specs/07 "Kalite kapıları").
    public func gate(_ s: PostureSample) -> Issue? {
        let f = s.frame
        if s.ambiguousPerson { return .ambiguousPerson }
        let near = view == .side ? PostureMath.nearSide(f) : .left
        let joints = PostureRules.joints(view, near: near)
        if joints.contains(where: { f[image: $0].visibility < PostureRules.minVisibility || f[image: $0].isMissing }) { return .notVisible }
        if detectView(f) != View(view) { return .wrongView }
        let torso = torsoLength(f)
        let window = recent.filter { $0.t >= f.t - PostureRules.stillWindowMs }
        for old in window {
            for j in joints {
                let a = f[image: j], b = old[image: j]
                let dx = (a.x - b.x) * f.imageAspect, dy = a.y - b.y
                if (dx * dx + dy * dy).squareRoot() >= PostureRules.stillShare * torso { return .moving }
            }
        }
        return nil
    }

    public mutating func push(_ s: PostureSample) {
        switch phase {
        case .done, .retry: return
        default: break
        }
        let t = s.frame.t
        let issue = gate(s)
        lastIssue = issue
        recent.append(s.frame)
        recent.removeAll { $0.t < t - PostureRules.stillWindowMs }
        if let start = measureStart {
            total += 1
            if issue == nil { passed.append(PostureMath.measures(s.frame, view: view, tiltDeg: tiltDeg)) }
            if t - start >= PostureRules.measureMs {
                let ratio = total == 0 ? 0 : Double(passed.count) / Double(total)
                if ratio < PostureRules.minPassing {
                    phase = .retry
                } else {
                    var values: [PostureMeasure: Double] = [:]
                    for m in PostureMeasure.of(view) {
                        let v = passed.compactMap { $0[m] }.filter(\.isFinite)
                        if let med = Self.median(v) { values[m] = med }
                    }
                    phase = .done(PostureRun(view: view, values: values, quality: ratio))
                }
            } else {
                phase = .measuring(progress: (t - start) / PostureRules.measureMs)
            }
            return
        }
        if issue == nil {
            let since = stillSince ?? t
            stillSince = since
            if t - since >= PostureRules.stillWaitMs {
                measureStart = t
                phase = .measuring(progress: 0)
            } else {
                phase = .waiting(progress: (t - since) / PostureRules.stillWaitMs)
            }
        } else {
            stillSince = nil
            phase = .waiting(progress: 0)
        }
    }

    static func median(_ v: [Double]) -> Double? {
        guard !v.isEmpty else { return nil }
        let s = v.sorted(), n = s.count
        return n % 2 == 1 ? s[n / 2] : (s[n / 2 - 1] + s[n / 2]) / 2
    }
}

/// One measuring window's medians.
public struct PostureRun: Sendable, Equatable {
    public var view: CameraView
    public var values: [PostureMeasure: Double]
    /// The share of passing frames.
    public var quality: Double

    public init(view: CameraView, values: [PostureMeasure: Double], quality: Double) {
        self.view = view
        self.values = values
        self.quality = quality
    }
}

// MARK: - Result

public struct PostureResult: Sendable, Equatable {
    /// nil: "belirsiz".
    public var values: [PostureMeasure: Double?]
    public var bands: [PostureMeasure: PostureBand]
    public var flags: [PostureMeasure]
    /// The lowest window quality.
    public var quality: Double
}

public enum PostureAssessor {
    /// specs/07 "Tekrarlanabilirlik" for the front runs: two agree → their mean; else a third is needed, and the
    /// closest two decide; still apart → nil.
    public enum Front: Sendable, Equatable {
        case needsAnother
        case resolved([PostureMeasure: Double?])
    }

    public static func resolveFront(_ runs: [PostureRun]) -> Front {
        let measures = PostureMeasure.of(.front)
        var out: [PostureMeasure: Double?] = [:]
        for m in measures {
            let v = runs.compactMap { $0.values[m] }
            if runs.count < 2 { return .needsAnother }
            if runs.count == 2 {
                guard v.count == 2 else {
                    out[m] = .some(nil)
                    continue
                }
                if Swift.abs(v[0] - v[1]) > m.tolerance { return .needsAnother }
                out[m] = (v[0] + v[1]) / 2
                continue
            }
            // three (or more): the closest pair
            var best: (Double, Double)?
            for i in v.indices { for j in v.indices where j > i {
                if best == nil || Swift.abs(v[i] - v[j]) < Swift.abs(best!.0 - best!.1) { best = (v[i], v[j]) }
            } }
            if let b = best, Swift.abs(b.0 - b.1) <= m.tolerance { out[m] = (b.0 + b.1) / 2 } else { out[m] = .some(nil) }
        }
        return .resolved(out)
    }

    /// Bands and flags: only a repeatable "belirgin fark" of a flagging measure is a flag (specs/07 "Sonuç").
    public static func result(front: [PostureMeasure: Double?], side: PostureRun?, quality: Double) -> PostureResult {
        var values = front
        for m in PostureMeasure.of(.side) { values[m] = side?.values[m] }
        var bands: [PostureMeasure: PostureBand] = [:]
        for m in PostureMeasure.allCases { bands[m] = PostureBand(m, values[m] ?? nil) }
        let flags = PostureMeasure.allCases.filter { $0.flags && bands[$0] == .marked }
        return PostureResult(values: values, bands: bands, flags: flags, quality: quality)
    }
}
