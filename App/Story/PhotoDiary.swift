import CoreGraphics
import Foundation
import ImageIO
import Observation
import UniformTypeIdentifiers

/// One photo the user picked for the 30-day video (specs/15). The file's name holds its date and id: there is no index to lose.
struct DiaryPhoto: Identifiable, Equatable, Sendable {
    let id: UUID
    var takenAt: Date
    var url: URL
}

/// The user's own photos (specs/15): copies in the app's folder, without metadata, out of the phone's backup.
@MainActor @Observable final class PhotoDiary {
    static let shared = PhotoDiary(dir: .applicationSupportDirectory.appendingPathComponent("Photos", isDirectory: true))
    static let goalDays = 30
    nonisolated static let maxPixels = 2160

    enum Failure: Error { case unreadable }

    let dir: URL
    /// Oldest first.
    private(set) var photos: [DiaryPhoto] = []

    init(dir: URL) {
        self.dir = dir
        reload()
    }

    func reload() {
        let files = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []
        photos = files.compactMap(Self.photo).sorted { ($0.takenAt, $0.id.uuidString) < ($1.takenAt, $1.id.uuidString) }
    }

    /// Adds a copy of picked image data; dated by the file's own capture date, else `now`.
    func add(_ data: Data, now: Date = Date()) async throws {
        let (jpeg, taken) = try await Self.copy(data)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        var folder = dir, values = URLResourceValues()
        values.isExcludedFromBackup = true
        try folder.setResourceValues(values)
        let date = taken.map { $0 > now ? now : $0 } ?? now
        try jpeg.write(to: url(UUID(), date), options: [.atomic, .completeFileProtection])
        reload()
    }

    func setDate(_ photo: DiaryPhoto, _ date: Date) {
        try? FileManager.default.moveItem(at: photo.url, to: url(photo.id, date))
        reload()
    }

    func delete(_ photo: DiaryPhoto) {
        try? FileManager.default.removeItem(at: photo.url)
        reload()
    }

    func deleteAll() throws {
        if FileManager.default.fileExists(atPath: dir.path) { try FileManager.default.removeItem(at: dir) }
        reload()
    }

    /// Day 1 is the oldest photo's calendar day (AC-15.1).
    func day(_ date: Date, calendar: Calendar = .current) -> Int {
        photos.first.map { Self.day(date, from: $0.takenAt, calendar: calendar) } ?? 1
    }

    nonisolated static func day(_ date: Date, from first: Date, calendar: Calendar) -> Int {
        (calendar.dateComponents([.day], from: calendar.startOfDay(for: first), to: calendar.startOfDay(for: date)).day ?? 0) + 1
    }

    private func url(_ id: UUID, _ date: Date) -> URL {
        dir.appendingPathComponent("\(Int((date.timeIntervalSince1970 * 1000).rounded()))_\(id.uuidString).jpg")
    }

    private static func photo(_ url: URL) -> DiaryPhoto? {
        let parts = url.deletingPathExtension().lastPathComponent.split(separator: "_")
        guard url.pathExtension == "jpg", parts.count == 2, let ms = Double(parts[0]), let id = UUID(uuidString: String(parts[1])) else { return nil }
        return DiaryPhoto(id: id, takenAt: Date(timeIntervalSince1970: ms / 1000), url: url)
    }

    /// The upright picture at most `maxPixels` long, encoded anew: location and the rest of the metadata stay behind (AC-15.2).
    @concurrent private static func copy(_ data: Data) async throws -> (Data, Date?) {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil), let image = picture(source, maxPixels: maxPixels) else { throw Failure.unreadable }
        let out = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(out, UTType.jpeg.identifier as CFString, 1, nil) else { throw Failure.unreadable }
        CGImageDestinationAddImage(dest, image, [kCGImageDestinationLossyCompressionQuality: 0.88] as CFDictionary)
        guard CGImageDestinationFinalize(dest) else { throw Failure.unreadable }
        let all = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        let exif = all?[kCGImagePropertyExifDictionary] as? [CFString: Any]
        return (out as Data, (exif?[kCGImagePropertyExifDateTimeOriginal] as? String).flatMap(captureDate))
    }

    nonisolated static func captureDate(_ text: String) -> Date? {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy:MM:dd HH:mm:ss"
        return f.date(from: text)
    }

    nonisolated static func picture(_ source: CGImageSource, maxPixels: Int) -> CGImage? {
        CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixels,
        ] as CFDictionary)
    }

    nonisolated static func picture(_ url: URL, maxPixels: Int) -> CGImage? {
        CGImageSourceCreateWithURL(url as CFURL, nil).flatMap { picture($0, maxPixels: maxPixels) }
    }
}
