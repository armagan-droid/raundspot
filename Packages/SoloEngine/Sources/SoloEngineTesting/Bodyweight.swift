import Foundation
import SoloEngine

// Synthetic bodies for the basic bodyweight templates (specs/04 "Temel vücut
// ağırlığı hareketleri", T8.21). Same body space as `Body.swift`.

private func rad(_ deg: Double) -> Double { deg * Double.pi / 180 }
private func joint(_ side: PersonSide, _ name: String) -> LandmarkName { LandmarkName(side: side, joint: name)! }
private func mix(_ a: Double, _ b: Double, _ s: Double) -> Double { SoloEngineTesting.lerpValue(a, b, s) }
private let sides: [(PersonSide, Double)] = [(.left, 1), (.right, -1)]

/// The two intersections of circles (center `p`, radius `r`) in a plane, or the point between them when they do not meet.
private func circles(_ p0: (Double, Double), _ r0: Double, _ p1: (Double, Double), _ r1: Double) -> [(Double, Double)] {
    let dx = p1.0 - p0.0, dy = p1.1 - p0.1
    let d = Swift.max((dx * dx + dy * dy).squareRoot(), 1e-9)
    let a = (r0 * r0 - r1 * r1 + d * d) / (2 * d)
    let h = Swift.max(0, r0 * r0 - a * a).squareRoot()
    let m = (p0.0 + a * dx / d, p0.1 + a * dy / d)
    return [(m.0 + h * dy / d, m.1 - h * dx / d), (m.0 - h * dy / d, m.1 + h * dx / d)]
}

/// Arms hanging by the sides, a little forward.
private func armsDown(_ j: inout [LandmarkName: BodyPoint], _ s: PersonSide, _ shoulder: BodyPoint) {
    j[joint(s, "shoulder")] = shoulder
    j[joint(s, "elbow")] = shoulder.adding(f: 0.03, u: -Segment.upperArm, lat: 0)
    j[joint(s, "wrist")] = shoulder.adding(f: 0.08, u: -Segment.upperArm - Segment.forearm, lat: 0)
}

/// Shoulder–elbow–wrist with the wrist at `wrist` and the shoulder straight above it; the elbow bends toward −f.
private func arm(wrist: BodyPoint, elbowAngle: Double) -> (shoulder: BodyPoint, elbow: BodyPoint) {
    let a = Segment.upperArm, b = Segment.forearm
    let d = (a * a + b * b - 2 * a * b * cos(rad(elbowAngle))).squareRoot()
    let y0 = (b * b - a * a + d * d) / (2 * d)
    let h = Swift.max(0, b * b - y0 * y0).squareRoot()
    return (wrist.adding(f: 0, u: d, lat: 0), wrist.adding(f: -h, u: y0, lat: 0))
}

// MARK: - Lifted (jump squat)

/// Any pose raised off the floor: the flight of a jump.
public struct Lifted<P: SyntheticPose>: SyntheticPose {
    public var pose: P
    /// Meters above the pose's own floor.
    public var lift: Double

    public init(_ pose: P, lift: Double = 0) {
        self.pose = pose
        self.lift = lift
    }

    public static func lerp(_ a: Self, _ b: Self, _ s: Double) -> Self { Self(P.lerp(a.pose, b.pose, s), lift: mix(a.lift, b.lift, s)) }

    public var body: Body { pose.body.mapValues { $0.adding(f: 0, u: lift, lat: 0) } }
}

// MARK: - Side lunge (front view)

public struct SideLungeParams: SyntheticPose, Equatable {
    /// Hip–knee–ankle angle of the bending leg, 180 = straight (both legs straight in a wide stance).
    public var kneeAngle: Double
    /// The leg that bends.
    public var side: PersonSide

    public init(kneeAngle: Double = 178, side: PersonSide = .left) {
        self.kneeAngle = kneeAngle
        self.side = side
    }

