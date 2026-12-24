import SoloEngine
import SwiftUI
import Testing
import UIKit
@testable import GymSpotSolo

/// AC-4.20: every demo draws with the woman's, the man's and the neutral figure, inside its frame.
@MainActor @Suite("Athlete figure (AC-4.20)") struct AthleteFigureTests {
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
        let demo: ExerciseDemo, style: FigureStyle?, index: Int
        var mirrored = false
        var ghost = false

        var body: some SwiftUI.View {
            Canvas { ctx, size in
                let box = DemoPanel.bounds(demo.frames), a = CGFloat(demo.aspect)
                let k = min(size.width / (box.width * a), size.height / box.height)
                let ox = (size.width - box.width * a * k) / 2, oy = (size.height - box.height * k) / 2
                let map = GuideDrawing.Map(mirrored: false, place: { p in
                    CGPoint(x: ox + ((mirrored ? box.maxX + box.minX - p.x : p.x) - box.minX) * a * k, y: oy + (p.y - box.minY) * k)
                }, unit: { k })
                let f = AthleteFigure(frames: demo.frames, view: demo.view, style: style, map: map)
                if ghost { f.drawGhost(demo.frames[0], &ctx, map, color: .primary) }
                f.draw(demo.frames[index], &ctx, map)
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
            var pictures: [[UInt8]] = []
            for style in [FigureStyle.female, .male, nil] {
                for i in Set([0, Self.far(d)]).sorted() {
                    let (px, w, h) = try Self.alpha(Still(demo: d, style: style, index: i))
                    #expect(stride(from: 3, to: px.count, by: 4).filter { px[$0] > 128 }.count > w * h / 50, "\(id) is empty")
                    let edge = (0..<w).contains { px[$0 * 4 + 3] > 0 || px[((h - 1) * w + $0) * 4 + 3] > 0 }
                        || (0..<h).contains { px[$0 * w * 4 + 3] > 0 || px[($0 * w + w - 1) * 4 + 3] > 0 }
                    #expect(!edge, "\(id) \(style?.rawValue ?? "neutral") frame \(i) is cut off")
                    if i == 0 { pictures.append(px) }
                }
            }
            #expect(pictures[0] != pictures[1], "\(id): the woman's and the man's figure are the same")
        }
    }

    /// A sheet to look at (SNAPSHOT_DIR): every demo, both figures.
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
                                    Still(demo: d, style: .female, index: Self.far(d), ghost: dark)
                                    Still(demo: d, style: .male, index: Self.far(d), mirrored: dark, ghost: dark)
                                }
                                Text(id).font(.caption2)
                            }
                        }
                    }
                }
            }
            .background(dark ? Color.black : Color.white).environment(\.colorScheme, dark ? .dark : .light)
            let r = ImageRenderer(content: sheet)
            r.scale = 1.4
            try r.uiImage?.pngData()?.write(to: URL(fileURLWithPath: dir).appendingPathComponent("figures-\(dark ? "dark" : "light").png"))
        }
    }
}
