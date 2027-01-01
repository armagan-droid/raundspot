import Foundation
import Testing
@testable import SoloHealth

/// A fake HealthKit store that records the calls (specs/08 tests).
final class FakeStore: HealthStore, @unchecked Sendable {
    var calls: [String] = []
    var energy: [(kcal: Double, start: Date, end: Date)] = []
    var deleted: [UUID] = []
    let uuid = UUID()
    func begin(at: Date, activity: HealthActivity) { calls.append("begin \(activity.rawValue)") }
    func addActivity(_ type: HealthActivity, start: Date, end: Date) { calls.append("activity \(type.rawValue)") }
    func addEnergy(kcal: Double, start: Date, end: Date) { energy.append((kcal, start, end)); calls.append("energy") }
    func pause(at: Date) { calls.append("pause") }
    func resume(at: Date) { calls.append("resume") }
    func finish(at: Date, saved: @escaping @Sendable (UUID?) -> Void) { calls.append("finish"); saved(uuid) }
    func discard() { calls.append("discard") }
    func deleteWorkouts(uuids: [UUID]) async throws { deleted += uuids }
}

@Suite("SoloHealth (specs/08)") struct HealthWorkoutTests {
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)
    func at(_ min: Double) -> Date { t0.addingTimeInterval(min * 60) }

    @Test func blockKindsMapToActivityTypes() {
        #expect(HealthActivity(blockKind: "technique", sport: "muay_thai") == .martialArts)
        #expect(HealthActivity(blockKind: "reflex", sport: "muay_thai") == .martialArts)
        #expect(HealthActivity(blockKind: "round", sport: "kickboxing") == .kickboxing)
        #expect(HealthActivity(blockKind: "technique", sport: "boxing") == .boxing)
        #expect(HealthActivity(blockKind: "conditioning", sport: "muay_thai") == .functionalStrengthTraining)
        #expect(HealthActivity(blockKind: "warmup", sport: "muay_thai") == .preparationAndRecovery)
        #expect(HealthActivity(blockKind: "guided", sport: "muay_thai") == .flexibility)
    }

    /// One workout, one activity per block, an energy sample per block.
    @Test func aMixedSessionIsOneWorkout() {
        let store = FakeStore()
        let w = HealthWorkout(store: store, sport: "muay_thai", plan: [("technique", 600)])
        w.begin(at: at(0))
        w.block("warmup", start: at(0), end: at(3), kcal: 8)
        w.block("technique", start: at(3), end: at(13), kcal: 40)
        w.block("conditioning", start: at(13), end: at(18), kcal: 30)
        let saved = w.finish(at: at(18), aborted: false, activeMs: 18 * 60_000)
        #expect(saved)
        #expect(store.calls == ["begin martialArts", "activity preparationAndRecovery", "energy", "activity martialArts", "energy",
                                "activity functionalStrengthTraining", "energy", "finish"])
        #expect(store.energy.map(\.kcal) == [8, 40, 30])
    }

    /// AC-8.2: no weight → no energy sample, the workout is still written.
    @Test func noWeightNoEnergy() {
        let store = FakeStore()
        let w = HealthWorkout(store: store, sport: "muay_thai", plan: [("technique", 600)])
        w.begin(at: at(0))
        w.block("technique", start: at(0), end: at(10), kcal: nil)
        #expect(w.finish(at: at(10), aborted: false, activeMs: 600_000))
        #expect(store.energy.isEmpty && store.calls.last == "finish")
    }

    /// AC-8.5: an aborted session under 3 active minutes is discarded; from 3 minutes it is written.
    @Test func shortAbortedSessionsAreDiscarded() {
        let a = FakeStore(), wa = HealthWorkout(store: a, sport: "muay_thai", plan: [("technique", 600)])
        wa.begin(at: at(0))
        wa.block("technique", start: at(0), end: at(2), kcal: 5)
        #expect(!wa.finish(at: at(2), aborted: true, activeMs: 179_999))
        #expect(a.calls.last == "discard")
        let b = FakeStore(), wb = HealthWorkout(store: b, sport: "muay_thai", plan: [("technique", 600)])
        wb.begin(at: at(0))
        wb.block("technique", start: at(0), end: at(4), kcal: 5)
        #expect(wb.finish(at: at(4), aborted: true, activeMs: 180_000))
        #expect(b.calls.last == "finish")
    }

    @Test func pausesReachTheStore() {
        let s = FakeStore(), w = HealthWorkout(store: s, sport: "muay_thai", plan: [("technique", 600)])
        w.begin(at: at(0))
        w.pause(at: at(1))
        w.resume(at: at(2))
        #expect(s.calls == ["begin martialArts", "pause", "resume"])
    }

    /// AC-8.13: the type is fixed at the start, from the plan: most time by type, the earlier one on a tie.
    @Test func theWorkoutsTypeComesFromThePlan() {
        typealias A = HealthActivity
        #expect(A.main([("warmup", 180), ("technique", 600), ("conditioning", 300)], sport: "boxing") == .boxing)
        // a circuit's short blocks count together
        #expect(A.main([("warmup", 180)] + Array(repeating: ("conditioning", 40), count: 12), sport: "muay_thai") == .functionalStrengthTraining)
        #expect(A.main([("conditioning", 300), ("reflex", 300)], sport: "muay_thai") == .functionalStrengthTraining)
        #expect(A.main([], sport: "kickboxing") == .kickboxing)
        let s = FakeStore(), w = HealthWorkout(store: s, sport: "muay_thai", plan: [("technique", 60), ("conditioning", 300)])
        w.begin(at: at(0))
        #expect(s.calls == ["begin functionalStrengthTraining"])
    }

    /// AC-8.12: the written workout's UUID comes back; a discarded one has none.
    @Test func theSavedWorkoutsUUIDComesBack() {
        final class Box: @unchecked Sendable { var ids: [UUID?] = [] }
        let box = Box(), s = FakeStore()
        for (aborted, ms) in [(false, 60_000), (true, 60_000)] {
            let w = HealthWorkout(store: s, sport: "muay_thai", plan: [])
            w.begin(at: at(0))
            w.finish(at: at(1), aborted: aborted, activeMs: ms) { box.ids.append($0) }
        }
        #expect(box.ids == [s.uuid])
    }

    @Test func oneWorkoutIsDeletedByItsUUID() async throws {
        let s = FakeStore(), id = UUID()
        try await s.deleteWorkout(uuid: id)
        #expect(s.deleted == [id])
    }
}