    public static func lerp(_ a: Self, _ b: Self, _ s: Double) -> Self {
        Self(kneeAngle: mix(a.kneeAngle, b.kneeAngle, s), side: s > 0 ? b.side : a.side)
    }

    public var body: Body {
        let t = Segment.thigh, sh = Segment.shin, leg = t + sh
        let g: Double = side == .left ? 1 : -1
        let feet = 0.45, hipHalf = 0.11
        // distance hip → ankle of the bending leg; the straight leg keeps the full length
        let db = (t * t + sh * sh - 2 * t * sh * cos(rad(kneeAngle))).squareRoot()
        let c = (leg * leg - db * db) / (4 * (feet - hipHalf))  // pelvis shift toward the bending side
        let y = Swift.max(0, leg * leg - pow(c + feet - hipHalf, 2)).squareRoot()
        let hipU = 0.08 + y
        var j: [LandmarkName: BodyPoint] = [:]
        let bentAnkle = (g * feet, 0.08), bentHip = (g * (c + hipHalf), hipU)
        // the knee pushes out, away from the midline
        let knees = circles(bentHip, t, bentAnkle, sh)
        let bentKnee = knees.max { g * $0.0 < g * $1.0 }!
        j[joint(side, "ankle")] = BodyPoint(f: 0, u: bentAnkle.1, lat: bentAnkle.0)
        j[joint(side, "knee")] = BodyPoint(f: 0.05, u: bentKnee.1, lat: bentKnee.0)
        j[joint(side, "hip")] = BodyPoint(f: 0, u: hipU, lat: bentHip.0)
        let other = side.opposite
        let oHip = BodyPoint(f: 0, u: hipU, lat: g * (c - hipHalf))
        let oAnkle = BodyPoint(f: 0, u: 0.08, lat: -g * feet)
        let k = t / leg
        j[joint(other, "hip")] = oHip
        j[joint(other, "ankle")] = oAnkle
        j[joint(other, "knee")] = BodyPoint(f: 0, u: mix(oHip.u, oAnkle.u, k), lat: mix(oHip.lat, oAnkle.lat, k))
        for (s, gs) in sides {
            let shoulder = BodyPoint(f: 0.05, u: hipU + Segment.torso, lat: g * c + gs * 0.19)
            // hands together in front of the chest
            j[joint(s, "shoulder")] = shoulder
            j[joint(s, "elbow")] = shoulder.adding(f: 0.12, u: -0.26, lat: gs * 0.02)
            j[joint(s, "wrist")] = BodyPoint(f: 0.32, u: hipU + Segment.torso - 0.2, lat: g * c + gs * 0.04)
        }
        j[.nose] = BodyPoint(f: 0.1, u: hipU + Segment.torso + Segment.neck, lat: g * c)
        return completeBody(j)
    }
}

public func sideLungeSequence(reps: [SyntheticRep<SideLungeParams>], start: SideLungeParams = SideLungeParams(),
                              options: SequenceOptions = .init()) -> LandmarkSequence {
    buildSequence(exerciseId: "side_lunge", view: .front, start: start, reps: reps, options: options)
}

// MARK: - Knee push-up (side view)

public struct KneePushupParams: SyntheticPose, Equatable {
    public var elbowAngle: Double
    /// Hip offset from the shoulder–knee line as a fraction of it, + = up.
    public var hipOffset: Double

    public init(elbowAngle: Double, hipOffset: Double = 0) {
        self.elbowAngle = elbowAngle
        self.hipOffset = hipOffset
    }

    public static func lerp(_ a: Self, _ b: Self, _ s: Double) -> Self {
        Self(elbowAngle: mix(a.elbowAngle, b.elbowAngle, s), hipOffset: mix(a.hipOffset, b.hipOffset, s))
    }

