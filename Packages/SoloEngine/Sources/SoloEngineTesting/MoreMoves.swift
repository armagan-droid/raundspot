import Foundation
import SoloEngine

// Synthetic bodies for the templates added on 2026-12-20 (specs/04 "Ek hareketler", T8.26).
// Same body space as `Body.swift`: f forward, u up from the floor, lat the person's left.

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

private func armsDown(_ j: inout [LandmarkName: BodyPoint], _ s: PersonSide, _ shoulder: BodyPoint) {
    j[joint(s, "shoulder")] = shoulder
    j[joint(s, "elbow")] = shoulder.adding(f: 0.03, u: -Segment.upperArm, lat: 0)
    j[joint(s, "wrist")] = shoulder.adding(f: 0.08, u: -Segment.upperArm - Segment.forearm, lat: 0)
}

/// Hands clasped in front of the chest.
private func armsClasped(_ j: inout [LandmarkName: BodyPoint], _ s: PersonSide, _ g: Double, _ shoulder: BodyPoint) {
    j[joint(s, "shoulder")] = shoulder
    j[joint(s, "elbow")] = shoulder.adding(f: 0.12, u: -0.26, lat: g * 0.02)
    j[joint(s, "wrist")] = BodyPoint(f: shoulder.f + 0.27, u: shoulder.u - 0.2, lat: shoulder.lat - g * 0.15)
}

/// The core joints of a body, for rebuilding hands and face after a change.
private func core(_ body: Body) -> [LandmarkName: BodyPoint] {
    Dictionary(uniqueKeysWithValues: CoreJoint.names.map { ($0, body[$0]!) })
}

// MARK: - Tuck jump (front view)

public struct TuckParams: SyntheticPose, Equatable {
    /// Both thighs from vertical, degrees forward.
    public var thigh: Double
    /// Knee bend, degrees (0 = straight).
    public var kneeBend: Double

    public init(thigh: Double = 0, kneeBend: Double = 4) {
        self.thigh = thigh
        self.kneeBend = kneeBend
    }

    public static func lerp(_ a: Self, _ b: Self, _ s: Double) -> Self {
        Self(thigh: mix(a.thigh, b.thigh, s), kneeBend: mix(a.kneeBend, b.kneeBend, s))
    }

    public var body: Body {
        let t = rad(thigh), sh = rad(thigh - kneeBend)
        let hipU = 0.08 + Segment.thigh + Segment.shin
        var j: [LandmarkName: BodyPoint] = [:]
        for (s, g) in sides {
            let hip = BodyPoint(f: 0, u: hipU, lat: g * 0.11)
            let knee = hip.adding(f: Segment.thigh * sin(t), u: -Segment.thigh * cos(t), lat: 0)
            j[joint(s, "hip")] = hip
            j[joint(s, "knee")] = knee
            j[joint(s, "ankle")] = knee.adding(f: Segment.shin * sin(sh), u: -Segment.shin * cos(sh), lat: 0)
            // arms swing down toward the knees as they come up
            let shoulder = BodyPoint(f: 0.05, u: hipU + Segment.torso, lat: g * 0.19)
            let a = rad(30 + 0.6 * thigh)
            j[joint(s, "shoulder")] = shoulder
            j[joint(s, "elbow")] = shoulder.adding(f: Segment.upperArm * sin(a), u: -Segment.upperArm * cos(a), lat: 0)
            j[joint(s, "wrist")] = shoulder.adding(f: (Segment.upperArm + Segment.forearm) * sin(a),
                                                   u: -(Segment.upperArm + Segment.forearm) * cos(a), lat: 0)
        }
        j[.nose] = BodyPoint(f: 0.1, u: hipU + Segment.torso + Segment.neck, lat: 0)
        return completeBody(j)
    }
}

// MARK: - Sumo squat (front view)

public struct SumoParams: SyntheticPose, Equatable {
    /// Hip–knee–ankle angle seen from the front, both legs.
    public var kneeAngle: Double

    public init(kneeAngle: Double = 178) { self.kneeAngle = kneeAngle }

    public static func lerp(_ a: Self, _ b: Self, _ s: Double) -> Self { Self(kneeAngle: mix(a.kneeAngle, b.kneeAngle, s)) }

