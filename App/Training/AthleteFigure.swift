import SoloEngine
import SwiftUI

/// Whose body the demos draw (specs/04 "Sporcu figürü"): the user's own choice, never read from Apple Health.
enum FigureStyle: String, CaseIterable, Identifiable {
    case female, male
    var id: String { rawValue }
    var title: LocalizedStringKey { LocalizedStringKey("figure." + rawValue) }
}

extension EnvironmentValues {
    /// nil until the user has chosen: the neutral figure.
    @Entry var figureStyle: FigureStyle?
}

/// The demos' body: flat, tapered limbs on the 17 joints, in the view's coordinates. Colors read on light and dark.
struct AthleteFigure {
    /// Proportions, in torso lengths.
    struct Build: Equatable {
        var shoulder: CGFloat, waist: CGFloat, hip: CGFloat, limb: CGFloat, tail: Bool

        static func of(_ s: FigureStyle?) -> Build {
            switch s {
            case .female: Build(shoulder: 0.10, waist: 0.115, hip: 0.175, limb: 0.90, tail: true)
            case .male: Build(shoulder: 0.15, waist: 0.155, hip: 0.155, limb: 1.08, tail: false)
            case nil: Build(shoulder: 0.125, waist: 0.14, hip: 0.165, limb: 0.98, tail: false)
            }
        }
    }

    enum Ink {
        static let skin = rgb(0xCF9068), skinFar = rgb(0xA56D4C)
        static let top = rgb(0x5C6D92)
        static let shorts = Theme.accent, shortsFar = rgb(0xB23A20)
        static let hair = rgb(0x5E3C2B)

        static func rgb(_ h: Int) -> Color {
            Color(red: Double(h >> 16 & 255) / 255, green: Double(h >> 8 & 255) / 255, blue: Double(h & 255) / 255)
        }
    }

    let build: Build
    let side: Bool
    /// The loop's longest torso, in points: a foreshortened torso does not shrink the limbs.
    let torso: CGFloat
    /// Side view: +1 when the upright body faces right on screen.
    let facing: CGFloat
    /// The limbs nearer to the camera in a side view.
    let nearIsRight: Bool

    init(frames: [[LandmarkName: GuidePoint]], view: CameraView, style: FigureStyle?, map: GuideDrawing.Map) {
        build = .of(style)
        side = view == .side
        func mid(_ f: [LandmarkName: GuidePoint], _ a: LandmarkName, _ b: LandmarkName) -> CGPoint { Self.mid(map.pt(f[a]!), map.pt(f[b]!)) }
        torso = frames.map { f in Self.length(mid(f, .leftShoulder, .rightShoulder) - mid(f, .leftHip, .rightHip)) }.max() ?? 1
        let f = frames[0]
        let up = mid(f, .leftShoulder, .rightShoulder) - mid(f, .leftHip, .rightHip)
        let face = map.pt(f[.nose]!) - mid(f, .leftEar, .rightEar)
        facing = up.x * face.y - up.y * face.x >= 0 ? 1 : -1
        // a person facing right in the unmirrored picture shows their right side; mirroring keeps which side is near
        let flipped = map.pt(GuidePoint(x: 1, y: 0)).x < map.pt(GuidePoint(x: 0, y: 0)).x
        nearIsRight = (facing > 0) != flipped
    }

    /// The start pose behind the figure: one flat color.
    func drawGhost(_ pose: [LandmarkName: GuidePoint], _ ctx: inout GraphicsContext, _ map: GuideDrawing.Map, color: Color) {
        ctx.drawLayer { layer in
            layer.opacity = 0.18
            layer.drawLayer { draw(pose, &$0, map, flat: color) }
        }
    }

    func draw(_ pose: [LandmarkName: GuidePoint], _ ctx: inout GraphicsContext, _ map: GuideDrawing.Map) {
        ctx.drawLayer { draw(pose, &$0, map, flat: nil) }
    }

    // MARK: - Parts

    private struct Limb { var hip, knee, ankle: CGPoint }

