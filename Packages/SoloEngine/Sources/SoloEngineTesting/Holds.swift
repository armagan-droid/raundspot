import Foundation
import SoloEngine

// Synthetic bodies for the hold templates (specs/04 "Tutuş hareketleri", T8.4).
// Same body space as `Body.swift`: f forward, u up from the floor, lat the person's left.

private func joint(_ side: PersonSide, _ name: String) -> LandmarkName { LandmarkName(side: side, joint: name)! }
private func mix(_ a: Double, _ b: Double, _ s: Double) -> Double { SoloEngineTesting.lerpValue(a, b, s) }
private let sides: [(PersonSide, Double)] = [(.left, 1), (.right, -1)]

private func blend(_ a: Body, _ b: Body, _ s: Double) -> Body {
    var out = Body()
    for (k, p) in a {
        let q = b[k] ?? p
        out[k] = BodyPoint(f: mix(p.f, q.f, s), u: mix(p.u, q.u, s), lat: mix(p.lat, q.lat, s))
    }
    return out
}

// MARK: - Plank (side view)

public struct PlankParams: SyntheticPose, Equatable {
    /// The hips off the shoulder–ankle line, meters: + raised, − sagging.
    public var hip: Double

    public init(hip: Double = 0) { self.hip = hip }

    public static func lerp(_ a: Self, _ b: Self, _ s: Double) -> Self { Self(hip: mix(a.hip, b.hip, s)) }

    public var body: Body {
        var b = BurpeeParams.plank
        for (s, _) in sides {
            b[joint(s, "hip")] = b[joint(s, "hip")]!.adding(f: 0, u: hip, lat: 0)
            b[joint(s, "knee")] = b[joint(s, "knee")]!.adding(f: 0, u: hip * 0.5, lat: 0)
        }
        return b
    }

    /// Lying on the floor, hips down: not a plank.
    public static let floor = PlankParams(hip: -0.3)
}

// MARK: - Side plank (front view, lying on the right side, facing the camera)

public struct SidePlankParams: SyntheticPose, Equatable {
    /// The hips below the shoulder–ankle line, meters.
    public var sag: Double

    public init(sag: Double = 0) { self.sag = sag }

    public static func lerp(_ a: Self, _ b: Self, _ s: Double) -> Self { Self(sag: mix(a.sag, b.sag, s)) }

    public var body: Body {
        // the long axis runs along lat (feet at the person's left side of the frame); the left side is on top
        let ankle = (lat: 0.85, u: 0.05), shoulder = (lat: -0.55, u: 0.5)
        func along(_ k: Double, drop: Double) -> (lat: Double, u: Double) {
            (mix(shoulder.lat, ankle.lat, k), mix(shoulder.u, ankle.u, k) - drop)
        }
        var j: [LandmarkName: BodyPoint] = [:]
        for (s, g) in sides {
            let up = g > 0 ? 1.0 : 0.0
            func put(_ name: String, _ p: (lat: Double, u: Double), stack: Double) {
                j[joint(s, name)] = BodyPoint(f: 0, u: p.u + up * stack, lat: p.lat)
            }
            put("shoulder", along(0, drop: 0), stack: 0.3)
            put("hip", along(0.42, drop: sag), stack: 0.25)
            put("knee", along(0.72, drop: sag * 0.5), stack: 0.15)
            put("ankle", along(1, drop: 0), stack: 0.1)
            if g < 0 {
                // the forearm on the floor under the shoulder, toward the camera
                j[joint(s, "elbow")] = BodyPoint(f: 0, u: 0.05, lat: shoulder.lat + 0.03)
                j[joint(s, "wrist")] = BodyPoint(f: 0.25, u: 0.05, lat: shoulder.lat + 0.05)
            } else {
                // the top hand on the hip
                let hip = j[joint(s, "hip")]!
                j[joint(s, "elbow")] = BodyPoint(f: 0.05, u: hip.u + 0.25, lat: mix(shoulder.lat, hip.lat, 0.5))
                j[joint(s, "wrist")] = hip.adding(f: 0.05, u: 0.05, lat: 0)
            }
        }
        j[.nose] = BodyPoint(f: 0.08, u: shoulder.u + 0.25, lat: shoulder.lat - 0.25)
        return completeBody(j)
    }

