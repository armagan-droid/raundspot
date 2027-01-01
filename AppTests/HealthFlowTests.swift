import Foundation
import HealthKit
import SoloCapture
import SoloEngine
import SoloHealth
import SwiftData
import Testing
@testable import GymSpotSolo

final class RecordingHealthStore: HealthStore, @unchecked Sendable {
    var calls: [String] = []
    var energy: [Double] = []
    var deleted: [UUID] = []
    /// What `deleteWorkouts` throws, if anything.
    var failure: Error?
    let uuid = UUID()
    func begin(at: Date, activity: HealthActivity) { calls.append("begin \(activity.rawValue)") }
    func addActivity(_ type: HealthActivity, start: Date, end: Date) { calls.append("activity \(type.rawValue)") }
    func addEnergy(kcal: Double, start: Date, end: Date) { energy.append(kcal); calls.append("energy") }
    func pause(at: Date) { calls.append("pause") }
    func resume(at: Date) { calls.append("resume") }
    func finish(at: Date, saved: @escaping @Sendable (UUID?) -> Void) { calls.append("finish"); saved(uuid) }
    func discard() { calls.append("discard") }
    func deleteWorkouts(uuids: [UUID]) async throws {
        if let failure { throw failure }
        deleted += uuids
    }
}

/// specs/08 through the app: a workout on the fake camera reaches Apple Health as one workout with its block
/// and energy (AC-8.2 with and without a weight); Y1 has the estimate.
@MainActor @Suite struct HealthFlowTests {
    func run(weight: Double?, minutes: Double, recorder: SessionRecorder? = nil) async throws -> (TrainingModel, RecordingHealthStore) {
        let store = RecordingHealthStore()
        let clock = ManualClock()
        let seq = try FakeCameraTests.slips()
        let source = SequenceFrameSource(sequence: seq, clock: clock)
        let model = TrainingModel(single: try #require(ExerciseCatalog.pack("slip_left")), recorder: recorder, source: source, clock: clock,
                                  settings: TrainingSettings(weightKg: weight), health: store)
        await model.confirmSpace()
        var activeSince: Double?
        for _ in 0..<20_000 where !model.state.isTerminal {
            clock.advance(byMs: 1000 / seq.fps)
            source.pump()
            model.tick()
            if model.state == .ready { model.act(.start) }
            if model.state == .active { activeSince = activeSince ?? clock.nowMs }
            if model.state == .confirm { model.act(.continueSet) }
            if let a = activeSince, clock.nowMs - a > minutes * 60_000 { model.act(.endSet) }
        }
        model.close()
        return (model, store)
    }

    @Test func aWorkoutReachesAppleHealthWithItsEnergy() async throws {
        let (model, store) = try await run(weight: 70, minutes: 4)
        #expect(model.state == .sessionDone)
        #expect(store.calls.first == "begin martialArts" && store.calls.last == "finish")
        #expect(store.calls.contains("activity martialArts") && store.energy.count == 1)
        let kcal = try #require(model.sessionKcal)
        #expect(kcal > 0 && abs(store.energy[0] - kcal) < 1)
    }

    @Test func withoutAWeightNoEnergyIsWritten() async throws {
        let (model, store) = try await run(weight: nil, minutes: 1)
        #expect(model.sessionKcal == nil)
        #expect(store.energy.isEmpty && store.calls.last == "finish")
    }

    func recorder(_ c: ModelContainer) -> SessionRecorder {
        SessionRecorder(context: c.mainContext, info: RecordContext(workoutVersion: nil, sport: "muay_thai", stance: "orthodox", appVersion: "t",
                                                                    blockKind: { _ in "technique" }, catalog: { _ in nil }))
    }

    /// A finished session in the store; `health` is its workout in Apple Health.
    @discardableResult func stored(_ c: ModelContainer, health: UUID?) throws -> StoredSession {
        let id = UUID()
        try recorder(c).write(.session(id: id.uuidString, workoutId: "w", status: .active, warmupSkipped: false), now: Date(), view: "front", activeMs: 0)
        let s = try #require(try c.mainContext.fetch(FetchDescriptor<StoredSession>()).first { $0.id == id })
        s.healthKitWorkoutUUID = health
        try c.mainContext.save()
        return s
    }

    func count(_ c: ModelContainer) throws -> Int { try c.mainContext.fetchCount(FetchDescriptor<StoredSession>()) }