    public var body: Body {
        let (shoulder0, elbow0) = arm(wrist: BodyPoint(f: 0, u: 0, lat: 0), elbowAngle: elbowAngle)
        let length = Segment.torso + Segment.thigh
        let kneeU = 0.06
        let kneeF = -(length * length - pow(shoulder0.u - kneeU, 2)).squareRoot()
        let e = (f: kneeF / length, u: (kneeU - shoulder0.u) / length)  // shoulder → knee
        let n = (f: e.u, u: -e.f)
        var j: [LandmarkName: BodyPoint] = [:]
        for (s, g) in sides {
            let lat = g * 0.17
            let shoulder = BodyPoint(f: 0, u: shoulder0.u, lat: lat)
            let hip = BodyPoint(f: e.f * Segment.torso + n.f * hipOffset * length,
                                u: shoulder0.u + e.u * Segment.torso + n.u * hipOffset * length, lat: lat)
            let knee = BodyPoint(f: kneeF, u: kneeU, lat: lat)
            // feet up off the floor behind the knees
            j[joint(s, "shoulder")] = shoulder
            j[joint(s, "elbow")] = BodyPoint(f: elbow0.f, u: elbow0.u, lat: lat)
            j[joint(s, "wrist")] = BodyPoint(f: 0, u: 0, lat: lat)
            j[joint(s, "hip")] = hip
            j[joint(s, "knee")] = knee
            j[joint(s, "ankle")] = knee.adding(f: -Segment.shin * cos(rad(40)), u: Segment.shin * sin(rad(40)), lat: 0)
        }
        j[.nose] = BodyPoint(f: Segment.neck, u: shoulder0.u + 0.02, lat: 0)
        return completeBody(j)
    }
}

public func kneePushupSequence(reps: [SyntheticRep<KneePushupParams>], start: KneePushupParams = KneePushupParams(elbowAngle: 168),
                               options: SequenceOptions = .init()) -> LandmarkSequence {
    buildSequence(exerciseId: "knee_pushup", view: .side, start: start, reps: reps, options: options)
}

// MARK: - Pike push-up (side view)

public struct PikePushupParams: SyntheticPose, Equatable {
    public var elbowAngle: Double
    /// Shoulder → hip rise above horizontal, degrees: 45 = a high pike, lower = hips dropping.
    public var hipRise: Double

    public init(elbowAngle: Double, hipRise: Double = 45) {
        self.elbowAngle = elbowAngle
        self.hipRise = hipRise
    }

    public static func lerp(_ a: Self, _ b: Self, _ s: Double) -> Self {
        Self(elbowAngle: mix(a.elbowAngle, b.elbowAngle, s), hipRise: mix(a.hipRise, b.hipRise, s))
    }

    public var body: Body {
        let (shoulder0, elbow0) = arm(wrist: BodyPoint(f: 0, u: 0, lat: 0), elbowAngle: elbowAngle)
        let r = rad(hipRise), leg = Segment.thigh + Segment.shin
        let hip0 = shoulder0.adding(f: -Segment.torso * cos(r), u: Segment.torso * sin(r), lat: 0)
        let ankleF = hip0.f - Swift.max(0, leg * leg - pow(hip0.u - 0.08, 2)).squareRoot()
        let k = Segment.thigh / leg
        var j: [LandmarkName: BodyPoint] = [:]
        for (s, g) in sides {
            let lat = g * 0.17
            j[joint(s, "shoulder")] = BodyPoint(f: 0, u: shoulder0.u, lat: lat)
            j[joint(s, "elbow")] = BodyPoint(f: elbow0.f, u: elbow0.u, lat: lat)
            j[joint(s, "wrist")] = BodyPoint(f: 0, u: 0, lat: lat)
            j[joint(s, "hip")] = BodyPoint(f: hip0.f, u: hip0.u, lat: lat)
            j[joint(s, "knee")] = BodyPoint(f: mix(hip0.f, ankleF, k), u: mix(hip0.u, 0.08, k), lat: lat)
            j[joint(s, "ankle")] = BodyPoint(f: ankleF, u: 0.08, lat: lat)
        }
        // the head continues the torso line down toward the hands
        j[.nose] = BodyPoint(f: Segment.neck * cos(r), u: shoulder0.u - Segment.neck * sin(r), lat: 0)
        return completeBody(j)
    }
}

