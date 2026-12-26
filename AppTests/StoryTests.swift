import AVFoundation
import ImageIO
import SoloEngine
import SwiftData
import SwiftUI
import Testing
import UIKit
import UniformTypeIdentifiers
@testable import GymSpotSolo

/// specs/15: the photos, the closing numbers and the video.
@MainActor @Suite(.serialized) struct StoryTests {
    func diary() -> PhotoDiary {
        PhotoDiary(dir: FileManager.default.temporaryDirectory.appendingPathComponent("story-test-\(UUID().uuidString)", isDirectory: true))
    }

    /// A picture with a drawn body, as JPEG data with a place and a capture date.
    func picture(_ size: CGSize = CGSize(width: 900, height: 1200), color: UIColor = .systemTeal, taken: String? = nil, figure: FigureStyle = .female) throws -> Data {
        let body = ImageRenderer(content: BodyFigure(view: .front, style: figure).frame(width: size.width * 0.5, height: size.height * 0.85)).cgImage
        let image = StoryVideo.draw(size) { ctx in
            ctx.setFillColor(color.cgColor)
            ctx.fill(CGRect(origin: .zero, size: size))
            if let body { UIImage(cgImage: body).draw(in: CGRect(x: size.width * 0.25, y: size.height * 0.08, width: size.width * 0.5, height: size.height * 0.85)) }
        }
        let out = NSMutableData()
        let dest = try #require(CGImageDestinationCreateWithData(out, UTType.jpeg.identifier as CFString, 1, nil))
        var meta: [CFString: Any] = [kCGImagePropertyGPSDictionary: [kCGImagePropertyGPSLatitude: 41.0, kCGImagePropertyGPSLatitudeRef: "N",
                                                                    kCGImagePropertyGPSLongitude: 29.0, kCGImagePropertyGPSLongitudeRef: "E"]]
        if let taken { meta[kCGImagePropertyExifDictionary] = [kCGImagePropertyExifDateTimeOriginal: taken] }
        CGImageDestinationAddImage(dest, try #require(image.cgImage), meta as CFDictionary)
        #expect(CGImageDestinationFinalize(dest))
        return out as Data
    }

    /// AC-15.1
    @Test func daysAreCalendarDays() throws {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = try #require(TimeZone(identifier: "Europe/Berlin"))
        func at(_ m: Int, _ d: Int, _ h: Int) -> Date { c.date(from: DateComponents(year: 2027, month: m, day: d, hour: h))! }
        #expect(PhotoDiary.day(at(3, 27, 23), from: at(3, 27, 1), calendar: c) == 1)
        #expect(PhotoDiary.day(at(3, 28, 1), from: at(3, 27, 23), calendar: c) == 2)
        #expect(PhotoDiary.day(at(4, 25, 0), from: at(3, 27, 23), calendar: c) == 30)  // over the clock change
    }

    /// AC-15.1, AC-15.2
    @Test func aCopyHasNoPlaceAndIsSortedByItsDate() async throws {
        let d = diary()
        defer { try? d.deleteAll() }
        let now = Date()
        let sent = try picture(CGSize(width: 3000, height: 4000), taken: "2026:11:02 08:00:00")
        #expect((CGImageSourceCopyPropertiesAtIndex(try #require(CGImageSourceCreateWithData(sent as CFData, nil)), 0, nil) as? [CFString: Any])?[kCGImagePropertyGPSDictionary] != nil)
        try await d.add(try picture(), now: now)
        try await d.add(sent, now: now)
        try await d.add(try picture(taken: "2099:01:01 08:00:00"), now: now)  // the future is not a capture date
        #expect(d.photos.count == 3 && d.photos[0].takenAt == PhotoDiary.captureDate("2026:11:02 08:00:00"))
        #expect(d.photos.allSatisfy { $0.takenAt <= now.addingTimeInterval(1) })
        let source = try #require(CGImageSourceCreateWithURL(d.photos[0].url as CFURL, nil))
        let props = try #require(CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any])
        #expect(props[kCGImagePropertyGPSDictionary] == nil)
        #expect(max(props[kCGImagePropertyPixelWidth] as? Int ?? 0, props[kCGImagePropertyPixelHeight] as? Int ?? 0) == 2160)
        #expect(try d.dir.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup == true)
        // the same after a restart; a new date moves the photo
        #expect(PhotoDiary(dir: d.dir).photos.map(\.id) == d.photos.map(\.id))
        let moved = d.photos[0]
        d.setDate(moved, now.addingTimeInterval(60))
        #expect(d.photos.last?.id == moved.id && d.photos.count == 3)
        await #expect(throws: PhotoDiary.Failure.self) { try await d.add(Data("no picture".utf8)) }
        let store = try SoloStore.container(inMemory: true)
        try DataPortability.deleteAll(store.mainContext, photos: d)
        #expect(d.photos.isEmpty && !FileManager.default.fileExists(atPath: d.dir.path))
    }

    /// A finished workout with one set of `reps`.
    @discardableResult func workout(_ c: ModelContainer, at: Date, _ exercise: String, reps: Int, kcal: Double?, done: Bool = true) throws -> UUID {
        let info = RecordContext(workoutVersion: nil, sport: "muay_thai", stance: "orthodox", appVersion: "t", blockKind: { _ in "conditioning" }, catalog: { _ in nil })
        let r = SessionRecorder(context: c.mainContext, info: info)
        let sid = UUID(), bid = UUID().uuidString
        try r.write(.session(id: sid.uuidString, workoutId: "w", status: .active, warmupSkipped: false), now: at, view: "front", activeMs: 0)
        try r.write(.set(id: UUID().uuidString, blockId: bid, index: 0, validReps: reps, faultyReps: 0, attempts: reps, target: reps, belowTarget: false, mode: .lenient),
                    now: at, view: "front", activeMs: 0)
        try r.write(.block(id: bid, sessionId: sid.uuidString, index: 0, exerciseId: exercise, exerciseVersion: 1, status: .done), now: at, view: "front", activeMs: 0)
        r.noteEnergy(kcal: kcal, method: "met")
        try r.write(.session(id: sid.uuidString, workoutId: "w", status: done ? .done : .aborted, warmupSkipped: false), now: at, view: "front", activeMs: 0)
        return sid
    }

    /// AC-15.3
    @Test func theClosingNumbersCoverThePhotosDays() throws {
        let c = try SoloStore.container(inMemory: true)
        let day = 86_400.0, first = Calendar.current.startOfDay(for: Date()).addingTimeInterval(-40 * day + 12 * 3600), last = first.addingTimeInterval(29 * day)
        try workout(c, at: first.addingTimeInterval(-day), "pushup", reps: 2, kcal: 900)       // before the first photo
        try workout(c, at: first.addingTimeInterval(-3600), "pushup", reps: 12, kcal: 200)     // the first day, before the photo
        try workout(c, at: first.addingTimeInterval(5 * day), "squat", reps: 20, kcal: nil)     // no weight then: not a zero
        try workout(c, at: first.addingTimeInterval(6 * day), "squat", reps: 24, kcal: 220)
        try workout(c, at: first.addingTimeInterval(7 * day), "pushup", reps: 50, kcal: 900, done: false)
        try workout(c, at: first.addingTimeInterval(8 * day), "slip_left", reps: 1, kcal: 210)
        try workout(c, at: last.addingTimeInterval(-day), "slip_left", reps: 90, kcal: 210)    // an eskiv is not a rep record
        try workout(c, at: last.addingTimeInterval(3600), "pushup", reps: 25, kcal: 210)
        try workout(c, at: last.addingTimeInterval(day), "pushup", reps: 40, kcal: 900)        // after the last photo
        let reflex = ProgressStatsTests()
        try reflex.session(c, at: first.addingTimeInterval(day), reflex: (1, [(.correct, 620)]))
        try reflex.session(c, at: first.addingTimeInterval(2 * day), reflex: (1, [(.correct, 100)]), channel: .screen)
        try reflex.session(c, at: last, reflex: (1, [(.correct, 480)]))
        let all = try c.mainContext.fetch(FetchDescriptor<StoredSession>())
        let s = StoryStats.make(all, first: first, last: last, eskivIds: Set(ExerciseCatalog.eskivIds))
        #expect(s == StoryStats(days: 30, workouts: 9, averageKcal: 210, reps: .init(exerciseId: "pushup", from: 12, to: 25), reaction: .init(from: 620, to: 480)))
        #expect(s.lines(kcal: true).count == 4 && s.lines(kcal: false).count == 3 && s.lines(kcal: true).joined().contains("210"))
        #expect(!s.lines(kcal: false).joined().contains("kcal"))
        // nothing better: no line, no comment
        let short = StoryStats.make(all, first: first, last: first, eskivIds: [])
        #expect(StoryStats.make([], first: first, last: last, eskivIds: []).lines(kcal: true).isEmpty)
        #expect(short.days == 1 && short.workouts == 1 && short.reps == nil && short.reaction == nil)
    }

    /// AC-15.7: Y1's estimate is in the workout's record.
    @Test func aWorkoutKeepsItsCalories() throws {
        let c = try SoloStore.container(inMemory: true)
        try workout(c, at: Date(), "squat", reps: 5, kcal: 123)
        let s = try #require(try c.mainContext.fetch(FetchDescriptor<StoredSession>()).first)
        #expect(s.energyKcal == 123 && s.energyMethod == "met" && s.status == "done")
    }

    /// AC-15.4
    @Test func torsosMeet() {
        typealias T = StoryVideo.Torso
        let sizes = [CGSize(width: 1080, height: 1920), CGSize(width: 1200, height: 1600), CGSize(width: 1600, height: 1200), CGSize(width: 900, height: 1600)]
        let torsos: [T?] = [T(neck: CGPoint(x: 540, y: 500), hip: CGPoint(x: 540, y: 1000)), T(neck: CGPoint(x: 500, y: 420), hip: CGPoint(x: 510, y: 800)),
                            nil, T(neck: CGPoint(x: 480, y: 450), hip: CGPoint(x: 470, y: 900))]
        let rects = StoryVideo.placements(sizes, torsos)
        var necks: [CGPoint] = [], lengths: [CGFloat] = []
        for (i, t) in torsos.enumerated() {
            guard let t else { continue }
            let k = rects[i].width / sizes[i].width
            #expect(abs(k - rects[i].height / sizes[i].height) < 1e-6)
            necks.append(CGPoint(x: rects[i].minX + t.neck.x * k, y: rects[i].minY + t.neck.y * k))
            lengths.append(t.length * k)
        }
        #expect(necks.allSatisfy { abs($0.x - necks[0].x) < 1 && abs($0.y - necks[0].y) < 1 } && lengths.allSatisfy { abs($0 - lengths[0]) < 1 })
        #expect(rects[2].contains(CGRect(origin: .zero, size: StoryVideo.size)))
        #expect(StoryVideo.placements([sizes[1]], [nil])[0].contains(CGRect(x: 1, y: 1, width: 1078, height: 1918)))
    }

    @Test func manyPhotosAreSpreadEvenly() {
        #expect(StoryVideo.sample(3) == [0, 1, 2])
        let many = StoryVideo.sample(95)
        #expect(many.count == 30 && many.first == 0 && many.last == 94 && Set(many).count == 30 && many == many.sorted())
        #expect((2...200).allSatisfy { StoryVideo.duration(StoryVideo.sample($0).count) <= 15 })
    }

    /// AC-15.6: the face's place is covered in the photo and in its blurred ground.
    @Test func aCoveredFaceIsNotInThePicture() throws {
        let red = StoryVideo.draw(CGSize(width: 300, height: 400)) { ctx in
            ctx.setFillColor(UIColor.blue.cgColor); ctx.fill(CGRect(x: 0, y: 0, width: 300, height: 400))
            ctx.setFillColor(UIColor.red.cgColor); ctx.fillEllipse(in: CGRect(x: 120, y: 60, width: 60, height: 80))
        }
        func reds(_ image: UIImage) throws -> Int {
            let cg = try #require(image.cgImage), w = cg.width, h = cg.height
            var px = [UInt8](repeating: 0, count: w * h * 4)
            let ctx = try #require(CGContext(data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                             bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
            return stride(from: 0, to: px.count, by: 4).filter { px[$0] > 110 && px[$0 + 1] < 60 }.count
        }
        let place = CGRect(x: 60, y: 300, width: 900, height: 1200)
        #expect(try reds(StoryVideo.photo(red, in: place)) > 100)
        let covered = StoryVideo.covered(try #require(red.cgImage), [CGRect(x: 110, y: 45, width: 80, height: 110)])
        #expect(try reds(StoryVideo.photo(covered, in: place)) == 0)
    }

    /// AC-15.5: a playable vertical file of the planned length, without sound or place.
    @Test(arguments: [2, 12]) func theVideoIsMade(_ count: Int) async throws {
        let d = diary(), out = FileManager.default.temporaryDirectory.appendingPathComponent("story-out-\(UUID().uuidString)", isDirectory: true)
        defer { try? d.deleteAll(); try? FileManager.default.removeItem(at: out) }
        let colors: [UIColor] = [.systemTeal, .systemIndigo, .systemOrange, .systemGray]
        for i in 0..<count {
            let size = i % 3 == 2 ? CGSize(width: 1600, height: 1200) : CGSize(width: 900, height: 1200)
            try await d.add(try picture(size, color: colors[i % 4], figure: .male))
            d.setDate(try #require(d.photos.last), Date().addingTimeInterval(-Double(count - 1 - i) * 29 / Double(count - 1) * 86_400 - 1))
        }
        #expect(d.day(d.photos[count - 1].takenAt) == 30)
        let lines = StoryStats(days: 30, workouts: 18, averageKcal: 210, reps: .init(exerciseId: "pushup", from: 12, to: 25), reaction: .init(from: 620, to: 480)).lines(kcal: true)
        let made = try await StoryVideo.make(DiaryPage.content(d, lines: lines, hidesFaces: true), to: out)
        #expect((0...count).contains(made.facesNotFound))
        let asset = AVURLAsset(url: made.url)
        let duration = try await asset.load(.duration).seconds
        #expect(abs(duration - StoryVideo.duration(count)) < 0.1 && duration <= 15)
        let video = try #require(try await asset.loadTracks(withMediaType: .video).first)
        #expect(try await video.load(.naturalSize) == StoryVideo.size)
        #expect(try await asset.loadTracks(withMediaType: .audio).isEmpty)
        #expect(try await asset.load(.metadata).allSatisfy { $0.identifier != .quickTimeMetadataLocationISO6709 && $0.identifier != .commonIdentifierLocation })
        if let dir = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"] {
            let g = AVAssetImageGenerator(asset: asset)
            g.maximumSize = CGSize(width: 540, height: 960)
            for (n, t) in [0.2, duration - 4, duration - 1].enumerated() {
                let cg = try await g.image(at: CMTime(seconds: t, preferredTimescale: 600)).image
                try? UIImage(cgImage: cg).pngData()?.write(to: URL(fileURLWithPath: dir).appendingPathComponent("story-\(count)-\(n).png"))
            }
        }
    }

    /// G4 with photos, and the texts in both languages.
    @Test(arguments: ["tr", "en"]) func thePageShowsItsPhotos(_ language: String) async throws {
        let d = diary(), tr = language == "tr"
        defer { try? d.deleteAll() }
        let empty = try await ScreenTextTests.shownText(NavigationStack { DiaryPage(diary: d) }, language: language, name: "diary-empty")
        #expect(ScreenTextTests.reads(empty, tr ? "fotoğraf ekle" : "add photos"), "G4 [\(language)]: \(empty)")
        for back in [29.0, 12, 0] {
            try await d.add(try picture())
            d.setDate(try #require(d.photos.last), Date().addingTimeInterval(-back * 86_400 - 1))
        }
        let text = try await ScreenTextTests.shownText(NavigationStack { DiaryPage(diary: d) }, language: language, size: CGSize(width: 393, height: 1100), name: "diary", dark: true)
        #expect(ScreenTextTests.reads(text, tr ? "video oluştur" : "make the video"), "G4 [\(language)]: \(text)")
        #expect(ScreenTextTests.reads(text, tr ? "bu telefonda kalır" : "stay on this phone"), "G4 [\(language)]: \(text)")
    }

    /// The share sheet's "Save Video" stops an app that has no such text; reading the library is never asked.
    @Test func onlyAddingToPhotosIsDeclared() {
        #expect(Bundle.main.object(forInfoDictionaryKey: "NSPhotoLibraryAddUsageDescription") != nil)
        #expect(Bundle.main.object(forInfoDictionaryKey: "NSPhotoLibraryUsageDescription") == nil)
    }
}
