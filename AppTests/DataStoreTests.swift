import Foundation
import SoloEngine
import SwiftData
import Testing
@testable import GymSpotSolo

/// specs/11 Bölüm 1: the SwiftData model, its migration plan (AC-11.1) and the
/// insert-only engine records (AC-11.2).
@MainActor @Suite struct DataStoreTests {
    static let info = RecordContext(workoutVersion: nil, sport: "muay_thai", stance: "orthodox", appVersion: "test",
                                    blockKind: { $0 == 0 ? "warmup" : "technique" }, catalog: { _ in nil })

    // MARK: AC-11.1

    @Test func theCurrentSchemaIsTheLastOfTheMigrationPlan() {
        let schemas = SoloMigrationPlan.schemas
        #expect(schemas.last.map { ObjectIdentifier($0) } == ObjectIdentifier(SoloSchemaV5.self))
        let versions = schemas.map { $0.versionIdentifier }
        #expect(versions == versions.sorted() && Set(versions).count == versions.count)
        // one stage between each pair of schema versions
        #expect(SoloMigrationPlan.stages.count == schemas.count - 1)
        #expect(SoloStore.schema.entities.count == SoloSchemaV5.models.count)
    }

    /// The migration test of the first version: a store written by V1 opens through the plan with its data.
    /// Each later schema adds a case that opens a store written by the previous one.
    @Test func aStoreWrittenByV1OpensThroughTheMigrationPlan() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let url = dir.appendingPathComponent("solo.store")
        let created = Date(timeIntervalSince1970: 1_800_000_000)
        do {
            let v1 = try ModelContainer(for: Schema(versionedSchema: SoloSchemaV1.self),
                                        configurations: ModelConfiguration(url: url))
            let p = SoloSchemaV1.Profile(createdAt: created)
            p.stance = "southpaw"
            v1.mainContext.insert(p)
            try v1.mainContext.save()
        }
        let reopened = try SoloStore.container(url: url)
        let profiles = try reopened.mainContext.fetch(FetchDescriptor<Profile>())
        #expect(profiles.count == 1)
        #expect(profiles.first?.stance == "southpaw" && profiles.first?.createdAt == created)
        // V2 (specs/05 "İşaret kanalı"): the profile keeps the MVP cue channel
        #expect(profiles.first?.cueChannel == "voice_screen")
    }

    /// V3 (specs/06 Bölüm 5, specs/07): a store written by V2 opens with its data and takes the new entities.
    @Test func aStoreWrittenByV2OpensThroughTheMigrationPlan() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let url = dir.appendingPathComponent("solo.store")
        do {
            let v2 = try ModelContainer(for: Schema(versionedSchema: SoloSchemaV2.self), configurations: ModelConfiguration(url: url))
            let p = SoloSchemaV2.Profile(createdAt: Date(timeIntervalSince1970: 1_800_000_000))
            p.cueChannel = "voice"
            p.heightCm = 180
            v2.mainContext.insert(p)
            try v2.mainContext.save()
        }
        let reopened = try SoloStore.container(url: url)
        let ctx = reopened.mainContext
        let profiles = try ctx.fetch(FetchDescriptor<Profile>())
        #expect(profiles.count == 1 && profiles.first?.cueChannel == "voice" && profiles.first?.heightCm == 180)
        ctx.insert(CustomWorkoutRecord(createdAt: Date(), name: "a", source: "builder", workoutJSON: Data("{}".utf8)))
        ctx.insert(PostureRecord(takenAt: Date(), measures: ["shoulder_tilt": 1.2], bands: ["shoulder_tilt": "balanced"], flags: [],
                                 quality: 0.9, tiltDeg: 0))
        try ctx.save()
        #expect(try ctx.fetchCount(FetchDescriptor<CustomWorkoutRecord>()) == 1)
        #expect(try ctx.fetch(FetchDescriptor<PostureRecord>()).first?.measures["shoulder_tilt"] == 1.2)
    }

    /// V4 (specs/04 "Sporcu figürü"): a store written by V3 keeps its profile and workouts; the figure is not chosen yet.
    @Test func aStoreWrittenByV3OpensThroughTheMigrationPlan() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let url = dir.appendingPathComponent("solo.store")
        do {
            let v3 = try ModelContainer(for: Schema(versionedSchema: SoloSchemaV3.self), configurations: ModelConfiguration(url: url))
            let p = SoloSchemaV2.Profile(createdAt: Date(timeIntervalSince1970: 1_800_000_000))
            p.weightKg = 70
            p.stance = "southpaw"
            v3.mainContext.insert(p)
            v3.mainContext.insert(SoloSchemaV3.CustomWorkout(createdAt: Date(), name: "a", source: "builder", workoutJSON: Data("{}".utf8)))
            try v3.mainContext.save()
        }
        let reopened = try SoloStore.container(url: url)
        let ctx = reopened.mainContext
        let p = try #require(try ctx.fetch(FetchDescriptor<Profile>()).first)
        #expect(p.weightKg == 70 && p.stance == "southpaw" && p.figure == nil)
        #expect(try ctx.fetchCount(FetchDescriptor<CustomWorkoutRecord>()) == 1)
        p.figure = "female"
        try ctx.save()
        #expect(try ctx.fetch(FetchDescriptor<Profile>()).first?.figure == "female")
    }

    /// V5 (specs/04 "Ekipmanlı hareketler"): a store written by V4 keeps its profile; no equipment is chosen yet.
    @Test func aStoreWrittenByV4OpensThroughTheMigrationPlan() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let url = dir.appendingPathComponent("solo.store")
        do {
            let v4 = try ModelContainer(for: Schema(versionedSchema: SoloSchemaV4.self), configurations: ModelConfiguration(url: url))
            let p = SoloSchemaV4.Profile(createdAt: Date(timeIntervalSince1970: 1_800_000_000))
            p.weightKg = 70
            p.figure = "female"
            v4.mainContext.insert(p)
            try v4.mainContext.save()
        }
        do {
            let reopened = try SoloStore.container(url: url)
            let p = try #require(try reopened.mainContext.fetch(FetchDescriptor<Profile>()).first)
            #expect(p.weightKg == 70 && p.figure == "female" && p.equipment.isEmpty)
            p.equipment = ["band", "dumbbell"]
            reopened.mainContext.insert(MoveLoad(sessionId: UUID(), exerciseId: "db_curl", kg: 8, at: Date()))
            try reopened.mainContext.save()
        }
        let again = try SoloStore.container(url: url)
        #expect(try again.mainContext.fetch(FetchDescriptor<Profile>()).first?.equipment == ["band", "dumbbell"])
        #expect(try again.mainContext.fetch(FetchDescriptor<MoveLoad>()).first?.kg == 8)
    }

    /// specs/11 `MoveLoad`: one row for each session and move, the last value first next time; 0 is not written.
    @Test func theDumbbellWeightIsKeptBySessionAndMove() throws {
        let c = try SoloStore.container(inMemory: true)
        func session(_ at: Double) throws -> SessionRecorder {
            let r = SessionRecorder(context: c.mainContext, info: Self.info)
            try r.write(.session(id: UUID().uuidString, workoutId: "w", status: .active, warmupSkipped: false), now: Date(timeIntervalSince1970: at),
                        view: "side", activeMs: 0)
            return r
        }
        let a = try session(100)
        a.noteLoad("db_curl", kg: 0, at: Date(timeIntervalSince1970: 101))
        #expect(a.lastLoad("db_curl") == nil)
        a.noteLoad("db_curl", kg: 6, at: Date(timeIntervalSince1970: 102))
        a.noteLoad("db_curl", kg: 8, at: Date(timeIntervalSince1970: 103))
        a.noteLoad("db_row", kg: 12, at: Date(timeIntervalSince1970: 104))
        let b = try session(200)
        #expect(b.lastLoad("db_curl") == 8 && b.lastLoad("db_row") == 12 && b.lastLoad("db_rdl") == nil)
        b.noteLoad("db_curl", kg: 9, at: Date(timeIntervalSince1970: 201))
        #expect(try c.mainContext.fetchCount(FetchDescriptor<MoveLoad>()) == 3)
        #expect(b.lastLoad("db_curl") == 9)
    }

    // MARK: records

    private func ids(_ n: Int) -> [String] { (0..<n).map { _ in UUID().uuidString } }

    @Test func theEngineRecordsBecomeASessionTree() throws {
        let container = try SoloStore.container(inMemory: true)
        let recorder = SessionRecorder(context: container.mainContext, info: Self.info)
        let t0 = Date(timeIntervalSince1970: 1_800_000_000)
        let at = { (s: Double) in t0.addingTimeInterval(s) }
        let id = ids(8)
        let (session, warmup, block, set) = (id[0], id[1], id[2], id[3])

        try recorder.write(.session(id: session, workoutId: "eskiv_temeli", status: .active, warmupSkipped: false), now: at(0), view: "front", activeMs: 0)
        try recorder.write(.block(id: warmup, sessionId: session, index: 0, exerciseId: nil, exerciseVersion: nil, status: .done), now: at(60), view: "front", activeMs: 0)
        recorder.setStarted(set, at: at(70))
        try recorder.write(.rep(id: id[4], setId: set, outcome: .valid, faults: [], durationMs: 700, counted: true), now: at(72), view: "front", activeMs: 0)
        try recorder.write(.rep(id: id[5], setId: set, outcome: .faulty, faults: ["guard_dropped"], durationMs: 800, counted: true), now: at(74), view: "front", activeMs: 0)
        try recorder.write(.rep(id: id[6], setId: set, outcome: .incomplete, faults: [], durationMs: 400, counted: false), now: at(76), view: "front", activeMs: 0)
        // nothing below the session is stored before its set is final
        #expect(try container.mainContext.fetchCount(FetchDescriptor<StoredAttempt>()) == 0)
        try recorder.write(.set(id: set, blockId: block, index: 0, validReps: 1, faultyReps: 1, attempts: 3, target: 10, belowTarget: true,
                                mode: .lenient), now: at(80), view: "front", activeMs: 10_000)
        try recorder.write(.block(id: block, sessionId: session, index: 1, exerciseId: "slip_left", exerciseVersion: 2, status: .done), now: at(81), view: "front", activeMs: 10_000)
        try recorder.write(.session(id: session, workoutId: "eskiv_temeli", status: .done, warmupSkipped: false), now: at(90), view: "front", activeMs: 10_000)

        let sessions = try container.mainContext.fetch(FetchDescriptor<StoredSession>())
        let s = try #require(sessions.first)
        #expect(sessions.count == 1)
        #expect(s.id.uuidString == session && s.status == "done" && s.startedAt == at(0) && s.endedAt == at(90) && s.activeMs == 10_000)
        #expect(s.sport == "muay_thai" && s.workoutVersion == nil && s.degradations.isEmpty)
        let blocks = s.blocks.sorted { $0.position < $1.position }
        #expect(blocks.map(\.kind) == ["warmup", "technique"])
        #expect(blocks[1].exerciseId == "slip_left" && blocks[1].exerciseVersion == 2)
        let stored = try #require(blocks[1].sets.first)
        #expect(stored.startedAt == at(70) && stored.endedAt == at(80))
        #expect(stored.validReps == 1 && stored.faultyReps == 1 && stored.incompleteReps == 1 && stored.plannedReps == 10 && stored.belowTarget)
        let attempts = stored.attempts.sorted { $0.index < $1.index }
        #expect(attempts.map(\.outcome) == ["valid", "faulty", "incomplete"])
        #expect(attempts[1].faults == ["guard_dropped"] && attempts[1].durationMs == 800)
    }

    /// AC-11.2: engine records are insert-only. Their properties have no public setter (compile time); a record
    /// emitted again with the same id, even with other values, leaves the stored one as it was.
    @Test func anEngineRecordIsWrittenOnce() throws {
        let container = try SoloStore.container(inMemory: true)
        let recorder = SessionRecorder(context: container.mainContext, info: Self.info)
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let id = ids(4)
        try recorder.write(.session(id: id[0], workoutId: "w", status: .active, warmupSkipped: false), now: now, view: "side", activeMs: 0)
        try recorder.write(.rep(id: id[1], setId: id[2], outcome: .valid, faults: [], durationMs: 700, counted: true), now: now, view: "side", activeMs: 0)
        try recorder.write(.rep(id: id[1], setId: id[2], outcome: .faulty, faults: ["x"], durationMs: 1, counted: true), now: now, view: "side", activeMs: 0)
        let set = SessionRecord.set(id: id[2], blockId: id[3], index: 0, validReps: 1, faultyReps: 0, attempts: 1, target: nil,
                                    belowTarget: false, mode: nil)
        try recorder.write(set, now: now, view: "side", activeMs: 0)
        try recorder.write(.set(id: id[2], blockId: id[3], index: 0, validReps: 9, faultyReps: 9, attempts: 18, target: nil,
                                belowTarget: true, mode: nil), now: now, view: "side", activeMs: 0)
        let sets = try container.mainContext.fetch(FetchDescriptor<StoredSet>())
        let attempts = try container.mainContext.fetch(FetchDescriptor<StoredAttempt>())
        #expect(sets.count == 1 && sets.first?.validReps == 1 && sets.first?.view == "side")
        #expect(attempts.count == 1 && attempts.first?.outcome == "valid")
    }
}
