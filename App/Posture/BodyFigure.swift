import SoloEngine
import SwiftUI

/// Whose body the posture observation draws (specs/07 "Vücut çizimi"): the user's own choice, never read from Apple Health.
enum FigureStyle: String, CaseIterable, Identifiable {
    case female, male
    var id: String { rawValue }
    var title: LocalizedStringKey { LocalizedStringKey("figure." + rawValue) }
}

extension EnvironmentValues {
    /// nil until the user has chosen: between the two.
    @Entry var figureStyle: FigureStyle?
}

/// A standing body's outlines, front and side, bent by the measured differences (specs/07, AC-7.9).
/// One unit is the body's height: y runs from the crown (0) to the soles (1), x from the middle line.
nonisolated struct BodyShape {
    /// What the drawing follows; a missing measure stays straight.
    struct Bend: Equatable {
        var shoulderTilt = 0.0, hipTilt = 0.0, headTilt = 0.0, headShift = 0.0, kneeInward = 0.0
        var headForward = 0.0, shoulderForward = 0.0, kneeBack = 0.0

        static let maxDeg = 12.0, maxRatio = 0.35, maxKnee = 0.12

        init() {}
        init(measures m: [String: Double]) {
            func deg(_ k: PostureMeasure) -> Double { min(max(m[k.rawValue] ?? 0, -Self.maxDeg), Self.maxDeg) }
            func ratio(_ k: PostureMeasure, _ limit: Double = Self.maxRatio) -> Double { min(max(m[k.rawValue] ?? 0, -limit), limit) }
            shoulderTilt = deg(.shoulderTilt)
            hipTilt = deg(.hipTilt)
            headTilt = deg(.headTilt)
            headShift = ratio(.headShift)
            kneeInward = ratio(.kneeInward, Self.maxKnee)
            headForward = ratio(.headForward)
            shoulderForward = ratio(.shoulderForward)
            kneeBack = ratio(.kneeLock, Self.maxKnee)
        }
    }

    /// Lengths the ratios are measured against: shoulder width, torso, hip to ankle.
    static let shoulderWidth = 0.22, torso = 0.30, leg = 0.45
    static let shoulderY = 0.19, hipY = 0.49, eyeY = 0.062, kneeY = 0.745, ankleY = 0.945

    let view: CameraView
    let bend: Bend
    /// 0 the woman's outline, 1 the man's.
    private let mix: Double

    init(view: CameraView, style: FigureStyle?, bend: Bend = Bend()) {
        self.view = view
        self.bend = bend
        mix = switch style { case .female: 0; case .male: 1; case nil: 0.5 }
    }

    enum Part { case head, trunk, arm }

    // MARK: - Bending

    private static func ease(_ y: Double, _ from: Double, _ to: Double) -> Double {
        let t = min(max((y - from) / (to - from), 0), 1)
        return t * t * (3 - 2 * t)
    }

    /// Where a point of the straight body goes.
    func place(_ p: CGPoint, _ part: Part) -> CGPoint {
        var x = Double(p.x), y = Double(p.y)
        func slope(_ deg: Double) -> Double { tan(deg * .pi / 180) }
        if view == .front {
            switch part {
            case .head:
                let a = -bend.headTilt * .pi / 180, cy = Self.eyeY, dy = y - cy
                (x, y) = (x * cos(a) - dy * sin(a) + bend.headShift * Self.shoulderWidth, cy + x * sin(a) + dy * cos(a))
            case .arm: y -= x * slope(bend.shoulderTilt)
            case .trunk:
                // the neck follows the head, the hips and shoulders tilt on their own
                let up = Self.ease(y, 0.16, 0.11) * bend.headShift * Self.shoulderWidth
                let shoulders = 1 - Self.ease(y, 0.24, 0.38), hips = Self.ease(y, 0.38, 0.46) * (1 - Self.ease(y, 0.54, 0.72))
                y -= x * (slope(bend.shoulderTilt) * shoulders + slope(bend.hipTilt) * hips)
                let knee = Self.ease(Double(p.y), 0.55, Self.kneeY) * (1 - Self.ease(Double(p.y), Self.kneeY, 0.93))
                x += up - (x >= 0 ? 1 : -1) * bend.kneeInward * Self.leg * knee
            }
        } else {
            let shoulder = bend.shoulderForward * Self.torso, head = shoulder + bend.headForward * Self.torso
            switch part {
            case .head: x += head
            case .arm: x += shoulder
            case .trunk:
                let up = 1 - Self.ease(y, Self.shoulderY, Self.hipY), neck = 1 - Self.ease(y, 0.105, 0.175)
                let knee = Self.ease(y, 0.55, Self.kneeY) * (1 - Self.ease(y, Self.kneeY, 0.92))
                x += shoulder * up + (head - shoulder) * neck - bend.kneeBack * Self.leg * knee
            }
        }
        return CGPoint(x: x, y: y)
    }

    /// A joint of the drawing: front eyes, shoulders and hips by side (+1 the picture's right), side view the plumb-line points.
    func shoulder(_ s: Double) -> CGPoint { place(CGPoint(x: view == .front ? s * 0.1 : -0.004, y: Self.shoulderY), .arm) }
    func hip(_ s: Double) -> CGPoint { place(CGPoint(x: view == .front ? s * 0.085 : -0.004, y: Self.hipY), .trunk) }
    func eye(_ s: Double) -> CGPoint { place(CGPoint(x: view == .front ? s * 0.017 : 0.045, y: Self.eyeY), .head) }
    var ear: CGPoint { place(CGPoint(x: -0.004, y: 0.068), .head) }
    func knee(_ s: Double) -> CGPoint { place(CGPoint(x: view == .front ? s * 0.043 : -0.004, y: Self.kneeY), .trunk) }
    func ankle(_ s: Double) -> CGPoint { place(CGPoint(x: view == .front ? s * 0.035 : -0.004, y: Self.ankleY), .trunk) }

    // MARK: - Outlines (x woman, x man, y)

    private typealias Row = (Double, Double, Double)

    private func points(_ rows: [Row], _ part: Part, side: Double = 1) -> [CGPoint] {
        rows.map { w, m, y in place(CGPoint(x: side * (w + (m - w) * mix), y: y), part) }
    }

    /// A smooth closed outline through the points.
    static func smooth(_ p: [CGPoint]) -> Path {
        var path = Path()
        let n = p.count
        guard n > 2 else { return path }
        path.move(to: p[0])
        for i in 0..<n {
            let a = p[(i + n - 1) % n], b = p[i], c = p[(i + 1) % n], d = p[(i + 2) % n]
            path.addCurve(to: c, control1: CGPoint(x: b.x + (c.x - a.x) / 6, y: b.y + (c.y - a.y) / 6),
                          control2: CGPoint(x: c.x - (d.x - b.x) / 6, y: c.y - (d.y - b.y) / 6))
        }
        path.closeSubpath()
        return path
    }

    /// Half an outline, its mirror image and the closed shape.
    private func mirrored(_ rows: [Row], _ part: Part) -> Path {
        Self.smooth(points(rows, part) + points(rows, part, side: -1).reversed())
    }

    var head: Path {
        view == .front
            ? mirrored([(0.012, 0.013, 0.001), (0.028, 0.030, 0.008), (0.039, 0.042, 0.030), (0.040, 0.0435, 0.056), (0.0365, 0.041, 0.083),
                        (0.026, 0.033, 0.107), (0.011, 0.016, 0.126)], .head)
            : Self.smooth(points([(0.008, 0.008, 0), (0.038, 0.038, 0.009), (0.054, 0.056, 0.032), (0.055, 0.059, 0.052), (0.054, 0.057, 0.062),
                                  (0.066, 0.069, 0.079), (0.057, 0.060, 0.086), (0.060, 0.062, 0.096), (0.055, 0.058, 0.106), (0.052, 0.058, 0.120),
                                  (0.036, 0.042, 0.128), (0.012, 0.014, 0.115), (-0.020, -0.020, 0.103), (-0.037, -0.038, 0.076),
                                  (-0.042, -0.042, 0.046), (-0.030, -0.030, 0.015)], .head))
    }

    var hair: Path {
        if view == .front {
            return Self.smooth(points([(0.030, 0.030, 0.050), (0.040, 0.043, 0.060), (0.044, 0.046, 0.036), (0.032, 0.033, 0.006), (0.0, 0.0, -0.006)], .head)
                + points([(0.032, 0.033, 0.006), (0.044, 0.046, 0.036), (0.040, 0.043, 0.060), (0.030, 0.030, 0.050)], .head, side: -1)
                + points([(-0.020, -0.020, 0.030), (0.004, 0.004, 0.026), (0.022, 0.022, 0.032)], .head))
        }
        return Self.smooth(points([(0.052, 0.054, 0.030), (0.036, 0.038, 0.004), (0.004, 0.004, -0.006), (-0.032, -0.032, 0.010), (-0.047, -0.045, 0.046),
                                   (-0.043, -0.041, 0.080), (-0.024, -0.026, 0.100), (-0.012, -0.012, 0.082), (-0.004, -0.004, 0.056), (0.020, 0.018, 0.044),
                                   (0.034, 0.036, 0.034)], .head))
    }

    /// The woman's hair is tied at the back.
    var bun: Path? {
        guard mix == 0 else { return nil }
        let c = place(view == .front ? CGPoint(x: 0, y: -0.012) : CGPoint(x: -0.050, y: 0.020), .head)
        let r = view == .front ? 0.017 : 0.021
        return Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r))
    }

    /// Neck, trunk and legs.
    var trunk: Path {
        if view == .front {
            let half: [Row] = [(0.021, 0.028, 0.095), (0.022, 0.030, 0.135), (0.034, 0.044, 0.153), (0.064, 0.076, 0.166), (0.090, 0.106, 0.178),
                               (0.093, 0.111, 0.200), (0.086, 0.104, 0.240), (0.086, 0.101, 0.275), (0.075, 0.091, 0.330), (0.069, 0.084, 0.378),
                               (0.081, 0.086, 0.425), (0.098, 0.094, 0.480), (0.102, 0.098, 0.525), (0.096, 0.094, 0.600), (0.080, 0.080, 0.680),
                               (0.065, 0.068, 0.735), (0.063, 0.067, 0.768), (0.067, 0.073, 0.815), (0.058, 0.064, 0.870), (0.044, 0.048, 0.930),
                               (0.043, 0.046, 0.952), (0.054, 0.058, 0.976), (0.057, 0.063, 0.992), (0.040, 0.043, 0.999), (0.023, 0.024, 0.992),
                               (0.024, 0.025, 0.952), (0.022, 0.023, 0.915), (0.016, 0.015, 0.820), (0.021, 0.021, 0.768), (0.019, 0.020, 0.720),
                               (0.009, 0.011, 0.620), (0.003, 0.004, 0.535)]
            return mirrored(half, .trunk)
        }
        return Self.smooth(points([(0.016, 0.022, 0.110), (0.018, 0.024, 0.145), (0.030, 0.036, 0.172), (0.052, 0.056, 0.212), (0.070, 0.066, 0.248),
                                   (0.058, 0.060, 0.290), (0.042, 0.050, 0.345), (0.042, 0.049, 0.395), (0.047, 0.051, 0.440), (0.045, 0.047, 0.490),
                                   (0.050, 0.051, 0.545), (0.045, 0.047, 0.620), (0.034, 0.037, 0.690), (0.032, 0.035, 0.735), (0.026, 0.029, 0.772),
                                   (0.016, 0.018, 0.820), (0.010, 0.012, 0.885), (0.012, 0.014, 0.935), (0.036, 0.040, 0.960), (0.076, 0.084, 0.979),
                                   (0.084, 0.093, 0.991), (0.070, 0.078, 0.999), (0.010, 0.010, 0.997), (-0.028, -0.030, 0.999), (-0.038, -0.042, 0.985),
                                   (-0.032, -0.035, 0.955), (-0.026, -0.028, 0.918), (-0.038, -0.042, 0.862), (-0.049, -0.054, 0.812),
                                   (-0.041, -0.045, 0.768), (-0.030, -0.032, 0.735), (-0.037, -0.038, 0.690), (-0.052, -0.051, 0.620),
                                   (-0.062, -0.058, 0.565), (-0.080, -0.072, 0.520), (-0.086, -0.078, 0.480), (-0.068, -0.064, 0.435),
                                   (-0.040, -0.046, 0.385), (-0.038, -0.045, 0.345), (-0.052, -0.059, 0.290), (-0.058, -0.067, 0.240),
                                   (-0.050, -0.059, 0.195), (-0.030, -0.036, 0.155), (-0.023, -0.030, 0.115)], .trunk))
    }

    /// Shoulder to fingertips; `s` is the side in the front view.
    func arm(_ s: Double) -> Path {
        view == .front
            ? Self.smooth(points([(0.078, 0.092, 0.172), (0.099, 0.118, 0.180), (0.110, 0.133, 0.208), (0.111, 0.137, 0.250), (0.109, 0.134, 0.300),
                                  (0.112, 0.136, 0.345), (0.117, 0.142, 0.385), (0.117, 0.140, 0.430), (0.114, 0.134, 0.474), (0.119, 0.140, 0.503),
                                  (0.117, 0.138, 0.538), (0.109, 0.129, 0.564), (0.100, 0.118, 0.552), (0.097, 0.113, 0.518), (0.100, 0.116, 0.476),
                                  (0.095, 0.112, 0.430), (0.091, 0.107, 0.385), (0.090, 0.106, 0.342), (0.086, 0.102, 0.290), (0.081, 0.097, 0.235)], .arm, side: s))
            : Self.smooth(points([(-0.004, -0.004, 0.172), (0.018, 0.024, 0.186), (0.024, 0.031, 0.222), (0.020, 0.027, 0.280), (0.016, 0.021, 0.335),
                                  (0.022, 0.028, 0.385), (0.024, 0.029, 0.430), (0.022, 0.025, 0.472), (0.028, 0.032, 0.505), (0.026, 0.029, 0.540),
                                  (0.016, 0.017, 0.564), (0.004, 0.003, 0.545), (0.002, 0.000, 0.500), (0.004, 0.003, 0.470), (-0.002, -0.005, 0.425),
                                  (-0.010, -0.014, 0.375), (-0.017, -0.022, 0.335), (-0.024, -0.030, 0.275), (-0.028, -0.036, 0.215), (-0.021, -0.026, 0.184)], .arm))
    }

    /// Soft lines inside the outline: collarbones, chest, navel, knees; the ear in the side view.
    var details: Path {
        var path = Path()
        func line(_ a: (Double, Double), _ c: (Double, Double), _ b: (Double, Double), _ part: Part) {
            path.move(to: place(CGPoint(x: a.0, y: a.1), part))
            path.addQuadCurve(to: place(CGPoint(x: b.0, y: b.1), part), control: place(CGPoint(x: c.0, y: c.1), part))
        }
        if view == .front {
            for s in [1.0, -1.0] {
                line((s * 0.010, 0.176), (s * 0.040, 0.174), (s * 0.074, 0.168), .trunk)
                line((s * 0.032, 0.752), (s * 0.044, 0.764), (s * 0.056, 0.752), .trunk)
                line((s * 0.010, 0.060), (s * 0.017, 0.056), (s * 0.024, 0.060), .head)
                if mix == 1 { line((s * 0.006, 0.262), (s * 0.045, 0.272), (s * 0.078, 0.244), .trunk) }
            }
            line((0, 0.300), (0.002, 0.350), (0, 0.385), .trunk)
            line((-0.004, 0.402), (0, 0.408), (0.004, 0.402), .trunk)
            line((-0.010, 0.104), (0, 0.108), (0.010, 0.104), .head)
            line((-0.005, 0.086), (0, 0.090), (0.005, 0.086), .head)
        } else {
            line((-0.006, 0.060), (0.006, 0.056), (0.004, 0.072), .head)
            line((0.004, 0.072), (0.000, 0.084), (-0.006, 0.078), .head)
            line((0.040, 0.060), (0.046, 0.057), (0.051, 0.061), .head)
            line((0.014, 0.752), (0.026, 0.764), (0.030, 0.752), .trunk)
        }
        return path
    }

    /// Fitted clothes: bands across the trunk (a top for the woman's body, shorts for both).
    var clothes: Path {
        func band(_ top: Double, _ bottom: Double) -> Path {
            let l = -0.2, r = 0.2
            return Self.polygon([(l, top), (0, top), (r, top), (r, bottom), (0.0, bottom), (l, bottom)].map { place(CGPoint(x: $0.0, y: $0.1), .trunk) })
        }
        var p = band(0.435, 0.600)
        if mix < 1 { p.addPath(band(0.205, 0.318)) }
        return p
    }

    private static func polygon(_ p: [CGPoint]) -> Path {
        var path = Path()
        path.addLines(p)
        path.closeSubpath()
        return path
    }
}

