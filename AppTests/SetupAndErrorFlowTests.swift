import Foundation
import SoloCapture
import SoloEngine
import SoloHealth
import SwiftData
import SwiftUI
import Testing
@testable import GymSpotSolo

/// PR-03: the phone's tilt in S1, R1's neutral circle, E3, E5 and Y1's Apple Health line (specs/12, AC-12.17–AC-12.19).
@MainActor @Suite(.serialized) struct SetupAndErrorFlowTests {
    final class FakeTilt: TiltSource {
        var onTilt: (@MainActor (Double) -> Void)?
        private(set) var running = false
        func start(_ onTilt: @escaping @MainActor (Double) -> Void) { self.onTilt = onTilt; running = true }
        func stop() { running = false }
    }

    @MainActor struct Run {
        let model: TrainingModel
        let source: SequenceFrameSource
        let clock: ManualClock
        let store: ModelContainer
        let recorder: SessionRecorder

        /// - Parameter fps: the frames a second the phone processes.
        init(_ workout: Workout? = nil, sequence: LandmarkSequence? = nil, tilt: TiltSource? = nil, speedCheck: FrameRateCheck? = nil,
             health: HealthStore? = nil) throws {
            let pack = try #require(ExerciseCatalog.pack("slip_left"))
            clock = ManualClock(startMs: 9_000_000)
            source = SequenceFrameSource(sequence: try sequence ?? FakeCameraTests.slips(), clock: clock)
            store = try SoloStore.container(inMemory: true)
            recorder = SessionRecorder(context: store.mainContext, info: RecordContext(
                workoutVersion: nil, sport: "muay_thai", stance: "orthodox", appVersion: "t", blockKind: { _ in "technique" }, catalog: { _ in nil }))
            let slips = Workout(id: "w", name: LocalizedText(tr: "Kaçış", en: "Slips"), estimatedMinutes: 1,
                                blocks: [.technique(exerciseId: "slip_left", sets: 1, reps: 3, restSec: 0, mode: .lenient)])
            model = TrainingModel(workout: workout ?? slips, packs: ["slip_left": pack], recorder: recorder, source: source, clock: clock,
                                  settings: TrainingSettings(weightKg: 70), health: health, tilt: tilt, speedCheck: speedCheck)
        }

        func until(_ done: () -> Bool, maxMs: Double = 60_000) {
            var elapsed = 0.0
            while !done(), elapsed < maxMs {
                clock.advance(byMs: 1000 / source.sequence.fps)
                elapsed += 1000 / source.sequence.fps
                source.pump()
                model.tick()
            }
        }
    }

    // MARK: S1 tilt

