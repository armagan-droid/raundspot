import Foundation
import SoloEngine

/// A person standing at about 2.5 m, as Vision reports them: jittering joints, and from the side no far joints
/// (the app tests do not link `SoloEngineTesting`).
struct StandingBody {
    private var seed: UInt64 = 11

    private mutating func uniform() -> Double {
        seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return Double(seed >> 33) / Double(1 << 31)
    }

    /// About gaussian: twelve uniforms.
    private mutating func noise() -> Double { ((0..<12).reduce(0.0) { s, _ in s + uniform() } - 6) * 0.002 }

    mutating func frame(_ view: CameraView, t: Double) -> Frame {
        let front: [LandmarkName: (Double, Double)] = [
            .nose: (0, 0.330), .leftEye: (0.011, 0.322), .rightEye: (-0.011, 0.322), .leftEar: (0.02, 0.326), .rightEar: (-0.02, 0.326),
            .leftShoulder: (0.056, 0.388), .rightShoulder: (-0.056, 0.388), .leftElbow: (0.067, 0.455), .rightElbow: (-0.067, 0.455),
            .leftWrist: (0.07, 0.517), .rightWrist: (-0.07, 0.517), .leftHip: (0.045, 0.528), .rightHip: (-0.045, 0.528),
            .leftKnee: (0.045, 0.626), .rightKnee: (-0.045, 0.626), .leftAnkle: (0.045, 0.724), .rightAnkle: (-0.045, 0.724),
        ]
        let side: [LandmarkName: (Double, Double)] = [
            .nose: (0.02, 0.338), .leftEye: (0.013, 0.331), .leftEar: (0, 0.332), .leftShoulder: (0, 0.388), .leftElbow: (0, 0.455),
            .leftWrist: (0.006, 0.517), .leftHip: (0, 0.528), .leftKnee: (0, 0.626), .leftAnkle: (0, 0.724),
        ]
        let aspect = 9.0 / 16.0
        var image = Array(repeating: Landmark(x: 0, y: 0, z: 0, visibility: 0), count: LandmarkName.count)
        for (n, p) in (view == .front ? front : side).sorted(by: { $0.key.index < $1.key.index }) {
            image[n.index] = Landmark(x: 0.5 + (p.0 + noise()) / aspect, y: p.1 + noise(), z: 0, visibility: 0.7)
        }
        return Frame(t: t, image: image, world: Array(repeating: .missing, count: LandmarkName.count), imageAspect: aspect)
    }
}