    public var body: Body {
        let t = Segment.thigh, sh = Segment.shin
        let feet = 0.38, hipHalf = 0.11, w = feet - hipHalf
        let d = (t * t + sh * sh - 2 * t * sh * cos(rad(kneeAngle))).squareRoot()
        let hipU = 0.08 + Swift.max(d * d - w * w, 0).squareRoot()
        var j: [LandmarkName: BodyPoint] = [:]
        for (s, g) in sides {
            let hip = (g * hipHalf, hipU), ankle = (g * feet, 0.08)
            // the knees push out over the toes
            let knee = circles(hip, t, ankle, sh).max { g * $0.0 < g * $1.0 }!
            j[joint(s, "hip")] = BodyPoint(f: 0, u: hip.1, lat: hip.0)
            j[joint(s, "knee")] = BodyPoint(f: 0, u: knee.1, lat: knee.0)
            j[joint(s, "ankle")] = BodyPoint(f: 0, u: ankle.1, lat: ankle.0)
            armsClasped(&j, s, g, BodyPoint(f: 0.03, u: hipU + Segment.torso, lat: g * 0.19))
        }
        j[.nose] = BodyPoint(f: 0.1, u: hipU + Segment.torso + Segment.neck, lat: 0)
        return completeBody(j)
    }
}

// MARK: - Curtsy lunge (front view)

public struct CurtsyParams: SyntheticPose, Equatable {
    /// 0 = standing, 1 = the deep curtsy.
    public var depth: Double
    /// The leg that crosses behind.
    public var backLeg: PersonSide

    public init(depth: Double = 0, backLeg: PersonSide = .right) {
        self.depth = depth
        self.backLeg = backLeg
    }

    public static func lerp(_ a: Self, _ b: Self, _ s: Double) -> Self {
        Self(depth: mix(a.depth, b.depth, s), backLeg: s > 0 ? b.backLeg : a.backLeg)
    }

    public var body: Body {
        let front = backLeg.opposite
        let gf: Double = front == .left ? 1 : -1
        // front leg: the shin tilts forward, the knee closes to 180 − 90·depth
        let theta = rad(180 - 90 * depth), alpha = rad(25 * depth)
        let ankle = (0.0, 0.08)
        let knee = (ankle.0 + Segment.shin * sin(alpha), ankle.1 + Segment.shin * cos(alpha))
        let down = atan2(ankle.1 - knee.1, ankle.0 - knee.0)
        let cand = [down + theta, down - theta].map { (knee.0 + Segment.thigh * cos($0), knee.1 + Segment.thigh * sin($0)) }
        let hip = cand.max { $0.1 < $1.1 }!
        var j: [LandmarkName: BodyPoint] = [:]
        j[joint(front, "ankle")] = BodyPoint(f: ankle.0, u: ankle.1, lat: gf * 0.12)
        j[joint(front, "knee")] = BodyPoint(f: knee.0, u: knee.1, lat: gf * 0.12)
        j[joint(front, "hip")] = BodyPoint(f: hip.0, u: hip.1, lat: gf * 0.11)
        // back leg: steps behind and across, the ankle on the front leg's side
        let bHip = (hip.0, hip.1)
        let bAnkle = (mix(0, -0.4, depth), mix(0.08, 0.1, depth))
        let bLat = mix(-gf * 0.11, gf * 0.06, depth)
        let bKnee = circles(bHip, Segment.thigh, bAnkle, Segment.shin).min { $0.1 < $1.1 }!
        j[joint(backLeg, "hip")] = BodyPoint(f: bHip.0, u: bHip.1, lat: -gf * 0.11)
        j[joint(backLeg, "knee")] = BodyPoint(f: bKnee.0, u: bKnee.1, lat: mix(-gf * 0.11, bLat, 0.6))
        j[joint(backLeg, "ankle")] = BodyPoint(f: bAnkle.0, u: bAnkle.1, lat: bLat)
        for (s, g) in sides { armsClasped(&j, s, g, BodyPoint(f: hip.0 + 0.04, u: hip.1 + Segment.torso, lat: g * 0.19)) }
        j[.nose] = BodyPoint(f: hip.0 + 0.1, u: hip.1 + Segment.torso + Segment.neck, lat: 0)
        return completeBody(j)
    }
}

// MARK: - Good morning (side view)

public struct HingeParams: SyntheticPose, Equatable {
    /// Shoulder–hip–knee angle: 180 upright, ~95 hinged.
    public var hipAngle: Double
    /// Hip–knee–ankle angle (soft knees).
    public var kneeAngle: Double

    public init(hipAngle: Double = 178, kneeAngle: Double = 172) {
        self.hipAngle = hipAngle
        self.kneeAngle = kneeAngle
    }

