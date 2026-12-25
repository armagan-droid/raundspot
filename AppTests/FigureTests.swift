import SoloEngine
import SwiftUI
import Testing
import UIKit
@testable import GymSpotSolo

/// AC-4.20: every demo draws the stick figure inside its frame. AC-7.9: the posture body follows the measures.
@MainActor @Suite("Figures (AC-4.20, AC-7.9)") struct FigureTests {
    static func demos() throws -> [(String, ExerciseDemo)] {
        let root = try #require(Bundle.main.url(forResource: "exercises/demos", withExtension: nil))
        return try [root, root.appendingPathComponent("steps")].flatMap {
            try FileManager.default.contentsOfDirectory(at: $0, includingPropertiesForKeys: nil).filter { $0.pathExtension == "json" }
        }
        .map { ($0.deletingPathExtension().lastPathComponent, try ExerciseDemo.parse(JSONValue.parse(contentsOf: $0))) }
        .sorted { $0.0 < $1.0 }
    }

    /// One pose as the panel draws it.
    struct Still: SwiftUI.View {
        let demo: ExerciseDemo, index: Int
        var mirrored = false
        var ghost = false

        var body: some SwiftUI.View {
            let fists = Theme.accent
            Canvas { ctx, size in
                let box = DemoPanel.bounds(demo.frames), a = CGFloat(demo.aspect)
                let k = min(size.width / (box.width * a), size.height / box.height)
                let ox = (size.width - box.width * a * k) / 2, oy = (size.height - box.height * k) / 2
                let map = GuideDrawing.Map(mirrored: false, place: { p in
                    CGPoint(x: ox + ((mirrored ? box.maxX + box.minX - p.x : p.x) - box.minX) * a * k, y: oy + (p.y - box.minY) * k)
                }, unit: { k })
                let f = StickFigure(frames: demo.frames, view: demo.view, map: map)
                if ghost { f.drawGhost(demo.frames[0], &ctx, map, color: .primary) }
                f.draw(demo.frames[index], &ctx, map, ink: .primary, fists: fists)
            }
            .frame(width: 120, height: 120)
        }
    }

    static func alpha(_ v: some SwiftUI.View) throws -> (data: [UInt8], width: Int, height: Int) {
        let img = try #require(ImageRenderer(content: v).cgImage)
        var px = [UInt8](repeating: 0, count: img.width * img.height * 4)
        let ctx = try #require(CGContext(data: &px, width: img.width, height: img.height, bitsPerComponent: 8, bytesPerRow: img.width * 4,
                                         space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        ctx.draw(img, in: CGRect(x: 0, y: 0, width: img.width, height: img.height))
        return (px, img.width, img.height)
    }

    /// The frame farthest from the start.
    static func far(_ d: ExerciseDemo) -> Int {
        d.frames.indices.max { a, b in dist(d, a) < dist(d, b) } ?? 0
    }
    private static func dist(_ d: ExerciseDemo, _ i: Int) -> Double {
        d.frames[i].reduce(0) { $0 + hypot($1.value.x - d.frames[0][$1.key]!.x, $1.value.y - d.frames[0][$1.key]!.y) }
    }

    @Test func everyDemoDrawsInsideItsFrame() throws {
        let demos = try Self.demos()
        #expect(demos.count > 50)
        for (id, d) in demos {
            for i in Set([0, Self.far(d)]).sorted() {
                let picture = try Self.alpha(Still(demo: d, index: i))
                #expect(stride(from: 3, to: picture.data.count, by: 4).filter { picture.data[$0] > 128 }.count > picture.width * picture.height / 60, "\(id) is empty")
                #expect(!Self.touchesEdge(picture), "\(id) frame \(i) is cut off")
            }
        }
    }

    static func touchesEdge(_ p: (data: [UInt8], width: Int, height: Int)) -> Bool {
        let (px, w, h) = p
        return (0..<w).contains { px[$0 * 4 + 3] > 0 || px[((h - 1) * w + $0) * 4 + 3] > 0 }
            || (0..<h).contains { px[$0 * w * 4 + 3] > 0 || px[($0 * w + w - 1) * 4 + 3] > 0 }
    }

    // MARK: - The posture body (AC-7.9)

    static func bend(_ m: [PostureMeasure: Double]) -> BodyShape.Bend { .init(measures: Dictionary(uniqueKeysWithValues: m.map { ($0.key.rawValue, $0.value) })) }

    @Test func theBodyFollowsTheMeasures() {
        func deg(_ a: CGPoint, _ b: CGPoint) -> Double { atan2(a.y - b.y, b.x - a.x) * 180 / .pi }
        for (sh, hip, head) in [(0.0, 0.0, 0.0), (3, 5, 7), (6, 1, 2)] {
            let s = BodyShape(view: .front, style: .female, bend: Self.bend([.shoulderTilt: sh, .hipTilt: hip, .headTilt: head]))
            #expect(abs(deg(s.shoulder(-1), s.shoulder(1)) - sh) < 0.5 && abs(deg(s.hip(-1), s.hip(1)) - hip) < 0.5 && abs(deg(s.eye(-1), s.eye(1)) - head) < 0.5)
        }
        let straight = BodyShape(view: .side, style: .male)
        for (head, shoulder) in [(0.1, 0.05), (0.25, 0.15)] {
            let s = BodyShape(view: .side, style: .male, bend: Self.bend([.headForward: head, .shoulderForward: shoulder]))
            #expect(abs((s.ear.x - s.shoulder(1).x - straight.ear.x + straight.shoulder(1).x) / BodyShape.torso - head) < 0.01)
            #expect(abs((s.shoulder(1).x - s.hip(1).x) / BodyShape.torso - shoulder) < 0.01)
        }
        // past the limit it stays at the limit
        #expect(Self.bend([.shoulderTilt: 40, .headForward: 2]) == Self.bend([.shoulderTilt: BodyShape.Bend.maxDeg, .headForward: BodyShape.Bend.maxRatio]))
        #expect(Self.bend([:]) == BodyShape.Bend())
    }

    @Test func everyBodyIsItsOwnAndFitsItsFrame() throws {
        let store = try SoloStore.container(inMemory: true)
        let rec = PostureRecord(takenAt: Date(), measures: Dictionary(uniqueKeysWithValues: PostureMeasure.allCases.map { ($0.rawValue, 50.0) }),
                                bands: [:], flags: [], quality: 1, tiltDeg: 0)
        store.mainContext.insert(rec)
        for view in [CameraView.front, .side] {
            var pictures: [[UInt8]] = []
            for style in [FigureStyle.female, .male, nil] {
                for record in [nil, rec] {
                    let p = try Self.alpha(BodyFigure(view: view, record: record, style: style).frame(width: 200, height: 440))
                    #expect(!Self.touchesEdge(p), "\(view) \(style?.rawValue ?? "neutral") is cut off")
                    if record == nil { pictures.append(p.data) }
                }
            }
            #expect(Set(pictures).count == 3, "\(view)")
        }
    }

    /// Bodies to look at (SNAPSHOT_DIR): straight and measured, both styles and views.
    @Test func bodiesForTheEye() throws {
        guard let dir = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"] else { return }
        let store = try SoloStore.container(inMemory: true)
        let front: [PostureMeasure: Double?] = [.shoulderTilt: 5, .hipTilt: 3, .headTilt: 4, .headShift: 0.08, .kneeInward: 0.05]
        let side = PostureRun(view: .side, values: [.headForward: 0.25, .shoulderForward: 0.1, .trunkLean: 6, .kneeLock: 0.03], quality: 0.9)
        let rec = PostureStore.save(PostureAssessor.result(front: front, side: side, quality: 0.9), tiltDeg: 0, context: store.mainContext)
        for dark in [false, true] {
            let sheet = HStack(spacing: 0) {
                ForEach(FigureStyle.allCases) { s in
                    ForEach([CameraView.front, .side], id: \.self) { v in
                        BodyFigure(view: v, style: s).frame(width: 230, height: 560)
                        BodyFigure(view: v, record: rec, style: s).frame(width: 230, height: 560)
                    }
                }
            }
            .background(Theme.cardSurface).environment(\.colorScheme, dark ? .dark : .light)
            try ImageRenderer(content: sheet).uiImage?.pngData()?.write(to: URL(fileURLWithPath: dir).appendingPathComponent("bodies-\(dark ? "dark" : "light").png"))
        }
    }

    /// A sheet to look at (SNAPSHOT_DIR): every demo.
    @Test func sheetForTheEye() throws {
        guard let dir = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"] else { return }
        let demos = try Self.demos()
        for dark in [false, true] {
            let sheet = VStack(spacing: 0) {
                ForEach(0..<((demos.count + 5) / 6), id: \.self) { row in
                    HStack(spacing: 0) {
                        ForEach(demos[(row * 6)..<min(row * 6 + 6, demos.count)], id: \.0) { id, d in
                            VStack(spacing: 0) {
                                HStack(spacing: 0) {
                                    Still(demo: d, index: 0)
                                    Still(demo: d, index: Self.far(d), mirrored: dark, ghost: dark)
                                }
                                Text(id).font(.caption2)
                            }
                        }
                    }
                }
            }
            .background(Theme.pageBackground).environment(\.colorScheme, dark ? .dark : .light)
            let r = ImageRenderer(content: sheet)
            r.scale = 1.4
            try r.uiImage?.pngData()?.write(to: URL(fileURLWithPath: dir).appendingPathComponent("figures-\(dark ? "dark" : "light").png"))
        }
    }
}
