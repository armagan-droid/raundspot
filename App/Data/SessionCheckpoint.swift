import Foundation
import SoloEngine

/// A workout in progress as it is kept on the phone (specs/06 E4): enough to go on with it, or to close its record,
/// after the app was closed. No frame and no landmark (specs/10).
struct SessionCheckpoint: Codable, Equatable {
    static let formatVersion = 1

    var formatVersion = Self.formatVersion
    var savedAt: Date
    var workoutId: String
    /// As it runs: picks made, circuits opened, reflex levels fixed.
    var workout: Workout
    var reflexLevel: Int
    var stance: String
    /// Fixed at the session's start (specs/06).
    var exerciseVersions: [String: Int]
    var holdTargetsMs: [String: Int]
    /// `SessionMachine.serialize()`.
    var machine: Data
    var records: [SessionRecord]
    /// Host time of the saved state; the host times below are on the same clock.
    var hostMs: Double
    var sessionStartMs: Double
    var setStartedAt: Date?
    var activeMs: Double
    var degradations: [String]
    /// Trials of the reflex set in progress; they reach the store with their set.
    var trials: [ReflexTrialRecord]
    var reflexSets: [FinishedReflexSet]
    var energy: [EnergySegment]
    var energyBlock: EnergyBlock?
    var health: HealthLog

    struct FinishedReflexSet: Codable, Equatable {
        var blockIndex: Int
        var trials: [ReflexTrialRecord]
    }

    struct EnergyBlock: Codable, Equatable {
        var index: Int
        var firstSegment: Int
        /// Host ms.
        var at: Double
    }

    /// What Apple Health was told so far: an unfinished workout is not kept there when the app is closed (specs/08).
    struct HealthLog: Codable, Equatable {
        struct Entry: Codable, Equatable {
            var kind: String
            var start: Date
            var end: Date
            var kcal: Double?
        }
        var began: Date?
        var blocks: [Entry] = []
    }

    /// Wall time: host time stops while the phone sleeps. A clock set back counts as no time.
    func elapsedMs(now: Date) -> Double { max(0, now.timeIntervalSince(savedAt) * 1000) }

    /// Nil when it cannot go on: a template is gone or has another version (the app was updated).
    func packs(from all: [String: LoadedRulePack]) -> [String: LoadedRulePack]? {
        let needed = Set(workout.blocks.compactMap(\.exerciseId))
        return needed.allSatisfy { all[$0]?.pack.version == exerciseVersions[$0] } ? all : nil
    }
}

/// The one file of the workout in progress (specs/10 "Güvenlik"): written whole, out of the phone's backup, and
/// writable while the phone is locked.
struct SessionCheckpointStore {
    static let shared = SessionCheckpointStore(dir: .applicationSupportDirectory)

    let url: URL

    init(dir: URL) { url = dir.appendingPathComponent("active-session.json") }

    func save(_ c: SessionCheckpoint) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(c).write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        // an atomic write makes a new file: marked each time
        var file = url, values = URLResourceValues()
        values.isExcludedFromBackup = true
        try file.setResourceValues(values)
    }

    /// The saved workout; a file that cannot be read is removed.
    func load() -> SessionCheckpoint? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        guard let c = try? JSONDecoder().decode(SessionCheckpoint.self, from: data), c.formatVersion == SessionCheckpoint.formatVersion,
              (try? JSONDecoder().decode(SessionSnapshot.self, from: c.machine)) != nil else {
            clear()
            return nil
        }
        return c
    }

    func clear() { try? FileManager.default.removeItem(at: url) }
}
