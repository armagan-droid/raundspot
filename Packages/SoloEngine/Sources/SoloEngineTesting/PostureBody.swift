import Foundation
import SoloEngine

/// A standing body with known posture geometry, as 2D image landmarks (specs/07 AC-7.1, AC-7.5).
/// Lengths are in image-height units; x is divided by the aspect at the end.
public enum PostureBody {
    public struct Front: Sendable {
        public var shoulderTiltDeg = 0.0
        public var hipTiltDeg = 0.0
        public var eyeTiltDeg = 0.0
        /// Nose offset from the shoulder midpoint over shoulder width.
        public var headShift = 0.0
        /// Knee shift toward the midline over the leg length (both knees).
        public var kneeIn = 0.0
        public init() {}
    }

    public struct Side: Sendable {
        public var facingRight = true
        /// Ear ahead of the shoulder over torso length.
        public var headForward = 0.0
        /// Hip→shoulder line from vertical, forward (°).
        public var trunkLeanDeg = 0.0
        /// Knee behind the hip–ankle line over its length.
        public var kneeBack = 0.0
        public init() {}
    }

    private struct P { var x: Double; var y: Double }

    private static func frame(_ pts: [LandmarkName: (P, Double)], t: Double, aspect: Double, cameraTiltDeg: Double) -> Frame {
        var image = Array(repeating: Landmark.missing, count: LandmarkName.count)
        let a = -cameraTiltDeg * .pi / 180, cx = 0.5 * aspect, cy = 0.5
        for (n, (p, vis)) in pts {
            // a phone turned clockwise shows the scene turned counter-clockwise
            let x = p.x - cx, y = p.y - cy
            let rx = cx + x * cos(a) - y * sin(a), ry = cy + x * sin(a) + y * cos(a)
            image[n.index] = Landmark(x: rx / aspect, y: ry, z: 0, visibility: vis)
        }
        return Frame(t: t, image: image, world: Array(repeating: .missing, count: LandmarkName.count), imageAspect: aspect)
    }

    private static func rotate(_ p: P, around c: P, deg: Double) -> P {
        let a = deg * .pi / 180, x = p.x - c.x, y = p.y - c.y
        return P(x: c.x + x * cos(a) - y * sin(a), y: c.y + x * sin(a) + y * cos(a))
    }

    public static func front(_ b: Front, t: Double = 0, aspect: Double = 9.0 / 16.0, cameraTiltDeg: Double = 0, jitter: Double = 0) -> Frame {
        let cx = 0.5 * aspect
        let hipC = P(x: cx, y: 0.55), shC = P(x: cx, y: 0.30)
        // the person's left is on the image's right (unmirrored camera); positive tilt raises the left side
        let lh = rotate(P(x: cx + 0.08, y: 0.55), around: hipC, deg: -b.hipTiltDeg)
        let rh = rotate(P(x: cx - 0.08, y: 0.55), around: hipC, deg: -b.hipTiltDeg)
        let ls = rotate(P(x: cx + 0.10, y: 0.30), around: shC, deg: -b.shoulderTiltDeg)
        let rs = rotate(P(x: cx - 0.10, y: 0.30), around: shC, deg: -b.shoulderTiltDeg)
        let nose = P(x: cx + b.headShift * 0.20, y: 0.20)
        let eyeC = P(x: nose.x, y: 0.185)
        let le = rotate(P(x: eyeC.x + 0.02, y: eyeC.y), around: eyeC, deg: -b.eyeTiltDeg)
        let re = rotate(P(x: eyeC.x - 0.02, y: eyeC.y), around: eyeC, deg: -b.eyeTiltDeg)
        func leg(_ hip: P, toward sign: Double) -> (P, P) {
            let ankle = P(x: hip.x, y: 0.90)
            let s = b.kneeIn * ((0.90 - hip.y))  // shift ≈ ratio × leg length (small angles)
            return (P(x: hip.x + sign * s, y: (hip.y + 0.90) / 2), ankle)
        }
        let (lk, la) = leg(lh, toward: -1), (rk, ra) = leg(rh, toward: 1)
        var pts: [LandmarkName: (P, Double)] = [
            .nose: (nose, 0.9), .leftEye: (le, 0.9), .rightEye: (re, 0.9),
            .leftEar: (P(x: nose.x + 0.035, y: 0.19), 0.8), .rightEar: (P(x: nose.x - 0.035, y: 0.19), 0.8),
            .leftShoulder: (ls, 0.95), .rightShoulder: (rs, 0.95), .leftHip: (lh, 0.95), .rightHip: (rh, 0.95),
            .leftElbow: (P(x: ls.x + 0.02, y: 0.42), 0.9), .rightElbow: (P(x: rs.x - 0.02, y: 0.42), 0.9),
            .leftWrist: (P(x: ls.x + 0.025, y: 0.53), 0.9), .rightWrist: (P(x: rs.x - 0.025, y: 0.53), 0.9),
            .leftKnee: (lk, 0.9), .rightKnee: (rk, 0.9), .leftAnkle: (la, 0.9), .rightAnkle: (ra, 0.9),
        ]
        if jitter != 0 { for (k, v) in pts { pts[k] = (P(x: v.0.x + jitter, y: v.0.y), v.1) } }
        return frame(pts, t: t, aspect: aspect, cameraTiltDeg: cameraTiltDeg)
    }

    public static func side(_ b: Side, t: Double = 0, aspect: Double = 9.0 / 16.0) -> Frame {
        let cx = 0.5 * aspect, f: Double = b.facingRight ? 1 : -1
        let torso = 0.25, lean = b.trunkLeanDeg * .pi / 180
        let hip = P(x: cx, y: 0.55)
        let sh = P(x: hip.x + f * torso * sin(lean), y: hip.y - torso * cos(lean))
        let ear = P(x: sh.x + f * b.headForward * torso, y: sh.y - 0.10)
        let nose = P(x: ear.x + f * 0.035, y: ear.y + 0.01)
        let ankle = P(x: hip.x, y: 0.90)
        let knee = P(x: hip.x - f * b.kneeBack * (ankle.y - hip.y), y: (hip.y + ankle.y) / 2)
        // near side left (seen), far side right (behind, low confidence)
        let pts: [LandmarkName: (P, Double)] = [
            .nose: (nose, 0.9), .leftEye: (P(x: nose.x - f * 0.012, y: nose.y - 0.012), 0.9), .leftEar: (ear, 0.9),
            .leftShoulder: (sh, 0.95), .leftHip: (hip, 0.95), .leftKnee: (knee, 0.9), .leftAnkle: (ankle, 0.9),
            .leftElbow: (P(x: sh.x, y: sh.y + 0.12), 0.9), .leftWrist: (P(x: sh.x + f * 0.01, y: sh.y + 0.23), 0.9),
            .rightShoulder: (P(x: sh.x - f * 0.01, y: sh.y), 0.3), .rightHip: (P(x: hip.x - f * 0.01, y: hip.y), 0.3),
            .rightKnee: (P(x: knee.x - f * 0.01, y: knee.y), 0.3), .rightAnkle: (P(x: ankle.x - f * 0.01, y: ankle.y), 0.3),
            .rightEar: (P(x: ear.x - f * 0.01, y: ear.y), 0.2), .rightEye: (P(x: nose.x - f * 0.02, y: nose.y - 0.012), 0.3),
        ]
        return frame(pts, t: t, aspect: aspect, cameraTiltDeg: 0)
    }
}