    public static func lerp(_ a: Self, _ b: Self, _ s: Double) -> Self {
        Self(hipAngle: mix(a.hipAngle, b.hipAngle, s), kneeAngle: mix(a.kneeAngle, b.kneeAngle, s))
    }

    public var body: Body {
        let b = rad(180 - kneeAngle) / 2
        let knee = BodyPoint(f: Segment.shin * sin(b), u: 0.08 + Segment.shin * cos(b), lat: 0)
        let hip = knee.adding(f: -Segment.thigh * sin(b), u: Segment.thigh * cos(b), lat: 0)
        let lean = rad(180 - hipAngle) - b
        let up = (f: sin(lean), u: cos(lean)), fwd = (f: cos(lean), u: -sin(lean))
        let shoulder = hip.adding(f: Segment.torso * up.f, u: Segment.torso * up.u, lat: 0)
        var j: [LandmarkName: BodyPoint] = [:]
        for (s, g) in sides {
            j[joint(s, "ankle")] = BodyPoint(f: 0, u: 0.08, lat: g * 0.11)
            j[joint(s, "knee")] = BodyPoint(f: knee.f, u: knee.u, lat: g * 0.11)
            j[joint(s, "hip")] = BodyPoint(f: hip.f, u: hip.u, lat: g * 0.11)
            let sh = BodyPoint(f: shoulder.f, u: shoulder.u, lat: g * 0.19)
            // hands behind the head, elbows out
            j[joint(s, "shoulder")] = sh
            j[joint(s, "elbow")] = sh.adding(f: 0.18 * up.f - 0.04 * fwd.f, u: 0.18 * up.u - 0.04 * fwd.u, lat: g * 0.1)
            j[joint(s, "wrist")] = sh.adding(f: 0.3 * up.f - 0.1 * fwd.f, u: 0.3 * up.u - 0.1 * fwd.u, lat: -g * 0.12)
        }
        j[.nose] = shoulder.adding(f: Segment.neck * up.f + 0.06 * fwd.f, u: Segment.neck * up.u + 0.06 * fwd.u, lat: 0)
        return completeBody(j)
    }
}

// MARK: - Glute bridge (side view, lying on the back)

public struct BridgeParams: SyntheticPose, Equatable {
    /// Shoulder–hip–knee angle: ~125 lying with bent knees, ~175 at the top of the bridge.
    public var hipAngle: Double

    public init(hipAngle: Double = 125) { self.hipAngle = hipAngle }

    public static func lerp(_ a: Self, _ b: Self, _ s: Double) -> Self { Self(hipAngle: mix(a.hipAngle, b.hipAngle, s)) }

    public var body: Body {
        let floor = 0.1
        let lift = Swift.min(Swift.max((hipAngle - 125) / 50, 0), 1) * 0.32
        let shoulder = (0.0, floor)
        let hip = ((Segment.torso * Segment.torso - lift * lift).squareRoot(), floor + lift)
        let toShoulder = atan2(shoulder.1 - hip.1, shoulder.0 - hip.0)
        let knee = [toShoulder + rad(hipAngle), toShoulder - rad(hipAngle)]
            .map { (hip.0 + Segment.thigh * cos($0), hip.1 + Segment.thigh * sin($0)) }.max { $0.1 < $1.1 }!
        // the foot on the floor in front of the knee
        let drop = knee.1 - 0.08
        let ankle = (knee.0 + Swift.max(Segment.shin * Segment.shin - drop * drop, 0).squareRoot(), Swift.max(0.08, knee.1 - Segment.shin))
        var j: [LandmarkName: BodyPoint] = [:]
        for (s, g) in sides {
            j[joint(s, "shoulder")] = BodyPoint(f: shoulder.0, u: shoulder.1, lat: g * 0.19)
            j[joint(s, "elbow")] = BodyPoint(f: 0.28, u: 0.06, lat: g * 0.24)
            j[joint(s, "wrist")] = BodyPoint(f: 0.54, u: 0.05, lat: g * 0.24)
            j[joint(s, "hip")] = BodyPoint(f: hip.0, u: hip.1, lat: g * 0.11)
            j[joint(s, "knee")] = BodyPoint(f: knee.0, u: knee.1, lat: g * 0.11)
            j[joint(s, "ankle")] = BodyPoint(f: ankle.0, u: ankle.1, lat: g * 0.11)
        }
        j[.nose] = BodyPoint(f: -Segment.neck, u: floor + 0.1, lat: 0)
        return completeBody(j)
    }
}

// MARK: - Donkey kick (side view, on hands and knees)

