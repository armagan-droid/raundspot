import Foundation
import SoloEngine

// The synthetic body of the dumbbell and band moves (specs/04 "Ekipmanlı hareketler", T8.37): legs, a leaning torso and
// two equal arms that bend in one plane. Same body space as `Body.swift`.

private func rad(_ deg: Double) -> Double { deg * Double.pi / 180 }
private func joint(_ side: PersonSide, _ name: String) -> LandmarkName { LandmarkName(side: side, joint: name)! }

public struct EquippedParams: SyntheticPose, Equatable {
    /// Hip–knee–ankle angle, 180 = straight.
    public var knee: Double
    /// Hip→shoulder lean from vertical, degrees forward.
    public var lean: Double
    /// The upper arm from hanging, degrees: 90 = level, 180 = overhead, negative = behind.
    public var arm: Double
    /// Shoulder–elbow–wrist angle, 180 = straight; the forearm bends on in the arm's direction.
    public var elbow: Double
    /// The arms' plane: 0 = forward, 90 = out to the sides.
    public var out: Double
    /// The right arm's `arm` differs by this much.
    public var uneven: Double

    public init(knee: Double = 172, lean: Double = 2, arm: Double = 4, elbow: Double = 168, out: Double = 0, uneven: Double = 0) {
        self.knee = knee
        self.lean = lean
        self.arm = arm
        self.elbow = elbow
        self.out = out
        self.uneven = uneven
    }

    public static func lerp(_ a: Self, _ b: Self, _ s: Double) -> Self {
        func m(_ k: KeyPath<Self, Double>) -> Double { SoloEngineTesting.lerpValue(a[keyPath: k], b[keyPath: k], s) }
        return Self(knee: m(\.knee), lean: m(\.lean), arm: m(\.arm), elbow: m(\.elbow), out: m(\.out), uneven: m(\.uneven))
    }

    public var body: Body {
        let b = rad(180 - knee) / 2, l = rad(lean), o = rad(out)
        let kneeAt = (f: Segment.shin * sin(b), u: 0.08 + Segment.shin * cos(b))
        let hip = (f: kneeAt.f - Segment.thigh * sin(b), u: kneeAt.u + Segment.thigh * cos(b))
        let shoulder = (f: hip.f + Segment.torso * sin(l), u: hip.u + Segment.torso * cos(l))
        var j: [LandmarkName: BodyPoint] = [:]
        for (s, g) in [(PersonSide.left, 1.0), (.right, -1.0)] {
            j[joint(s, "ankle")] = BodyPoint(f: 0, u: 0.08, lat: g * 0.11)
            j[joint(s, "knee")] = BodyPoint(f: kneeAt.f, u: kneeAt.u, lat: g * 0.11)
            j[joint(s, "hip")] = BodyPoint(f: hip.f, u: hip.u, lat: g * 0.11)
            let sh = BodyPoint(f: shoulder.f, u: shoulder.u, lat: g * 0.19)
            func along(_ p: BodyPoint, _ deg: Double, _ length: Double) -> BodyPoint {
                let h = sin(rad(deg)) * length
                return p.adding(f: h * cos(o), u: -cos(rad(deg)) * length, lat: g * h * sin(o))
            }
            let a = arm + (s == .right ? uneven : 0)
            let el = along(sh, a, Segment.upperArm)
            j[joint(s, "shoulder")] = sh
            j[joint(s, "elbow")] = el
            j[joint(s, "wrist")] = along(el, a + 180 - elbow, Segment.forearm)
        }
        j[.nose] = BodyPoint(f: shoulder.f + Segment.neck * sin(l) + 0.05, u: shoulder.u + Segment.neck * cos(l), lat: 0)
        return completeBody(j)
    }

    /// Each move's start and full pose.
    public static let moves: [String: (view: CameraView, start: EquippedParams, full: EquippedParams)] = [
        "db_shoulder_press": (.front, EquippedParams(arm: 55, elbow: 55, out: 90), EquippedParams(arm: 168, elbow: 170, out: 90)),
        "db_curl": (.side, EquippedParams(), EquippedParams(arm: 10, elbow: 42)),
        "db_row": (.side, EquippedParams(knee: 158, lean: 60, arm: 5), EquippedParams(knee: 158, lean: 60, arm: -48, elbow: 85)),
        "goblet_squat": (.side, EquippedParams(arm: 18, elbow: 35), EquippedParams(knee: 90, lean: 28, arm: 40, elbow: 35)),
        "db_rdl": (.side, EquippedParams(knee: 170, arm: 6, elbow: 174), EquippedParams(knee: 160, lean: 70, arm: 2, elbow: 174)),
        "band_row": (.side, EquippedParams(arm: 76, elbow: 170), EquippedParams(arm: -22, elbow: 72)),
        "band_chest_press": (.side, EquippedParams(arm: 5, elbow: 75), EquippedParams(arm: 84, elbow: 170)),
        "band_lateral_raise": (.front, EquippedParams(arm: 14, elbow: 172, out: 90), EquippedParams(arm: 88, elbow: 172, out: 90)),
        "band_squat": (.side, EquippedParams(arm: 25, elbow: 25), EquippedParams(knee: 90, lean: 28, arm: 45, elbow: 25)),
        "band_pulldown": (.front, EquippedParams(arm: 160, elbow: 172, out: 90), EquippedParams(arm: 40, elbow: 40, out: 90)),
    ]
}