/// The body with the measured lines on it (specs/07 "Vücut çizimi"). Decoration for VoiceOver: the texts beside it say the same.
struct BodyFigure: SwiftUI.View {
    let view: CameraView
    var record: PostureRecord?
    /// nil follows the user's choice.
    var style: FigureStyle?
    @Environment(\.figureStyle) private var chosen

    /// The drawn box, in body heights.
    static func box(_ view: CameraView) -> CGRect { CGRect(x: view == .front ? -0.19 : -0.15, y: -0.045, width: view == .front ? 0.38 : 0.47, height: 1.06) }

    var body: some SwiftUI.View {
        // colors are resolved here: the canvas closure may not touch the main actor
        let shape = BodyShape(view: view, style: style ?? chosen, bend: record.map { BodyShape.Bend(measures: $0.measures) } ?? .init())
        let colors: [PostureMeasure: Color] = record.map { r in
            Dictionary(uniqueKeysWithValues: PostureMeasure.allCases.map { ($0, PostureResultView.color(PostureStore.band(r, $0))) })
        } ?? [:]
        let ink = Ink()
        Canvas { ctx, size in
            let box = Self.box(view), k = min(size.width / box.width, size.height / box.height)
            let t = CGAffineTransform(translationX: size.width / 2 - box.midX * k, y: size.height / 2 - box.midY * k).scaledBy(x: k, y: k)
            Self.draw(shape, &ctx, t, k, ink)
            if !colors.isEmpty { Self.marks(shape, &ctx, t, k, colors, reference: ink.reference) }
        }
        .aspectRatio(Self.box(view).width / Self.box(view).height, contentMode: .fit)
        .accessibilityHidden(true)
    }