    /// AC-8.12: the session keeps the UUID Apple Health gave its workout.
    @Test func theSessionKeepsTheWorkoutsUUID() async throws {
        let c = try SoloStore.container(inMemory: true)
        let (_, store) = try await run(weight: 70, minutes: 1, recorder: recorder(c))
        let session = try #require(try c.mainContext.fetch(FetchDescriptor<StoredSession>()).first)
        for _ in 0..<100 where session.healthKitWorkoutUUID == nil { try await Task.sleep(for: .milliseconds(10)) }
        #expect(session.healthKitWorkoutUUID == store.uuid)
    }

    @Test func deletingASessionWithItsHealthRecord() async throws {
        let c = try SoloStore.container(inMemory: true)
        let health = RecordingHealthStore(), id = UUID()
        try stored(c, health: UUID())
        try await DataPortability.delete(try stored(c, health: id), c.mainContext, health: health)
        #expect(try health.deleted == [id] && count(c) == 1)
        // "Yalnız uygulamadan sil"
        try DataPortability.delete(try stored(c, health: UUID()), c.mainContext)
        #expect(try health.deleted == [id] && count(c) == 1)
    }

    @Test func deletingEverythingWithTheHealthRecords() async throws {
        let c = try SoloStore.container(inMemory: true)
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let photos = PhotoDiary(dir: dir), checkpoints = SessionCheckpointStore(dir: dir)
        #expect(DataPortability.healthWorkouts(c.mainContext).isEmpty)
        let ids = [UUID(), UUID()]
        for id in ids { try stored(c, health: id) }
        try stored(c, health: nil)
        let health = RecordingHealthStore()
        try await DataPortability.deleteAll(c.mainContext, health: health, photos: photos, checkpoints: checkpoints)
        #expect(try Set(health.deleted) == Set(ids) && count(c) == 0)
    }

    /// Apple Health said no: nothing is lost here, so the user can try again.
    @Test func aFailedHealthDeleteKeepsTheSessions() async throws {
        struct Denied: Error {}
        let c = try SoloStore.container(inMemory: true)
        let health = RecordingHealthStore()
        health.failure = Denied()
        let s = try stored(c, health: UUID())
        await #expect(throws: Denied.self) { try await DataPortability.delete(s, c.mainContext, health: health) }
        await #expect(throws: Denied.self) { try await DataPortability.deleteAll(c.mainContext, health: health) }
        #expect(try count(c) == 1)
    }

    /// AC-8.13 on the ready-made workouts.
    @Test func theReadyMadeWorkoutsTypes() throws {
        func main(_ id: String) throws -> HealthActivity {
            let w = try #require(ExerciseCatalog.workouts(ExerciseCatalog.load()).first { $0.id == id })
            return .main(w.blocks.map { (TrainingModel.healthKind($0), UserWorkout.estimatedSeconds($0)) }, sport: w.sport)
        }
        #expect(try main("eskiv_temeli") == .martialArts)
        #expect(try main("refleks") == .martialArts)
        #expect(try main("kondisyon") == .functionalStrengthTraining)
        #expect(try main("evde_boks") == .boxing)
    }

    /// AC-8.13: nothing is asked for that v1.0 does not use, and the text says the same.
    @Test func onlyWeightAndHeartRateAreRead() throws {
        #expect(LiveHealthStore.readTypes == [HKQuantityType(.bodyMass), HKQuantityType(.heartRate)])
        for lang in ["tr", "en"] {
            let path = try #require(Bundle.main.path(forResource: lang, ofType: "lproj"))
            let text = try #require(Bundle(path: path)).localizedString(forKey: "NSHealthShareUsageDescription", value: nil, table: "InfoPlist")
            #expect(text.contains(lang == "tr" ? "Kilon" : "weight") && text.contains(lang == "tr" ? "nabız" : "heart rate"))
            for word in [" age", " sex", "yaşın", "cinsiyet"] { #expect(!text.contains(word), "\(text)") }
        }
    }

    /// O5: the weight from Apple Health is only shown; it is the user's once they take it.
    @Test func theHealthWeightNeedsTheUsersYes() {
        let now = Date()
        var e = WeightEntry()
        e.show((72.46, now.addingTimeInterval(-86_400)), now: now)
        #expect(e.health == .found(72.46) && e.kg == nil)
        e.useHealthWeight()
        #expect(e.kg == 72.5)
        var old = WeightEntry()
        old.show((72, now.addingTimeInterval(-91 * 86_400)), now: now)
        old.useHealthWeight()
        #expect(old.health == .none && old.kg == nil)
    }
}