    private func draw(_ pose: [LandmarkName: GuidePoint], _ ctx: inout GraphicsContext, _ map: GuideDrawing.Map, flat: Color?) {
        let u = torso, b = build
        func pt(_ n: LandmarkName) -> CGPoint { map.pt(pose[n]!) }
        /// One body part: a transparent gap around it, whatever is behind the figure, then its shapes.
        func part(_ shapes: [Path], _ color: Color, gap: Bool = true) {
            if gap, flat == nil {
                ctx.blendMode = .destinationOut
                for s in shapes { ctx.stroke(s, with: .color(.black), style: StrokeStyle(lineWidth: max(u * 0.035, 0.8), lineJoin: .round)) }
                ctx.blendMode = .normal
            }
            for s in shapes { ctx.fill(s, with: .color(flat ?? color)) }
        }
        let shL = pt(.leftShoulder), shR = pt(.rightShoulder), hipL = pt(.leftHip), hipR = pt(.rightHip)
        // the demos move the feet with the body, so the lower ankle is the one on the floor
        let ground = max(pt(.leftAnkle).y, pt(.rightAnkle).y)
        let sh = Self.mid(shL, shR), hip = Self.mid(hipL, hipR), ear = Self.mid(pt(.leftEar), pt(.rightEar)), nose = pt(.nose)

        func leg(right: Bool, far: Bool) {
            let h = right ? hipR : hipL, k = right ? pt(.rightKnee) : pt(.leftKnee), a = right ? pt(.rightAnkle) : pt(.leftAnkle)
            let shin = Self.unit(a - k), w = b.limb
            let toe: CGPoint
            if side {
                // square to the shin in the air and on the toes; flat when the ankle is down and the shin upright
                let square = CGPoint(x: shin.y * facing, y: -shin.x * facing)
                let flatness = Self.smooth(1 - (ground - a.y) / (u * 0.25)) * Self.smooth((shin.y - 0.5) / 0.25)
                toe = Self.unit(square + (CGPoint(x: square.x >= 0 ? 1 : -1, y: 0) - square) * flatness)
            } else {
                toe = CGPoint(x: (h.x >= hip.x ? 0.45 : -0.45), y: 0.6)
            }
            let heel = a + shin * (u * 0.03)
            part([Self.taper(k, u * 0.115 * w, a, u * 0.065 * w), Self.taper(k + (a - k) * 0.12, u * 0.112 * w, k + (a - k) * 0.42, u * 0.105 * w),
                  Self.taper(heel, u * 0.072, heel + toe * (u * (side ? 0.25 : 0.17)), u * 0.052),
                  Self.taper(h, u * 0.17 * w, k, u * 0.115 * w)], far ? Ink.skinFar : Ink.skin)
            part([Self.taper(h, u * max(0.18 * w, b.hip), h + (k - h) * 0.52, u * 0.165 * w)], far ? Ink.shortsFar : Ink.shorts, gap: false)
        }
        func arm(right: Bool, far: Bool) {
            let s = right ? shR : shL, e = right ? pt(.rightElbow) : pt(.leftElbow), w = right ? pt(.rightWrist) : pt(.leftWrist), k = b.limb
            part([Self.taper(s, u * 0.115 * k, e, u * 0.085 * k), Self.taper(e, u * 0.088 * k, w, u * 0.062 * k)], far ? Ink.skinFar : Ink.skin)
            // the wrapped hand
            part([Self.taper(w, u * 0.09, w + Self.unit(w - e) * (u * 0.12), u * 0.115)], far ? Ink.shortsFar : Ink.shorts, gap: false)
        }
        func trunk() {
            if side {
                let chest = sh + (hip - sh) * 0.24, waist = sh + (hip - sh) * 0.66
                part([Self.taper(sh + (hip - sh) * 0.06, u * 0.12, chest, u * (0.15 + b.shoulder * 0.35)),
                      Self.taper(chest, u * (0.15 + b.shoulder * 0.35), waist, u * (b.waist + 0.02)),
                      Self.taper(waist, u * (b.waist + 0.02), hip, u * b.hip)], Ink.top)
                part([Self.taper(hip, u * b.hip, hip + (hip - sh) * 0.02, u * b.hip)], Ink.shorts, gap: false)
            } else {
                let r = u * b.shoulder, down = (hip - sh) * 0.09
                let a = shL + down, c = shR + down
                let wl = shL + (hipL - shL) * 0.62, wr = shR + (hipR - shR) * 0.62
                var core = Path()
                core.addLines([a, c, wr, hipR, hipL, wl])
                core.closeSubpath()
                part([core, Self.taper(a, r, c, r), Self.taper(a, r, wl, u * b.waist), Self.taper(c, r, wr, u * b.waist),
                      Self.taper(wl, u * b.waist, hipL, u * b.hip), Self.taper(wr, u * b.waist, hipR, u * b.hip)], Ink.top)
                part([Self.taper(hipL, u * b.hip, hipR, u * b.hip)], Ink.shorts, gap: false)
            }
        }
        let center = side ? ear + (nose - ear) * 0.25 : Self.mid(ear, nose)
        let axis = Self.unit(center - sh), r = u * 0.2
        let back = side ? Self.unit(ear - nose) : .zero
        func tail() {
            guard b.tail else { return }
            // from the crown, hanging with gravity
            let from = side ? center + axis * (r * 0.45) + back * (r * 0.8) : center + axis * (r * 0.75) + CGPoint(x: r * 0.55, y: 0)
            let mid = from + (side ? back * (r * 0.55) : CGPoint(x: r * 0.55, y: 0)) + CGPoint(x: 0, y: r * 0.45)
            part([Self.taper(from, r * 0.30, mid, r * 0.34), Self.taper(mid, r * 0.34, mid + CGPoint(x: 0, y: r * 1.15), r * 0.10)], Ink.hair)
        }
        func head() {
            part([Self.taper(sh, u * 0.10 * b.limb, center, u * 0.082 * b.limb)], Ink.skin, gap: false)
            let skull = Self.taper(center - axis * (r * 0.4), r * 0.74, center + axis * (r * 0.22), r * 0.98)
            part([skull], Ink.skin)
            guard flat == nil else { return }
            var hair = ctx
            hair.clip(to: skull)
            let c = center + axis * (r * (side ? 0.72 : 0.95)) + back * (r * (b.tail ? 0.62 : 0.55))
            let h = r * (side ? 1.05 : 0.95)
            hair.fill(Path(ellipseIn: CGRect(x: c.x - r * 1.05, y: c.y - h, width: r * 2.1, height: h * 2)), with: .color(Ink.hair))
        }

        if side {
            arm(right: !nearIsRight, far: true)
            leg(right: !nearIsRight, far: true)
            tail(); trunk(); head()
            leg(right: nearIsRight, far: false)
            arm(right: nearIsRight, far: false)
        } else {
            tail()
            leg(right: false, far: false)
            leg(right: true, far: false)
            trunk(); head()
            arm(right: false, far: false)
            arm(right: true, far: false)
        }
    }