    struct Ink {
        let skin = Theme.body, shade = Theme.bodyShade, cloth = Theme.bodyCloth, hair = Theme.bodyHair, reference = Theme.muted
    }

    private static func draw(_ s: BodyShape, _ ctx: inout GraphicsContext, _ t: CGAffineTransform, _ k: CGFloat, _ ink: Ink) {
        /// A solid part: its color, clothes, then a soft shade along the outline that makes it round.
        func solid(_ path: Path, _ color: Color, clothed: Bool = false) {
            let p = path.applying(t)
            ctx.fill(p, with: .color(color))
            ctx.drawLayer { l in
                l.clip(to: p)
                if clothed { l.fill(s.clothes.applying(t), with: .color(ink.cloth)) }
                l.drawLayer { b in
                    b.addFilter(.blur(radius: k * 0.011))
                    b.stroke(p, with: .color(ink.shade.opacity(0.85)), lineWidth: k * 0.022)
                }
            }
        }
        if let bun = s.bun { solid(bun, ink.hair) }
        if s.view == .front { for side in [1.0, -1.0] { solid(s.arm(side), ink.skin) } }
        solid(s.trunk, ink.skin, clothed: true)
        solid(s.head, ink.skin)
        solid(s.hair, ink.hair)
        if s.view == .side { solid(s.arm(1), ink.skin) }
        ctx.stroke(s.details.applying(t), with: .color(ink.shade), style: StrokeStyle(lineWidth: max(k * 0.0035, 0.8), lineCap: .round))
    }

