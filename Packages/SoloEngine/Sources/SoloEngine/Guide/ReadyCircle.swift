/// R1's neutral circle around the head (specs/12 R1): it names no side and no target.
public struct ReadyCircle: Sendable, Equatable {
    public var center: GuidePoint
    /// In image heights.
    public var radius: Double

    /// Radius over the shoulder width.
    static let radiusRatio = 0.5

    /// Nil when the nose or a shoulder is not seen.
    public init?(_ frame: Frame, minVisibility: Double) {
        let nose = frame[image: .nose], l = frame[image: .leftShoulder], r = frame[image: .rightShoulder]
        guard [nose, l, r].allSatisfy({ $0.visibility >= minVisibility && $0.x.isFinite && $0.y.isFinite }) else { return nil }
        let width = JSMath.hypot((l.x - r.x) * frame.imageAspect, l.y - r.y)
        guard width > 0 else { return nil }
        center = GuidePoint(x: nose.x, y: nose.y)
        radius = Self.radiusRatio * width
    }
}