public func pikePushupSequence(reps: [SyntheticRep<PikePushupParams>], start: PikePushupParams = PikePushupParams(elbowAngle: 168),
                               options: SequenceOptions = .init()) -> LandmarkSequence {
    buildSequence(exerciseId: "pike_pushup", view: .side, start: start, reps: reps, options: options)
}

// MARK: - Chair dips (side view)

public struct DipParams: SyntheticPose, Equatable {
    public var elbowAngle: Double

    public init(elbowAngle: Double) { self.elbowAngle = elbowAngle }

    public static func lerp(_ a: Self, _ b: Self, _ s: Double) -> Self { Self(elbowAngle: mix(a.elbowAngle, b.elbowAngle, s)) }

    public var body: Body {
        let seat = 0.45
        let (shoulder0, elbow0) = arm(wrist: BodyPoint(f: 0, u: seat, lat: 0), elbowAngle: elbowAngle)
        let hip0 = shoulder0.adding(f: 0.08, u: -Segment.torso, lat: 0)
        let ankle0 = (0.85, 0.08)
        // the knee is the upper intersection: bent knees, feet on the floor in front
        let knee0 = circles((hip0.f, hip0.u), Segment.thigh, ankle0, Segment.shin).max { $0.1 < $1.1 }!
        var j: [LandmarkName: BodyPoint] = [:]
        for (s, g) in sides {
            j[joint(s, "shoulder")] = BodyPoint(f: shoulder0.f, u: shoulder0.u, lat: g * 0.19)
            j[joint(s, "elbow")] = BodyPoint(f: elbow0.f, u: elbow0.u, lat: g * 0.19)
            j[joint(s, "wrist")] = BodyPoint(f: 0, u: seat, lat: g * 0.17)
            j[joint(s, "hip")] = BodyPoint(f: hip0.f, u: hip0.u, lat: g * 0.11)
            j[joint(s, "knee")] = BodyPoint(f: knee0.0, u: knee0.1, lat: g * 0.11)
            j[joint(s, "ankle")] = BodyPoint(f: ankle0.0, u: ankle0.1, lat: g * 0.11)
        }
        j[.nose] = shoulder0.adding(f: 0.08, u: Segment.neck, lat: 0)
        return completeBody(j)
    }
}

public func dipSequence(reps: [SyntheticRep<DipParams>], start: DipParams = DipParams(elbowAngle: 168),
                        options: SequenceOptions = .init()) -> LandmarkSequence {
    buildSequence(exerciseId: "chair_dips", view: .side, start: start, reps: reps, options: options)
}

// MARK: - One leg up: skater, butt kicks (front view)

public struct OneLegParams: SyntheticPose, Equatable {
    /// The leg off the floor.
    public var liftSide: PersonSide
    /// The lifted thigh from vertical, degrees: + forward, − back.
    public var thigh: Double
    /// The lifted knee's bend, degrees: 0 = straight, the shin folds back.
    public var kneeBend: Double
    /// Hip–knee–ankle angle of the standing leg.
    public var stanceKnee: Double
    /// Whole body sideways, meters (+ = the person's left).
    public var shift: Double
    /// The lifted leg turned out to its side, degrees (a check opens the knee out).
    public var thighOut: Double
    /// Hands up in a guard instead of hanging (the strikes and the check).
    public var guardUp: Bool

    public init(liftSide: PersonSide = .right, thigh: Double = 0, kneeBend: Double = 0, stanceKnee: Double = 176, shift: Double = 0,
                thighOut: Double = 0, guardUp: Bool = false) {
        self.liftSide = liftSide
        self.thigh = thigh
        self.kneeBend = kneeBend
        self.stanceKnee = stanceKnee
        self.shift = shift
        self.thighOut = thighOut
        self.guardUp = guardUp
    }