    // MARK: - Geometry

    /// The outline of two circles and their outer tangents.
    static func taper(_ a: CGPoint, _ ra: CGFloat, _ b: CGPoint, _ rb: CGFloat) -> Path {
        let d = length(b - a)
        guard d > abs(ra - rb) + 1e-6 else {
            let (c, r) = ra >= rb ? (a, ra) : (b, rb)
            return Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r))
        }
        let t = atan2(b.y - a.y, b.x - a.x), p = acos((ra - rb) / d)
        var path = Path()
        path.addArc(center: a, radius: ra, startAngle: .radians(t + p), endAngle: .radians(t - p + 2 * .pi), clockwise: false)
        path.addArc(center: b, radius: rb, startAngle: .radians(t - p), endAngle: .radians(t + p), clockwise: false)
        path.closeSubpath()
        return path
    }

    static func mid(_ a: CGPoint, _ b: CGPoint) -> CGPoint { (a + b) * 0.5 }
    static func length(_ p: CGPoint) -> CGFloat { hypot(p.x, p.y) }
    static func unit(_ p: CGPoint) -> CGPoint {
        let l = length(p)
        return l < 1e-6 ? CGPoint(x: 0, y: 1) : p * (1 / l)
    }
    static func smooth(_ x: CGFloat) -> CGFloat {
        let t = min(max(x, 0), 1)
        return t * t * (3 - 2 * t)
    }
}

private func + (a: CGPoint, b: CGPoint) -> CGPoint { CGPoint(x: a.x + b.x, y: a.y + b.y) }
private func - (a: CGPoint, b: CGPoint) -> CGPoint { CGPoint(x: a.x - b.x, y: a.y - b.y) }
private func * (a: CGPoint, k: CGFloat) -> CGPoint { CGPoint(x: a.x * k, y: a.y * k) }

/// The two figures side by side, one to tap (O3, H1 until chosen, Ayarlar).
struct FigurePicker: SwiftUI.View {
    @Binding var figure: String?
    private let demo = ExerciseCatalog.demo(for: "guard_hold")

    var body: some SwiftUI.View {
        HStack(spacing: 12) {
            ForEach(FigureStyle.allCases) { s in
                let on = figure == s.rawValue
                Button { figure = s.rawValue } label: {
                    VStack(spacing: 6) {
                        if let demo {
                            DemoPanel(demo: demo, guides: [], mirrored: false, showsExtra: false, ink: .primary, stillWhenReduced: true)
                                .environment(\.figureStyle, s)
                                .frame(height: 120)
                                .accessibilityHidden(true)
                        }
                        Text(s.title).font(.headline)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity)
                    .background(Theme.accent.opacity(on ? 0.22 : 0.08), in: .rect(cornerRadius: 14))
                    .overlay { if on { RoundedRectangle(cornerRadius: 14).strokeBorder(Theme.accent, lineWidth: 2) } }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(s.title))
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
    }
}