    /// Lying on the side, hips on the floor.
    public static let floor = SidePlankParams(sag: 0.32)
}

// MARK: - Guard (front view)

public struct GuardParams: SyntheticPose, Equatable {
    /// 0 = arms hanging, 1 = guard up.
    public var up: Double

    public init(up: Double = 1) { self.up = up }

    public static func lerp(_ a: Self, _ b: Self, _ s: Double) -> Self { Self(up: mix(a.up, b.up, s)) }

    static let down = OneLegParams().body
    static let guarded = OneLegParams(guardUp: true).body

    public var body: Body { blend(Self.down, Self.guarded, up) }
}

// MARK: - Superman (side view, face down)

public struct SupermanParams: SyntheticPose, Equatable {
    /// 0 = flat on the floor, 1 = arms, chest and legs lifted.
    public var lift: Double

    public init(lift: Double = 0) { self.lift = lift }

    public static func lerp(_ a: Self, _ b: Self, _ s: Double) -> Self { Self(lift: mix(a.lift, b.lift, s)) }

    public var body: Body {
        var j: [LandmarkName: BodyPoint] = [:]
        let l = lift
        for (s, g) in sides {
            let hip = BodyPoint(f: 0, u: 0.12, lat: g * 0.11)
            let shoulder = BodyPoint(f: 0.52, u: 0.13 + 0.12 * l, lat: g * 0.18)
            j[joint(s, "hip")] = hip
            j[joint(s, "knee")] = BodyPoint(f: -0.45, u: 0.08 + 0.08 * l, lat: g * 0.1)
            j[joint(s, "ankle")] = BodyPoint(f: -0.88, u: 0.05 + 0.22 * l, lat: g * 0.1)
            j[joint(s, "shoulder")] = shoulder
            j[joint(s, "elbow")] = BodyPoint(f: shoulder.f + 0.3, u: shoulder.u + 0.06 * l - 0.02, lat: g * 0.17)
            j[joint(s, "wrist")] = BodyPoint(f: shoulder.f + 0.58, u: 0.05 + 0.33 * l, lat: g * 0.15)
        }
        j[.nose] = BodyPoint(f: 0.72, u: 0.15 + 0.18 * l, lat: 0)
        return completeBody(j)
    }
}

// MARK: - Wall sit and single-leg balance reuse `SquatParams` and `OneLegParams`.

extension SquatParams {
    /// Back against a wall: upright torso.
    public static func wallSit(_ kneeAngle: Double) -> SquatParams { SquatParams(kneeAngle: kneeAngle, torsoLean: 2) }
}

extension OneLegParams {
    /// Standing on one leg, the other foot lifted behind with a bent knee.
    public static func balance(_ side: PersonSide, thigh: Double = 40) -> OneLegParams {
        OneLegParams(liftSide: side, thigh: thigh, kneeBend: thigh * 2)
    }
}

/// A path through poses at `fps`: each pose is reached after its duration, eased, from the previous one
/// (the same pose twice holds it). Starts at `start`.
public func pathSequence<P: SyntheticPose>(exerciseId: String, view: CameraView, start: P, _ path: [(P, Double)],
                                           facing: FrameOptions.Facing = .right, fps: Double = 30, noise: Double = 0.002,
                                           seed: Int = 1, farSideVisibility: Double = 0.4) -> LandmarkSequence {
    let rng = SeededRandom(seed: seed)
    let step = 1000 / fps
    var frames: [Frame] = []
    var t = 0.0
    var from = start
    for (to, ms) in path {
        let n = Swift.max(1, Int((ms / step).rounded()))
        for i in 0..<n {
            let s = (1 - cos(Double.pi * Double(i + 1) / Double(n))) / 2
            frames.append(toFrame(P.lerp(from, to, s).body, FrameOptions(view: view, facing: facing, t: t, noise: noise, rng: rng,
                                                                          farSideVisibility: farSideVisibility)))
            t += step
        }
        from = to
    }
    return LandmarkSequence(formatVersion: 1, skeleton: .mediapipe33, exerciseId: exerciseId, source: .synthetic,
                            view: view, fps: fps, labels: nil, frames: frames, hasWorld: true)
}