public struct QuadrupedParams: SyntheticPose, Equatable {
    /// The kicking thigh from straight down, degrees back (knee kept at 90°).
    public var kick: Double
    public var kickSide: PersonSide

    public init(kick: Double = 0, kickSide: PersonSide = .left) {
        self.kick = kick
        self.kickSide = kickSide
    }

    public static func lerp(_ a: Self, _ b: Self, _ s: Double) -> Self {
        Self(kick: mix(a.kick, b.kick, s), kickSide: s > 0 ? b.kickSide : a.kickSide)
    }

    public var body: Body {
        let hipU = 0.08 + Segment.thigh, shoulderU = Segment.upperArm + Segment.forearm + 0.05
        let shoulderF = (Segment.torso * Segment.torso - pow(shoulderU - hipU, 2)).squareRoot()
        var j: [LandmarkName: BodyPoint] = [:]
        for (s, g) in sides {
            let hip = BodyPoint(f: 0, u: hipU, lat: g * 0.11)
            j[joint(s, "hip")] = hip
            let shoulder = BodyPoint(f: shoulderF, u: shoulderU, lat: g * 0.19)
            j[joint(s, "shoulder")] = shoulder
            j[joint(s, "elbow")] = shoulder.adding(f: 0, u: -Segment.upperArm, lat: 0)
            j[joint(s, "wrist")] = shoulder.adding(f: 0, u: -Segment.upperArm - Segment.forearm, lat: 0)
            let a = s == kickSide ? rad(kick) : 0
            let thighDir = (f: -sin(a), u: -cos(a)), shinDir = (f: -cos(a), u: sin(a))
            let knee = hip.adding(f: Segment.thigh * thighDir.f, u: Segment.thigh * thighDir.u, lat: 0)
            j[joint(s, "knee")] = knee
            j[joint(s, "ankle")] = knee.adding(f: Segment.shin * shinDir.f, u: Segment.shin * shinDir.u, lat: 0)
        }
        j[.nose] = BodyPoint(f: shoulderF + Segment.neck, u: shoulderU + 0.05, lat: 0)
        return completeBody(j)
    }
}

// MARK: - Push-ups on a slope: incline (hands up), decline (feet up) (side view)

public struct SlopePushupParams: SyntheticPose, Equatable {
    public var elbowAngle: Double
    /// Wrist and ankle heights, meters (a chair seat is ~0.45).
    public var handU: Double
    public var footU: Double
    /// Hip offset from the shoulder–ankle line as a fraction of it, + = up.
    public var hipOffset: Double

    public init(elbowAngle: Double, handU: Double, footU: Double, hipOffset: Double = 0) {
        self.elbowAngle = elbowAngle
        self.handU = handU
        self.footU = footU
        self.hipOffset = hipOffset
    }

    public static func incline(_ elbow: Double, hipOffset: Double = 0) -> Self { Self(elbowAngle: elbow, handU: 0.45, footU: 0.08, hipOffset: hipOffset) }
    public static func decline(_ elbow: Double, hipOffset: Double = 0) -> Self { Self(elbowAngle: elbow, handU: 0, footU: 0.5, hipOffset: hipOffset) }

    public static func lerp(_ a: Self, _ b: Self, _ s: Double) -> Self {
        Self(elbowAngle: mix(a.elbowAngle, b.elbowAngle, s), handU: mix(a.handU, b.handU, s), footU: mix(a.footU, b.footU, s),
             hipOffset: mix(a.hipOffset, b.hipOffset, s))
    }

    public var body: Body {
        let a = Segment.upperArm, b = Segment.forearm
        let d = (a * a + b * b - 2 * a * b * cos(rad(elbowAngle))).squareRoot()
        let y0 = (b * b - a * a + d * d) / (2 * d)
        let h = Swift.max(0, b * b - y0 * y0).squareRoot()
        let shoulderU = handU + d
        let length = Segment.torso + Segment.thigh + Segment.shin
        let ankleF = -(length * length - pow(shoulderU - footU, 2)).squareRoot()
        let e = (f: ankleF / length, u: (footU - shoulderU) / length)
        let n = (f: e.u, u: -e.f)
        var j: [LandmarkName: BodyPoint] = [:]
        for (s, g) in sides {
            let lat = g * 0.17
            let shoulder = BodyPoint(f: 0, u: shoulderU, lat: lat)
            let hip = BodyPoint(f: e.f * Segment.torso + n.f * hipOffset * length,
                                u: shoulderU + e.u * Segment.torso + n.u * hipOffset * length, lat: lat)
            let ankle = BodyPoint(f: ankleF, u: footU, lat: lat)
            let k = Segment.thigh / (Segment.thigh + Segment.shin)
            j[joint(s, "shoulder")] = shoulder
            j[joint(s, "elbow")] = BodyPoint(f: -h, u: handU + y0, lat: lat)
            j[joint(s, "wrist")] = BodyPoint(f: 0, u: handU, lat: lat)
            j[joint(s, "hip")] = hip
            j[joint(s, "knee")] = BodyPoint(f: mix(hip.f, ankle.f, k), u: mix(hip.u, ankle.u, k), lat: lat)
            j[joint(s, "ankle")] = ankle
        }
        j[.nose] = BodyPoint(f: Segment.neck * -e.f, u: shoulderU + Segment.neck * -e.u + 0.02, lat: 0)
        return completeBody(j)
    }
}