    private static func marks(_ s: BodyShape, _ ctx: inout GraphicsContext, _ t: CGAffineTransform, _ k: CGFloat, _ colors: [PostureMeasure: Color], reference: Color) {
        let dash = StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [4, 4])
        func line(_ a: CGPoint, _ b: CGPoint, _ color: Color, _ style: StrokeStyle) {
            var p = Path()
            p.move(to: a.applying(t))
            p.addLine(to: b.applying(t))
            ctx.stroke(p, with: .color(color), style: style)
        }
        func dot(_ p: CGPoint, _ color: Color) {
            let c = p.applying(t), r = max(k * 0.012, 3.5)
            let e = Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r))
            ctx.fill(e, with: .color(color))
            ctx.stroke(e, with: .color(.black.opacity(0.55)), lineWidth: 1)
        }
        func color(_ m: PostureMeasure) -> Color { colors[m] ?? .gray }
        if s.view == .front {
            for (a, b, m) in [(s.eye(-1), s.eye(1), PostureMeasure.headTilt), (s.shoulder(-1), s.shoulder(1), .shoulderTilt), (s.hip(-1), s.hip(1), .hipTilt)] {
                let mid = CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2), reach = m == .headTilt ? 3.4 : 1.65
                line(CGPoint(x: -0.18, y: mid.y), CGPoint(x: 0.18, y: mid.y), reference, dash)
                func out(_ p: CGPoint) -> CGPoint { CGPoint(x: mid.x + (p.x - mid.x) * reach, y: mid.y + (p.y - mid.y) * reach) }
                line(out(a), out(b), color(m), StrokeStyle(lineWidth: 3.5, lineCap: .round))
            }
            for side in [1.0, -1.0] { dot(s.knee(side), color(.kneeInward)) }
        } else {
            let x = s.ankle(1).x
            line(CGPoint(x: x, y: -0.02), CGPoint(x: x, y: 0.985), reference, dash)
            let chain = [(s.ear, PostureMeasure.headForward), (s.shoulder(1), .shoulderForward), (s.hip(1), .trunkLean), (s.knee(1), .kneeLock)]
            for (a, b, m) in [(s.ear, s.shoulder(1), PostureMeasure.headForward), (s.shoulder(1), s.hip(1), .shoulderForward),
                              (s.hip(1), s.knee(1), .kneeLock), (s.knee(1), s.ankle(1), .kneeLock)] {
                line(a, b, color(m), StrokeStyle(lineWidth: 3, lineCap: .round))
            }
            for (p, m) in chain { dot(p, color(m)) }
            dot(s.ankle(1), reference)
        }
    }
}

/// The two bodies side by side, one to tap (P1 until chosen, Ayarlar).
struct FigurePicker: SwiftUI.View {
    @Binding var figure: String?

    var body: some SwiftUI.View {
        HStack(spacing: 12) {
            ForEach(FigureStyle.allCases) { s in
                let on = figure == s.rawValue
                Button { figure = s.rawValue } label: {
                    VStack(spacing: 6) {
                        BodyFigure(view: .front, style: s).frame(height: 150)
                        Text(s.title).font(.headline)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity)
                    .background(Theme.quietSurface, in: .rect(cornerRadius: 14))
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