    @Test func theTiltIsFromTheNearestEdge() throws {
        func deg(_ x: Double, _ y: Double, _ z: Double) throws -> Double { try #require(Tilt.deviation(x: x, y: y, z: z)) }
        let a = 12 * Double.pi / 180
        #expect(try deg(0, -1, 0) < 1e-6 && deg(1, 0, 0) < 1e-6 && deg(-1, 0, 0) < 1e-6)  // upright, and on either side
        #expect(try abs(deg(sin(a), -cos(a), 0) - 12) < 1e-6)  // leaning sideways
        #expect(try abs(deg(0, -cos(a), -sin(a)) - 12) < 1e-6)  // leaning back
        #expect(try abs(deg(cos(a), 0, -sin(a)) - 12) < 1e-6)  // leaning back in landscape
        #expect(try abs(deg(0, 0, -1) - 90) < 1e-6)  // flat on the table
        #expect(Tilt.deviation(x: 0, y: 0, z: 0) == nil)
    }

    @Test func aTiltedPhoneHoldsTheSetup() async throws {
        let tilt = FakeTilt()
        let run = try Run(tilt: tilt)
        defer { run.model.close() }
        #expect(!tilt.running)
        await run.model.confirmSpace()
        tilt.onTilt?(10.5)
        run.until({ run.model.state != .setup }, maxMs: 10_000)
        #expect(run.model.state == .setup && run.model.hints.first == .phoneUpright)
        let text = try await ScreenTextTests.shownText(TrainingView(run.model), language: "tr", name: "s1-tilt")
        #expect(ScreenTextTests.reads(text, "Telefonu dik koy"), "\(text)")
        tilt.onTilt?(9.5)
        run.until({ run.model.state != .setup }, maxMs: 10_000)
        #expect(run.model.state == .ready)
        run.model.close()
        #expect(!tilt.running)
    }

    // MARK: R1

    @Test func theNeutralCircleIsR1Only() async throws {
        let reflex = Workout(id: "r", name: LocalizedText(tr: "r", en: "r"), estimatedMinutes: 2,
                             blocks: [.reflex(catalogId: "muay_thai", level: .fixed(1), cues: 2, restSec: 0, sets: 1)])
        let run = try Run(reflex, sequence: try ReflexFlowTests.still())
        defer { run.model.close() }
        await run.model.confirmSpace()
        run.until({ run.model.state == .ready })
        run.until({ false }, maxMs: 200)
        #expect(run.model.readyCircle != nil && run.model.guide == nil)
        _ = try await ScreenTextTests.shownText(TrainingView(run.model), language: "tr", name: "r1-circle")
        run.model.act(.start)
        run.until({ run.model.reflex != nil })
        var preparing = 0, later = 0
        run.until({
            if run.model.state == .active, let phase = run.model.reflex?.phase {
                if phase == .preparing { preparing += run.model.readyCircle != nil ? 1 : 0 } else { later += run.model.readyCircle != nil ? 1 : 0 }
                #expect(run.model.guide == nil)  // AC-12.7
            }
            return run.model.state.isTerminal
        })
        #expect(run.model.state == .sessionDone && preparing > 0 && later == 0)
        // a technique set has its target guide instead
        let slips = try Run()
        defer { slips.model.close() }
        await slips.model.confirmSpace()
        slips.until({ slips.model.state == .ready && slips.model.guide != nil })
        #expect(slips.model.guide != nil && slips.model.readyCircle == nil)
    }

    // MARK: E3

    /// The sequence has 15 frames a second, under the limit of 24.
    @Test func aSlowPhoneIsToldSo() async throws {
        let tilt = FakeTilt()
        let run = try Run(tilt: tilt, speedCheck: FrameRateCheck())
        defer { run.model.close() }
        await run.model.confirmSpace()
        tilt.onTilt?(45)  // stays in S1
        run.until({ run.model.screen != .live }, maxMs: 10_000)
        #expect(run.model.screen == .deviceTooSlow && run.model.state == .aborted && !tilt.running)
        #expect(try run.store.mainContext.fetch(FetchDescriptor<StoredSession>()).map(\.status) == ["aborted"])
        for (language, words) in [("tr", "yeterince hızlı değil"), ("en", "not fast enough")] {
            let text = try await ScreenTextTests.shownText(TrainingView(run.model), language: language, name: "e3")
            #expect(ScreenTextTests.reads(text, words), "\(text)")
        }
    }

    @Test func aSetIsNotCutForASlowPhone() async throws {
        let two = Workout(id: "w", name: LocalizedText(tr: "w", en: "w"), estimatedMinutes: 1,
                          blocks: [.technique(exerciseId: "slip_left", sets: 2, reps: 3, restSec: 30, mode: .lenient)])
        let run = try Run(two, speedCheck: FrameRateCheck())
        defer { run.model.close() }
        await run.model.confirmSpace()
        run.until({ run.model.state == .ready })
        run.model.act(.start)
        run.until({ run.model.screen != .live })
        // the verdict came within the set; it is shown in the rest, with the set kept
        #expect(run.model.screen == .deviceTooSlow)
        #expect(run.model.records.contains { if case .set(_, _, _, let v, let f, _, _, _, _) = $0 { v + f == 3 } else { false } })
    }

    @Test func slowedForHeatIsNotASlowPhone() async throws {
        let tilt = FakeTilt()
        let run = try Run(tilt: tilt, speedCheck: FrameRateCheck())
        defer { run.model.close() }
        await run.model.confirmSpace()
        tilt.onTilt?(45)
        run.model.thermalChanged(.serious)
        run.until({ run.model.screen != .live }, maxMs: 10_000)
        #expect(run.model.screen == .live)
    }

    // MARK: E5

    struct Full: Error {}

    @Test func aFullPhoneDoesNotStopTheWorkout() async throws {
        let run = try Run()
        defer { run.model.close() }
        await run.model.confirmSpace()
        run.until({ run.model.state == .ready })
        run.recorder.save = { _ in throw Full() }
        run.model.act(.start)
        run.until({ run.model.saveWarningUntil != nil })
        #expect(run.model.state == .active && run.model.notSaved)
        let until = try #require(run.model.saveWarningUntil)
        #expect(until > run.clock.nowMs)
        let text = try await ScreenTextTests.shownText(TrainingView(run.model), language: "tr", name: "e5")
        #expect(ScreenTextTests.reads(text, "Antrenman kaydedilemedi"), "\(text)")
        run.until({ run.model.state.isTerminal })
        #expect(run.model.state == .sessionDone && run.model.saveWarningUntil == until)  // said once
        for (language, words) in [("tr", "telefonunda yer aç"), ("en", "Free up space")] {
            let end = try await ScreenTextTests.shownText(TrainingView(run.model), language: language, name: "e5-y1")
            #expect(ScreenTextTests.reads(end, words), "\(end)")
        }
    }

    @Test func roomAgainSavesWhatWaited() async throws {
        let run = try Run()
        defer { run.model.close() }
        await run.model.confirmSpace()
        run.until({ run.model.state == .ready })
        run.recorder.save = { _ in throw Full() }
        run.model.act(.start)
        run.until({ run.model.counted >= 2 })
        #expect(run.model.notSaved)
        run.recorder.save = { try $0.save() }
        run.until({ run.model.state.isTerminal })
        #expect(run.model.state == .sessionDone && !run.model.notSaved)
        let other = ModelContext(run.store)  // what reached the store
        #expect(try other.fetch(FetchDescriptor<StoredSet>()).map { $0.validReps + $0.faultyReps } == [3])
        #expect(try other.fetch(FetchDescriptor<StoredSession>()).map(\.status) == ["done"])
    }

    // MARK: Y1

    @Test(arguments: ["tr", "en"]) func theSummarySaysWhenHealthHasTheWorkout(_ language: String) async throws {
        let words = language == "tr" ? "Sağlık'a kaydedildi" : "Saved to Apple Health"
        for health in [RecordingHealthStore(), nil] {
            let run = try Run(health: health)
            defer { run.model.close() }
            await run.model.confirmSpace()
            run.until({ run.model.state == .ready })
            run.model.act(.start)
            run.until({ run.model.state.isTerminal })
            for _ in 0..<50 where health != nil && !run.model.savedToHealth { try await Task.sleep(for: .milliseconds(10)) }
            #expect(run.model.savedToHealth == (health != nil))
            let text = try await ScreenTextTests.shownText(TrainingView(run.model), language: language, name: "y1-health-\(health != nil)")
            #expect(ScreenTextTests.reads(text, words) == (health != nil), "\(text)")
        }
    }

    // MARK: Texts (AC-12.5, AC-12.12)

    @Test func theTextsAreTranslatedAndReadable() throws {
        for lang in ["tr", "en"] {
            let strings = try StringCatalogTests.compiledStrings(table: "Localizable", language: lang)
            for k in ["device.too_slow", "store.not_saved", "training.finished.health", "setup.hint.phone_upright"] {
                #expect(!(strings[k] ?? "").isEmpty, "\(lang) \(k)")
            }
        }
        // the training screens are always dark, on black
        #expect(HomeLayoutTests.contrast(Theme.onWarning, Theme.warning, .dark) >= 4.5)
        #expect(HomeLayoutTests.contrast(Theme.warningText, .black, .dark) >= 4.5)
    }
}