// MARK: - Crunch and sit-up (side view, lying on the back, knees bent)

public struct SitupParams: SyntheticPose, Equatable {
    /// The torso's rise from the floor, degrees (0 = lying).
    public var rise: Double

    public init(rise: Double = 0) { self.rise = rise }

    public static func lerp(_ a: Self, _ b: Self, _ s: Double) -> Self { Self(rise: mix(a.rise, b.rise, s)) }

    public var body: Body {
        let hip = (0.0, 0.1), ankle = (0.62, 0.08)
        let knee = circles(hip, Segment.thigh, ankle, Segment.shin).max { $0.1 < $1.1 }!
        let r = rad(rise)
        let up = (f: -cos(r), u: sin(r))  // hip → shoulder
        let perp = (f: sin(r), u: cos(r))  // the chest side
        let shoulder = (hip.0 + Segment.torso * up.f, hip.1 + Segment.torso * up.u)
        var j: [LandmarkName: BodyPoint] = [:]
        for (s, g) in sides {
            j[joint(s, "hip")] = BodyPoint(f: hip.0, u: hip.1, lat: g * 0.11)
            j[joint(s, "knee")] = BodyPoint(f: knee.0, u: knee.1, lat: g * 0.11)
            j[joint(s, "ankle")] = BodyPoint(f: ankle.0, u: ankle.1, lat: g * 0.11)
            let sh = BodyPoint(f: shoulder.0, u: shoulder.1, lat: g * 0.19)
            // arms crossed on the chest
            j[joint(s, "shoulder")] = sh
            j[joint(s, "elbow")] = sh.adding(f: -0.12 * up.f + 0.12 * perp.f, u: -0.12 * up.u + 0.12 * perp.u, lat: -g * 0.04)
            j[joint(s, "wrist")] = sh.adding(f: 0.02 * up.f + 0.15 * perp.f, u: 0.02 * up.u + 0.15 * perp.u, lat: -g * 0.3)
        }
        j[.nose] = BodyPoint(f: shoulder.0 + Segment.neck * up.f + 0.06 * perp.f, u: shoulder.1 + Segment.neck * up.u + 0.06 * perp.u, lat: 0)
        return completeBody(j)
    }
}

// MARK: - Leg raise (side view, lying flat)

public struct LegRaiseParams: SyntheticPose, Equatable {
    /// Straight legs raised from the floor, degrees.
    public var raise: Double

    public init(raise: Double = 0) { self.raise = raise }

    public static func lerp(_ a: Self, _ b: Self, _ s: Double) -> Self { Self(raise: mix(a.raise, b.raise, s)) }

    public var body: Body {
        let floor = 0.1, r = rad(raise)
        var j: [LandmarkName: BodyPoint] = [:]
        for (s, g) in sides {
            let hip = BodyPoint(f: 0, u: floor, lat: g * 0.11)
            j[joint(s, "hip")] = hip
            j[joint(s, "knee")] = hip.adding(f: Segment.thigh * cos(r), u: Segment.thigh * sin(r), lat: 0)
            j[joint(s, "ankle")] = hip.adding(f: (Segment.thigh + Segment.shin) * cos(r), u: (Segment.thigh + Segment.shin) * sin(r), lat: 0)
            let shoulder = BodyPoint(f: -Segment.torso, u: floor, lat: g * 0.19)
            j[joint(s, "shoulder")] = shoulder
            j[joint(s, "elbow")] = shoulder.adding(f: Segment.upperArm, u: -0.04, lat: g * 0.04)
            j[joint(s, "wrist")] = shoulder.adding(f: Segment.upperArm + Segment.forearm, u: -0.05, lat: g * 0.04)
        }
        j[.nose] = BodyPoint(f: -Segment.torso - Segment.neck, u: floor + 0.08, lat: 0)
        return completeBody(j)
    }
}

