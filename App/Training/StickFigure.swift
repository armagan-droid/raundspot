import SoloEngine
import SwiftUI

/// The demos' figure (specs/04 "Gösterim figürü"): thick round lines on the 17 joints, in the view's coordinates.
struct StickFigure {
    let side: Bool
    /// The loop's longest torso, in points: a foreshortened torso does not thin the lines.
    let torso: CGFloat
    /// The limbs nearer to the camera in a side view.
    let nearIsRight: Bool
    /// Drawn in the hands (specs/04 "Ekipmanlı hareketler").
    let equipment: Equipment?
    /// The band's fixed point, from the start pose; nil: it follows the feet or the back.
    private let anchor: CGPoint?

    init(frames: [[LandmarkName: GuidePoint]], view: CameraView, map: GuideDrawing.Map, equipment: Equipment? = nil) {
        self.equipment = equipment
        side = view == .side
        func mid(_ f: [LandmarkName: GuidePoint], _ a: LandmarkName, _ b: LandmarkName) -> CGPoint { Self.mid(map.pt(f[a]!), map.pt(f[b]!)) }
        torso = frames.map { f in
            let s = mid(f, .leftShoulder, .rightShoulder), h = mid(f, .leftHip, .rightHip)
            return hypot(s.x - h.x, s.y - h.y)
        }.max() ?? 1
        let f = frames[0]
        let s = mid(f, .leftShoulder, .rightShoulder), h = mid(f, .leftHip, .rightHip), e = mid(f, .leftEar, .rightEar), n = map.pt(f[.nose]!)
        let facesRight = (s.x - h.x) * (n.y - e.y) - (s.y - h.y) * (n.x - e.x) >= 0
        // a person facing right in the unmirrored picture shows their right side; mirroring keeps which side is near
        let flipped = map.pt(GuidePoint(x: 1, y: 0)).x < map.pt(GuidePoint(x: 0, y: 0)).x
        nearIsRight = facesRight != flipped
        switch equipment?.anchor {
        case .front:
            let w = map.pt(f[nearIsRight ? .rightWrist : .leftWrist]!)
            anchor = CGPoint(x: w.x + (w.x >= s.x ? 0.45 : -0.45) * torso, y: w.y)
        case .top:
            anchor = CGPoint(x: s.x, y: min(map.pt(f[.leftWrist]!).y, map.pt(f[.rightWrist]!).y) - 0.45 * torso)
        default: anchor = nil
        }
    }

    /// The band from a hand to where it is held.
    private func band(_ right: Bool, _ pose: [LandmarkName: GuidePoint], _ ctx: inout GraphicsContext, _ map: GuideDrawing.Map, _ color: Color) {
        guard equipment?.kind == .band else { return }
        let to: CGPoint = switch equipment?.anchor {
        case .feet: map.pt(pose[right ? .rightAnkle : .leftAnkle]!)
        case .back: Self.mid(map.pt(pose[.leftShoulder]!), map.pt(pose[.rightShoulder]!))
        default: anchor ?? .zero
        }
        var path = Path()
        path.addLines([map.pt(pose[right ? .rightWrist : .leftWrist]!), to])
        ctx.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: max(torso * 0.05, 1.5), lineCap: .round))
    }

    /// A dumbbell across the fist: a bar with a weight at each end.
    private func dumbbell(at c: CGPoint, _ ctx: inout GraphicsContext, _ color: Color) {
        guard equipment?.kind == .dumbbell else { return }
        let half = torso * 0.2, h = torso * 0.2, w = torso * 0.09
        ctx.fill(Path(CGRect(x: c.x - half, y: c.y - torso * 0.025, width: 2 * half, height: torso * 0.05)), with: .color(color))
        for x in [c.x - half - w / 2, c.x + half - w / 2] {
            ctx.fill(Path(roundedRect: CGRect(x: x, y: c.y - h / 2, width: w, height: h), cornerRadius: w * 0.3), with: .color(color))
        }
    }

    /// The start pose behind the figure: one flat, faint color.
    func drawGhost(_ pose: [LandmarkName: GuidePoint], _ ctx: inout GraphicsContext, _ map: GuideDrawing.Map, color: Color) {
        ctx.drawLayer { layer in
            layer.opacity = 0.16
            layer.drawLayer { draw(pose, &$0, map, ink: color, fists: color, far: 1) }
        }
    }

    func draw(_ pose: [LandmarkName: GuidePoint], _ ctx: inout GraphicsContext, _ map: GuideDrawing.Map, ink: Color, fists: Color) {
        draw(pose, &ctx, map, ink: ink, fists: fists, far: side ? 0.45 : 1)
    }

    private func draw(_ pose: [LandmarkName: GuidePoint], _ ctx: inout GraphicsContext, _ map: GuideDrawing.Map, ink: Color, fists: Color, far: Double) {
        func pt(_ n: LandmarkName) -> CGPoint { map.pt(pose[n]!) }
        let width = max(torso * 0.15, 2), style = StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round)
        func line(_ p: [CGPoint], _ c: inout GraphicsContext) {
            var path = Path()
            path.addLines(p)
            c.stroke(path, with: .color(ink), style: style)
        }
        func circle(_ c: CGPoint, _ r: CGFloat, _ color: Color, _ g: inout GraphicsContext) {
            g.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)), with: .color(color))
        }
        let shoulders = Self.mid(pt(.leftShoulder), pt(.rightShoulder)), hips = Self.mid(pt(.leftHip), pt(.rightHip))
        func leg(_ right: Bool, _ c: inout GraphicsContext) {
            line([side ? hips : pt(right ? .rightHip : .leftHip), pt(right ? .rightKnee : .leftKnee), pt(right ? .rightAnkle : .leftAnkle)], &c)
        }
        func arm(_ right: Bool, _ c: inout GraphicsContext) {
            line([side ? shoulders : pt(right ? .rightShoulder : .leftShoulder), pt(right ? .rightElbow : .leftElbow), pt(right ? .rightWrist : .leftWrist)], &c)
            band(right, pose, &c, map, fists)
            circle(pt(right ? .rightWrist : .leftWrist), torso * 0.13, fists, &c)
            dumbbell(at: pt(right ? .rightWrist : .leftWrist), &c, ink)
        }
        func body(_ c: inout GraphicsContext) {
            if !side {
                line([pt(.leftShoulder), pt(.rightShoulder)], &c)
                line([pt(.leftHip), pt(.rightHip)], &c)
            }
            let ear = Self.mid(pt(.leftEar), pt(.rightEar)), nose = pt(.nose)
            let head = side ? CGPoint(x: ear.x + (nose.x - ear.x) * 0.25, y: ear.y + (nose.y - ear.y) * 0.25) : Self.mid(ear, nose)
            line([hips, shoulders, head], &c)
            circle(head, torso * 0.21, ink, &c)
        }
        // the far limbs as one faint layer, so crossing lines do not add up
        ctx.drawLayer { l in
            l.opacity = far
            l.drawLayer { c in
                leg(side ? !nearIsRight : false, &c)
                arm(side ? !nearIsRight : false, &c)
            }
        }
        body(&ctx)
        leg(side ? nearIsRight : true, &ctx)
        arm(side ? nearIsRight : true, &ctx)
    }

    private static func mid(_ a: CGPoint, _ b: CGPoint) -> CGPoint { CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2) }
}