    public static func lerp(_ a: Self, _ b: Self, _ s: Double) -> Self {
        Self(liftSide: s > 0 ? b.liftSide : a.liftSide, thigh: mix(a.thigh, b.thigh, s), kneeBend: mix(a.kneeBend, b.kneeBend, s),
             stanceKnee: mix(a.stanceKnee, b.stanceKnee, s), shift: mix(a.shift, b.shift, s), thighOut: mix(a.thighOut, b.thighOut, s),
             guardUp: s > 0 ? b.guardUp : a.guardUp)
    }

    /// A high knee (knee drive): the thigh near horizontal in front, the shin hanging.
    public static func kneeDrive(_ side: PersonSide) -> Self { Self(liftSide: side, thigh: 80, kneeBend: 80) }

    /// A skater landing: the lifted leg trails behind, the body moves toward the standing leg.
    public static func skater(landingOn side: PersonSide) -> Self {
        Self(liftSide: side.opposite, thigh: -20, kneeBend: 70, stanceKnee: 140, shift: side == .left ? 0.25 : -0.25)
    }

    /// A butt kick: the heel comes up behind, the knee points down.
    public static func buttKick(_ side: PersonSide) -> Self { Self(liftSide: side, thigh: 0, kneeBend: 150) }

    public var body: Body {
        let stance = liftSide.opposite
        let a = rad((180 - stanceKnee) / 2)
        var j: [LandmarkName: BodyPoint] = [:]
        let gs: Double = stance == .left ? 1 : -1
        let ankle = BodyPoint(f: 0, u: 0.08, lat: gs * 0.11 + shift)
        let knee = BodyPoint(f: Segment.shin * sin(a), u: ankle.u + Segment.shin * cos(a), lat: ankle.lat)
        let hipU = knee.u + Segment.thigh * cos(a)
        j[joint(stance, "ankle")] = ankle
        j[joint(stance, "knee")] = knee
        j[joint(stance, "hip")] = BodyPoint(f: 0, u: hipU, lat: ankle.lat)
        let lHip = BodyPoint(f: 0, u: hipU, lat: -gs * 0.11 + shift)
        let t = rad(thigh), sh = rad(thigh - kneeBend)
        let o = rad(thighOut), go: Double = liftSide == .left ? 1 : -1
        let lKnee = lHip.adding(f: Segment.thigh * sin(t) * cos(o), u: -Segment.thigh * cos(t), lat: go * Segment.thigh * sin(t) * sin(o))
        j[joint(liftSide, "hip")] = lHip
        j[joint(liftSide, "knee")] = lKnee
        j[joint(liftSide, "ankle")] = lKnee.adding(f: Segment.shin * sin(sh) * cos(o), u: -Segment.shin * cos(sh),
                                                   lat: go * Segment.shin * sin(sh) * sin(o))
        for (s, g) in sides {
            let shoulder = BodyPoint(f: 0.05, u: hipU + Segment.torso, lat: g * 0.19 + shift)
            if guardUp {
                // fists at the chin, elbows tucked
                j[joint(s, "shoulder")] = shoulder
                j[joint(s, "elbow")] = shoulder.adding(f: 0.12, u: -0.22, lat: -g * 0.03)
                j[joint(s, "wrist")] = shoulder.adding(f: 0.2, u: 0.03, lat: -g * 0.08)
            } else {
                armsDown(&j, s, shoulder)
            }
        }
        j[.nose] = BodyPoint(f: 0.1, u: hipU + Segment.torso + Segment.neck, lat: shift)
        return completeBody(j)
    }
}

public func oneLegSequence(exerciseId: String, reps: [SyntheticRep<OneLegParams>], start: OneLegParams = OneLegParams(),
                           options: SequenceOptions = .init()) -> LandmarkSequence {
    buildSequence(exerciseId: exerciseId, view: .front, start: start, reps: reps, options: options)
}