// MARK: - Mountain climber (side view, straight-arm plank)

public struct ClimberParams: SyntheticPose, Equatable {
    /// The driving thigh's turn toward the chest from the body line, degrees.
    public var drive: Double
    public var driveSide: PersonSide

    public init(drive: Double = 0, driveSide: PersonSide = .left) {
        self.drive = drive
        self.driveSide = driveSide
    }

    public static func lerp(_ a: Self, _ b: Self, _ s: Double) -> Self {
        Self(drive: mix(a.drive, b.drive, s), driveSide: s > 0 ? b.driveSide : a.driveSide)
    }

    public var body: Body {
        let shoulderU = Segment.upperArm + Segment.forearm
        let length = Segment.torso + Segment.thigh + Segment.shin
        let ankleF = -(length * length - pow(shoulderU - 0.08, 2)).squareRoot()
        let e = (f: ankleF / length, u: (0.08 - shoulderU) / length)  // shoulder → feet
        var j: [LandmarkName: BodyPoint] = [:]
        for (s, g) in sides {
            let lat = g * 0.17
            let shoulder = BodyPoint(f: 0, u: shoulderU, lat: lat)
            let hip = BodyPoint(f: e.f * Segment.torso, u: shoulderU + e.u * Segment.torso, lat: lat)
            j[joint(s, "shoulder")] = shoulder
            j[joint(s, "elbow")] = shoulder.adding(f: 0, u: -Segment.upperArm, lat: 0)
            j[joint(s, "wrist")] = BodyPoint(f: 0, u: 0, lat: lat)
            j[joint(s, "hip")] = hip
            // the driving thigh turns from the body line toward the chest (down and forward); the knee folds
            let a = s == driveSide ? rad(drive) : 0
            let base = atan2(e.u, e.f)
            let thighAngle = base - a  // rotating toward the floor side
            let knee = hip.adding(f: Segment.thigh * cos(thighAngle), u: Segment.thigh * sin(thighAngle), lat: 0)
            let shinAngle = thighAngle - 1.2 * a
            j[joint(s, "knee")] = knee
            j[joint(s, "ankle")] = knee.adding(f: Segment.shin * cos(shinAngle), u: Segment.shin * sin(shinAngle), lat: 0)
        }
        j[.nose] = BodyPoint(f: Segment.neck, u: shoulderU + 0.02, lat: 0)
        return completeBody(j)
    }
}

// MARK: - Burpee (side view): standing → crouch, hands down → plank, and back

public struct BurpeeParams: SyntheticPose, Equatable {
    /// 0 = standing, 0.5 = crouched with the hands on the floor, 1 = plank.
    public var phase: Double

    public init(phase: Double = 0) { self.phase = phase }

    public static func lerp(_ a: Self, _ b: Self, _ s: Double) -> Self { Self(phase: mix(a.phase, b.phase, s)) }

    static let stand: Body = SquatParams(kneeAngle: 178, torsoLean: 3).body

    static let crouch: Body = {
        var c = core(SquatParams(kneeAngle: 60, torsoLean: 50).body)
        for (s, g) in sides {
            let sh = c[joint(s, "shoulder")]!
            let wrist = BodyPoint(f: sh.f + 0.12, u: 0.05, lat: g * 0.17)
            c[joint(s, "wrist")] = wrist
            c[joint(s, "elbow")] = BodyPoint(f: mix(sh.f, wrist.f, 0.5), u: mix(sh.u, wrist.u, 0.5), lat: g * 0.18)
        }
        return completeBody(c)
    }()

    static let plank: Body = {
        // hands where the crouch put them, feet jumped back
        let hands = crouch[.leftWrist]!.f
        return PushupParams(elbowAngle: 172).body.mapValues { $0.adding(f: hands, u: 0.05, lat: 0) }
    }()

    public var body: Body {
        let (a, b, s) = phase <= 0.5 ? (Self.stand, Self.crouch, phase * 2) : (Self.crouch, Self.plank, phase * 2 - 1)
        var out = Body()
        for (k, p) in a {
            let q = b[k]!
            out[k] = BodyPoint(f: mix(p.f, q.f, s), u: mix(p.u, q.u, s), lat: mix(p.lat, q.lat, s))
        }
        return out
    }
}
