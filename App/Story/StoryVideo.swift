import AVFoundation
import UIKit
import Vision

/// The 30-day video (specs/15 "Video"): drawn and encoded on the phone, away from the main thread.
nonisolated enum StoryVideo {
    static let size = CGSize(width: 1080, height: 1920)
    static let fps: Int32 = 30
    static let closing = 3.5
    static let maxPhotos = 30

    struct Slide: Sendable { var url: URL, label: String, progress: Double }
    struct Content: Sendable { var slides: [Slide], lines: [String], brand: String, hidesFaces: Bool }
    struct Output: Sendable { var url: URL, facesNotFound: Int }
    enum Failure: Error { case unreadable, encoding }

    // MARK: Plan

    static func seconds(perPhoto count: Int) -> Double { min(2, max(0.3, 9 / Double(max(1, count)))) }
    static func duration(_ count: Int) -> Double { Double(count) * seconds(perPhoto: count) + closing }

    /// At most `maxPhotos` indices, evenly spread; the first and the last always stay.
    static func sample(_ count: Int) -> [Int] {
        guard count > maxPhotos else { return Array(0..<count) }
        return (0..<maxPhotos).map { Int((Double($0) * Double(count - 1) / Double(maxPhotos - 1)).rounded()) }
    }

    // MARK: Alignment

    /// The torso in a picture's pixels, y down.
    struct Torso: Equatable, Sendable {
        var neck: CGPoint, hip: CGPoint
        var length: CGFloat { hypot(hip.x - neck.x, hip.y - neck.y) }
    }

    /// Where each picture is drawn so that the torsos meet (AC-15.4); without a torso it fills the frame.
    static func placements(_ sizes: [CGSize], _ torsos: [Torso?]) -> [CGRect] {
        func fill(_ s: CGSize) -> CGFloat { max(size.width / s.width, size.height / s.height) }
        func centered(_ s: CGSize) -> CGRect {
            let k = fill(s)
            return CGRect(x: (size.width - s.width * k) / 2, y: (size.height - s.height * k) / 2, width: s.width * k, height: s.height * k)
        }
        func median(_ x: [CGFloat]) -> CGFloat { let s = x.sorted(); return (s[(s.count - 1) / 2] + s[s.count / 2]) / 2 }
        let found = zip(sizes, torsos).compactMap { s, t in t.map { (rect: centered(s), k: fill(s), torso: $0) } }
        guard !found.isEmpty else { return sizes.map(centered) }
        let length = median(found.map { $0.torso.length * $0.k })
        let neck = CGPoint(x: median(found.map { $0.rect.minX + $0.torso.neck.x * $0.k }), y: median(found.map { $0.rect.minY + $0.torso.neck.y * $0.k }))
        return zip(sizes, torsos).map { s, t in
            guard let t else { return centered(s) }
            let k = min(max(length / t.length, fill(s) * 0.6), fill(s) * 1.8)
            return CGRect(x: neck.x - t.neck.x * k, y: neck.y - t.neck.y * k, width: s.width * k, height: s.height * k)
        }
    }

    // MARK: What Vision sees

    struct Seen: Sendable {
        var torso: Torso?
        var faces: [CGRect]
    }

    static func look(_ image: CGImage, faces wantsFaces: Bool) -> Seen {
        let w = CGFloat(image.width), h = CGFloat(image.height)
        let body = VNDetectHumanBodyPoseRequest(), face = VNDetectFaceRectanglesRequest()
        let handler = VNImageRequestHandler(cgImage: image)
        try? handler.perform([body])
        if wantsFaces { try? handler.perform([face]) }
        var best: Torso?, heads: [CGRect] = []
        for person in body.results ?? [] {
            func point(_ j: VNHumanBodyPoseObservation.JointName) -> CGPoint? {
                guard let p = try? person.recognizedPoint(j), p.confidence >= 0.3 else { return nil }
                return CGPoint(x: p.location.x * w, y: (1 - p.location.y) * h)
            }
            guard let neck = point(.neck), let hip = point(.root) else { continue }
            let t = Torso(neck: neck, hip: hip)
            guard t.length > h * 0.03 else { continue }
            if t.length > best?.length ?? 0 { best = t }
            let head = [point(.nose), point(.leftEar), point(.rightEar), point(.leftEye), point(.rightEye)].compactMap { $0 }
            if !head.isEmpty {
                let c = CGPoint(x: head.map(\.x).reduce(0, +) / CGFloat(head.count), y: head.map(\.y).reduce(0, +) / CGFloat(head.count))
                heads.append(CGRect(x: c.x, y: c.y, width: 0, height: 0).insetBy(dx: -t.length * 0.3, dy: -t.length * 0.36))
            }
        }
        let boxes = (face.results ?? []).map { f -> CGRect in
            let b = f.boundingBox
            let r = CGRect(x: b.minX * w, y: (1 - b.maxY) * h, width: b.width * w, height: b.height * h)
            return r.insetBy(dx: -r.width * 0.25, dy: -r.height * 0.35)
        }
        // a head without a face box of its own is covered by its joints
        return Seen(torso: best, faces: boxes + heads.filter { head in !boxes.contains { $0.contains(CGPoint(x: head.midX, y: head.midY)) } })
    }

    // MARK: Drawing

    static let ground = color(0x17122B), pink = color(0xFF5CA2), yellow = color(0xFFD23F), turquoise = color(0x2FD6CB)
    static func color(_ h: Int) -> UIColor {
        UIColor(red: CGFloat(h >> 16 & 255) / 255, green: CGFloat(h >> 8 & 255) / 255, blue: CGFloat(h & 255) / 255, alpha: 1)
    }

    static func draw(_ size: CGSize = size, _ body: (CGContext) -> Void) -> UIImage {
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1
        f.opaque = true
        f.preferredRange = .standard
        return UIGraphicsImageRenderer(size: size, format: f).image { body($0.cgContext) }
    }

    /// The picture with its faces covered (AC-15.6): everything after this sees only the covered one.
    static func covered(_ image: CGImage, _ faces: [CGRect]) -> UIImage {
        guard !faces.isEmpty else { return UIImage(cgImage: image) }
        return draw(CGSize(width: image.width, height: image.height)) { ctx in
            UIImage(cgImage: image).draw(at: .zero)
            ctx.setFillColor(yellow.cgColor)
            for f in faces { ctx.fillEllipse(in: f) }
        }
    }

    /// The aligned photo over its own dark blur; no words.
    static func photo(_ image: UIImage, in rect: CGRect) -> UIImage {
        let tiny = draw(CGSize(width: 27, height: 48)) { _ in
            let k = max(27 / image.size.width, 48 / image.size.height), s = CGSize(width: image.size.width * k, height: image.size.height * k)
            image.draw(in: CGRect(x: (27 - s.width) / 2, y: (48 - s.height) / 2, width: s.width, height: s.height))
        }
        return draw { ctx in
            ctx.interpolationQuality = .high
            tiny.draw(in: CGRect(origin: .zero, size: size))
            ctx.setFillColor(ground.withAlphaComponent(0.45).cgColor)
            ctx.fill(CGRect(origin: .zero, size: size))
            image.draw(in: rect)
        }
    }

    static func text(_ s: String, size pt: CGFloat, width: CGFloat, color: UIColor = .white, center: Bool = false) -> NSAttributedString {
        var pt = pt
        let p = NSMutableParagraphStyle()
        p.alignment = center ? .center : .left
        p.lineHeightMultiple = 0.92
        func make() -> NSAttributedString {
            NSAttributedString(string: s, attributes: [.font: UIFont.systemFont(ofSize: pt, weight: .heavy, width: .compressed), .foregroundColor: color, .paragraphStyle: p])
        }
        while pt > 40, make().size().width > width { pt -= 4 }  // one line
        return make()
    }

    static func slide(_ photo: UIImage, _ s: Slide, brand: String) -> UIImage {
        draw { ctx in
            photo.draw(at: .zero)
            let shade = CGGradient(colorsSpace: nil, colors: [UIColor.black.withAlphaComponent(0).cgColor, UIColor.black.withAlphaComponent(0.7).cgColor] as CFArray, locations: nil)!
            ctx.drawLinearGradient(shade, start: CGPoint(x: 0, y: 1150), end: CGPoint(x: 0, y: size.height), options: [])
            text(s.label, size: 190, width: 920).draw(at: CGPoint(x: 80, y: 1370))
            ctx.setFillColor(UIColor.white.withAlphaComponent(0.35).cgColor)
            ctx.addPath(CGPath(roundedRect: CGRect(x: 80, y: 1590, width: 920, height: 14), cornerWidth: 7, cornerHeight: 7, transform: nil))
            ctx.fillPath()
            ctx.setFillColor(pink.cgColor)
            ctx.addPath(CGPath(roundedRect: CGRect(x: 80, y: 1590, width: max(14, 920 * min(1, s.progress)), height: 14), cornerWidth: 7, cornerHeight: 7, transform: nil))
            ctx.fillPath()
            text(brand, size: 46, width: 920).draw(at: CGPoint(x: 80, y: 1630))
        }
    }

    static func card(first: UIImage, last: UIImage, labels: (String, String), lines: [String], brand: String) -> UIImage {
        draw { ctx in
            ctx.setFillColor(ground.cgColor)
            ctx.fill(CGRect(origin: .zero, size: size))
            for (i, c) in [turquoise, yellow, pink].enumerated() {
                ctx.setFillColor(c.cgColor)
                ctx.fill(CGRect(x: 0, y: 150 + CGFloat(i) * 26, width: size.width, height: 16))
            }
            for (i, (image, label)) in [(first, labels.0), (last, labels.1)].enumerated() {
                let r = CGRect(x: 60 + CGFloat(i) * 490, y: 280, width: 470, height: 800)
                ctx.saveGState()
                ctx.addPath(CGPath(roundedRect: r, cornerWidth: 32, cornerHeight: 32, transform: nil))
                ctx.clip()
                image.draw(in: CGRect(x: r.minX, y: r.midY - r.width * 8 / 9, width: r.width, height: r.width * 16 / 9))
                ctx.restoreGState()
                text(label, size: 88, width: r.width, color: i == 0 ? turquoise : pink).draw(at: CGPoint(x: r.minX + 6, y: 1090))
            }
            var y: CGFloat = 1230
            for (i, l) in lines.enumerated() {
                let t = text(l, size: i == 0 ? 96 : 66, width: 960)
                t.draw(at: CGPoint(x: 60, y: y))
                y += t.size().height + 14
            }
            text(brand, size: 46, width: 960, color: yellow).draw(at: CGPoint(x: 60, y: 1700))
        }
    }

    // MARK: Encoding

    /// Where the finished video waits until the preview closes.
    static var folder: URL { FileManager.default.temporaryDirectory.appendingPathComponent("Story", isDirectory: true) }
    static func clean() { try? FileManager.default.removeItem(at: folder) }

    @concurrent static func make(_ content: Content, to folder: URL = folder, progress: @Sendable (Double) -> Void = { _ in }) async throws -> Output {
        let slides = content.slides
        guard slides.count >= 2 else { throw Failure.unreadable }
        // first look at every photo: the torsos decide where each is drawn
        var seen: [Seen] = [], sizes: [CGSize] = []
        for (i, s) in slides.enumerated() {
            try Task.checkCancellation()
            guard let image = PhotoDiary.picture(s.url, maxPixels: PhotoDiary.maxPixels) else { throw Failure.unreadable }
            seen.append(look(image, faces: content.hidesFaces))
            sizes.append(CGSize(width: image.width, height: image.height))
            progress(0.4 * Double(i + 1) / Double(slides.count))
        }
        let rects = placements(sizes, seen.map(\.torso))
        func plain(_ i: Int) throws -> UIImage {
            guard let image = PhotoDiary.picture(slides[i].url, maxPixels: PhotoDiary.maxPixels) else { throw Failure.unreadable }
            return photo(covered(image, seen[i].faces), in: rects[i])
        }

        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appendingPathComponent("\(UUID().uuidString).mp4")
        let writer = try AVAssetWriter(url: url, fileType: .mp4)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: Int(size.width), AVVideoHeightKey: Int(size.height),
            AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 9_000_000],
        ])
        input.expectsMediaDataInRealTime = false
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA, kCVPixelBufferWidthKey as String: Int(size.width),
            kCVPixelBufferHeightKey as String: Int(size.height), kCVPixelBufferIOSurfacePropertiesKey as String: [String: String](),
        ])
        writer.add(input)
        guard writer.startWriting() else { throw writer.error ?? Failure.encoding }
        writer.startSession(atSourceTime: .zero)

        do {
            let each = seconds(perPhoto: slides.count), total = duration(slides.count)
            let starts = (0...slides.count).map { Int((Double($0) * each * Double(fps)).rounded()) }
            let end = Int((total * Double(fps)).rounded()), fade = max(3, Int(min(0.35, each * 0.4) * Double(fps)))
            var frame = 0, previous: CGImage?, first: UIImage?, last: UIImage?
            for i in 0...slides.count {
                let picture: UIImage
                if i < slides.count {
                    let p = try plain(i)
                    if i == 0 { first = p }
                    if i == slides.count - 1 { last = p }
                    picture = slide(p, slides[i], brand: content.brand)
                } else {
                    guard let first, let last else { throw Failure.encoding }
                    picture = card(first: first, last: last, labels: (slides[0].label, slides[slides.count - 1].label), lines: content.lines, brand: content.brand)
                }
                guard let current = picture.cgImage else { throw Failure.encoding }
                let from = frame, until = i < slides.count ? starts[i + 1] : end
                while frame < until {
                    try Task.checkCancellation()
                    while !input.isReadyForMoreMediaData {
                        guard writer.status == .writing else { throw writer.error ?? Failure.encoding }
                        try await Task.sleep(for: .milliseconds(2))
                    }
                    let alpha = previous == nil ? 1 : min(1, CGFloat(frame - from + 1) / CGFloat(fade))
                    guard let buffer = buffer(adaptor.pixelBufferPool, under: alpha < 1 ? previous : nil, current, alpha: alpha),
                          adaptor.append(buffer, withPresentationTime: CMTime(value: CMTimeValue(frame), timescale: fps)) else { throw writer.error ?? Failure.encoding }
                    frame += 1
                }
                previous = current
                progress(0.4 + 0.6 * Double(frame) / Double(end))
            }
            input.markAsFinished()
            writer.endSession(atSourceTime: CMTime(value: CMTimeValue(end), timescale: fps))
            await writer.finishWriting()
            guard writer.status == .completed else { throw writer.error ?? Failure.encoding }
        } catch {
            if writer.status == .writing { writer.cancelWriting() }
            try? FileManager.default.removeItem(at: url)
            throw error
        }
        return Output(url: url, facesNotFound: content.hidesFaces ? seen.filter(\.faces.isEmpty).count : 0)
    }

    private static func buffer(_ pool: CVPixelBufferPool?, under: CGImage?, _ image: CGImage, alpha: CGFloat) -> CVPixelBuffer? {
        guard let pool else { return nil }
        var out: CVPixelBuffer?
        CVPixelBufferPoolCreatePixelBuffer(nil, pool, &out)
        guard let out else { return nil }
        CVPixelBufferLockBaseAddress(out, [])
        defer { CVPixelBufferUnlockBaseAddress(out, []) }
        guard let ctx = CGContext(data: CVPixelBufferGetBaseAddress(out), width: Int(size.width), height: Int(size.height), bitsPerComponent: 8,
                                  bytesPerRow: CVPixelBufferGetBytesPerRow(out), space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue) else { return nil }
        let r = CGRect(origin: .zero, size: size)
        if let under { ctx.draw(under, in: r) }
        ctx.setAlpha(alpha)
        ctx.draw(image, in: r)
        return out
    }
}
