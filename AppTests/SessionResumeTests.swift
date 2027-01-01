import Foundation
import SoloCapture
import SoloEngine
import SoloHealth
import SwiftData
import Testing
@testable import GymSpotSolo

/// AC-6.21 (specs/06 E4): a workout the app was closed in goes on, or its record is closed, from its one file.
/// "Closed" is a model let go without `close()`; the new one starts on another clock, as after a reboot.
@MainActor @Suite struct SessionResumeTests {
    @MainActor struct Phone {
        let container: ModelContainer
        let store: SessionCheckpointStore
        let info = RecordContext(workoutVersion: nil, sport: "muay_thai", stance: "orthodox", appVersion: "t",
                                 blockKind: { _ in "technique" }, catalog: { _ in nil })

        init() throws {
            container = try SoloStore.container(inMemory: true)
            store = SessionCheckpointStore(dir: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true))
        }

        var sessions: [StoredSession] { get throws { try container.mainContext.fetch(FetchDescriptor<StoredSession>()) } }
        var hasFile: Bool { FileManager.default.fileExists(atPath: store.url.path) }

        func discard() { try? FileManager.default.removeItem(at: store.url.deletingLastPathComponent()) }
    }

    /// A model with its fake camera and clock.
    @MainActor struct Run {
        let model: TrainingModel
        let source: SequenceFrameSource
        let clock: ManualClock

        func until(_ done: () -> Bool, maxMs: Double = 90_000) {
            var elapsed = 0.0
            while !done(), elapsed < maxMs {
                clock.advance(byMs: 1000 / source.sequence.fps)
                elapsed += 1000 / source.sequence.fps
                source.pump()
                model.tick()
            }
        }
    }

    func started(_ phone: Phone, workout: Workout, sequence: LandmarkSequence? = nil, health: HealthStore? = nil) async throws -> Run {
        let clock = ManualClock(startMs: 9_000_000)
        let source = SequenceFrameSource(sequence: try sequence ?? FakeCameraTests.slips(), clock: clock)
        let model = TrainingModel(workout: workout, packs: try packs(), recorder: SessionRecorder(context: phone.container.mainContext, info: phone.info),
                                  source: source, clock: clock, settings: TrainingSettings(weightKg: 70), health: health, checkpoints: phone.store)
        #expect(!phone.hasFile)  // nothing to go on with before the space is confirmed
        await model.confirmSpace()
        return Run(model: model, source: source, clock: clock)
    }

    /// The app opens again, `minutes` after the save.
    func reopened(_ phone: Phone, minutes: Double, sequence: LandmarkSequence? = nil, health: HealthStore? = nil) throws -> Run {
        var saved = try #require(phone.store.load())
        saved.savedAt = Date().addingTimeInterval(-minutes * 60)
        let id = try #require(try phone.sessions.first?.id.uuidString)
        let clock = ManualClock(startMs: 1000)
        let source = SequenceFrameSource(sequence: try sequence ?? FakeCameraTests.slips(), clock: clock)
        let recorder = try #require(SessionRecorder(context: phone.container.mainContext, info: phone.info, resuming: id))
        let model = TrainingModel(restoring: saved, packs: try packs(), recorder: recorder, source: source, clock: clock,
                                  settings: TrainingSettings(weightKg: 70), health: health, checkpoints: phone.store)
        return Run(model: model, source: source, clock: clock)
    }

    func packs() throws -> [String: LoadedRulePack] { ["slip_left": try #require(ExerciseCatalog.pack("slip_left"))] }

    func slips(sets: Int = 2, reps: Int = 3) -> Workout {
        Workout(id: "w", name: LocalizedText(tr: "Kaçış", en: "Slips"), estimatedMinutes: 2,
                blocks: [.technique(exerciseId: "slip_left", sets: sets, reps: reps, restSec: 5, mode: .lenient)])
    }

    /// Into the second set with one rep counted.
    func inTheSecondSet(_ phone: Phone, health: HealthStore? = nil) async throws -> Run {
        let run = try await started(phone, workout: slips(), health: health)
        func set(_ i: Int, reps: Int) {
            run.until { run.model.state == .ready && run.model.snapshot.setIndex == i }
            run.model.act(.start)
            run.until { run.model.snapshot.setIndex > i || run.model.state == .active && run.model.snapshot.setIndex == i && run.model.counted >= reps }
        }
        set(0, reps: 99)
        set(1, reps: 1)
        #expect(run.model.state == .active && run.model.counted == 1)
        return run
    }

    @Test func theFileIsWholeOutOfTheBackupAndReadsBackTheSame() async throws {
        let phone = try Phone()
        defer { phone.discard() }
        let run = try await inTheSecondSet(phone)
        defer { run.model.close() }
        let saved = try #require(phone.store.load())
        #expect(saved.workoutId == "w" && saved.workout == run.model.workout && saved.exerciseVersions["slip_left"] != nil)
        #expect(saved.records == run.model.records)
        try phone.store.save(saved)
        #expect(phone.store.load() == saved)
        #expect(try phone.store.url.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup == true)
        let text = String(decoding: try Data(contentsOf: phone.store.url), as: UTF8.self)
        for word in ["landmark", "image", "frames", "visibility"] { #expect(!text.contains(word), "\(word)") }
    }

    @Test func anUnreadableFileIsRemoved() throws {
        let phone = try Phone()
        defer { phone.discard() }
        #expect(phone.store.load() == nil)
        try FileManager.default.createDirectory(at: phone.store.url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("{}".utf8).write(to: phone.store.url)
        #expect(phone.store.load() == nil && !phone.hasFile)
    }

    @Test func goingToTheBackgroundPausesAndSavesAgain() async throws {
        let phone = try Phone()
        defer { phone.discard() }
        let run = try await started(phone, workout: slips())
        defer { run.model.close() }
        run.model.appWentToBackground()
        let first = try #require(phone.store.load())
        #expect(run.model.state == .paused)
        // paused already: the 30 minutes still count from the last time the app was left
        run.model.appWentToBackground()
        #expect(try #require(phone.store.load()).savedAt > first.savedAt)
    }

    @Test func withinThirtyMinutesItGoesOnWhereItWas() async throws {
        let phone = try Phone()
        defer { phone.discard() }
        _ = try await inTheSecondSet(phone)

        let run = try reopened(phone, minutes: 10)
        defer { run.model.close() }
        #expect(run.model.state == .paused && run.model.snapshot.pauseReason == .restored)
        #expect(run.model.counted == 1 && run.model.snapshot.setIndex == 1)
        await run.model.startRestored()
        run.until({ false }, maxMs: 1000)
        #expect(run.model.state == .paused)  // the user says when
        run.model.act(.resume)
        #expect(run.model.state == .countdown)
        run.until { run.model.state.isTerminal }
        #expect(run.model.state == .sessionDone && !phone.hasFile)

        // one session, with the sets and reps of before and after
        let sessions = try phone.sessions
        #expect(sessions.count == 1 && sessions.first?.status == "done")
        let sets = try #require(sessions.first?.blocks.first).sets.sorted { $0.setIndex < $1.setIndex }
        #expect(sets.count == 2 && sets.map { $0.validReps + $0.faultyReps } == [3, 3])
        #expect(sets.allSatisfy { $0.attempts.count == $0.validReps + $0.faultyReps + $0.incompleteReps })
    }

    @Test func afterThirtyMinutesItIsAborted() async throws {
        let phone = try Phone()
        defer { phone.discard() }
        _ = try await inTheSecondSet(phone)
        let run = try reopened(phone, minutes: 31)
        defer { run.model.close() }
        #expect(run.model.state == .aborted && !phone.hasFile)
        let s = try #require(try phone.sessions.first)
        #expect(s.status == "aborted" && s.activeMs > 0)
        // it ended when the app was closed, not when it was opened again
        let ended = try #require(s.endedAt)
        #expect(abs(ended.timeIntervalSinceNow + 31 * 60) < 5)
        #expect(s.blocks.first?.status == "partial" && s.blocks.first?.sets.count == 2)
    }

    @Test func finishOnTheOfferClosesIt() async throws {
        let phone = try Phone()
        defer { phone.discard() }
        _ = try await inTheSecondSet(phone)
        let run = try reopened(phone, minutes: 5)
        run.model.finishRestored()
        #expect(run.model.state == .aborted && !phone.hasFile)
        #expect(try phone.sessions.map(\.status) == ["aborted"])
    }

    @Test func aFinishedOrAbortedWorkoutLeavesNoFile() async throws {
        let phone = try Phone()
        defer { phone.discard() }
        let run = try await started(phone, workout: slips())
        defer { run.model.close() }
        #expect(phone.hasFile)
        run.model.act(.abort)
        #expect(!phone.hasFile)
        run.model.appWentToBackground()
        #expect(!phone.hasFile)
    }

    /// Trials answered before the app was closed count, and reach the store with their set.
    @Test func aReflexSetKeepsItsTrials() async throws {
        let phone = try Phone()
        defer { phone.discard() }
        let still = try ReflexFlowTests.still()
        let workout = Workout(id: "r", name: LocalizedText(tr: "r", en: "r"), estimatedMinutes: 2,
                              blocks: [.reflex(catalogId: "muay_thai", level: .fixed(1), cues: 3, restSec: 0, sets: 1)])
        let first = try await started(phone, workout: workout, sequence: still)
        first.until { first.model.state == .ready }
        first.model.act(.start)
        first.until { first.model.reflexCount?.done == 2 }

        let run = try reopened(phone, minutes: 1, sequence: still)
        defer { run.model.close() }
        #expect(run.model.reflexCount?.done == 2)
        await run.model.startRestored()
        run.model.act(.resume)
        run.until { run.model.state.isTerminal }
        #expect(run.model.state == .sessionDone && run.model.reflexSummary?.total == 3)
        let trials = try phone.container.mainContext.fetch(FetchDescriptor<StoredReflexTrial>()).sorted { $0.index < $1.index }
        #expect(trials.map(\.index) == [0, 1, 2] && trials.allSatisfy { $0.set != nil && $0.cueAtMs > 0 })
        #expect(zip(trials, trials.dropFirst()).allSatisfy { $0.cueAtMs < $1.cueAtMs })
    }

    /// Apple Health gets the whole workout's energy, the part before the app was closed too.
    @Test func appleHealthGetsTheWholeWorkout() async throws {
        let phone = try Phone()
        defer { phone.discard() }
        _ = try await inTheSecondSet(phone, health: RecordingHealthStore())
        let health = RecordingHealthStore()
        let run = try reopened(phone, minutes: 2, health: health)
        defer { run.model.close() }
        #expect(health.calls.isEmpty)
        await run.model.startRestored()
        run.model.act(.resume)
        run.until { run.model.state.isTerminal }
        #expect(health.calls.first == "begin martialArts" && health.calls.last == "finish")
        let kcal = try #require(run.model.sessionKcal)
        #expect(kcal > 0 && abs(health.energy.reduce(0, +) - kcal) < 0.01)
    }

    @Test func anotherTemplateVersionIsNotOffered() async throws {
        let phone = try Phone()
        defer { phone.discard() }
        let run = try await started(phone, workout: slips())
        defer { run.model.close() }
        var saved = try #require(phone.store.load())
        #expect(saved.packs(from: try packs()) != nil)
        saved.exerciseVersions["slip_left"] = 999
        #expect(saved.packs(from: try packs()) == nil)
    }

    @Test func deletingEverythingDeletesTheFile() async throws {
        let phone = try Phone()
        defer { phone.discard() }
        let run = try await started(phone, workout: slips())
        defer { run.model.close() }
        #expect(phone.hasFile)
        let photos = PhotoDiary(dir: phone.store.url.deletingLastPathComponent().appendingPathComponent("Photos"))
        try DataPortability.deleteAll(phone.container.mainContext, photos: photos, checkpoints: phone.store)
        #expect(!phone.hasFile)
    }
}
