import Foundation

/// HealthKit workout session and energy samples (specs/08 "HealthKit'e yazma"; T6.2).
public enum SoloHealth {
    public static let moduleName = "SoloHealth"
}

/// The workout activity types the app writes (specs/08 table); raw values name `HKWorkoutActivityType` cases.
public enum HealthActivity: String, Sendable, Equatable {
    case martialArts, kickboxing, boxing, functionalStrengthTraining, mixedCardio, preparationAndRecovery, flexibility

    /// A block's type: technique, reflex and round by the sport pack; conditioning; warm-up; cool-down and mobility.
    public init(blockKind: String, sport: String) {
        switch blockKind {
        case "technique", "reflex", "round":
            self = sport == "kickboxing" ? .kickboxing : sport == "boxing" ? .boxing : .martialArts
        case "conditioning": self = .functionalStrengthTraining
        case "warmup": self = .preparationAndRecovery
        default: self = .flexibility
        }
    }

    /// The workout's own type, fixed when it starts (specs/08): the type the plan spends most time on, the earlier one
    /// on a tie. Summed by type, since a circuit is opened into many short blocks.
    public static func main(_ plan: [(blockKind: String, seconds: Int)], sport: String) -> HealthActivity {
        var order: [HealthActivity] = [], total: [HealthActivity: Int] = [:]
        for b in plan {
            let type = HealthActivity(blockKind: b.blockKind, sport: sport)
            if total[type] == nil { order.append(type) }
            total[type, default: 0] += b.seconds
        }
        var best = HealthActivity(blockKind: "technique", sport: sport), longest = 0
        for type in order where total[type]! > longest { (best, longest) = (type, total[type]!) }
        return best
    }
}

/// What the app needs from HealthKit; the live store wraps `HKWorkoutSession` and `HKLiveWorkoutBuilder`.
public protocol HealthStore: AnyObject, Sendable {
    /// Starts the workout; its type cannot change later.
    func begin(at: Date, activity: HealthActivity)
    func addActivity(_ type: HealthActivity, start: Date, end: Date)
    /// Net active kcal for a block (`activeEnergyBurned`), attached to the workout.
    func addEnergy(kcal: Double, start: Date, end: Date)
    func pause(at: Date)
    func resume(at: Date)
    /// Ends and saves the workout; `saved` gets its UUID, nil if it could not be saved.
    func finish(at: Date, saved: @escaping @Sendable (UUID?) -> Void)
    func discard()
    /// Deletes workouts this app wrote, with their samples; one that is no longer there is not an error.
    func deleteWorkouts(uuids: [UUID]) async throws
}

extension HealthStore {
    public func deleteWorkout(uuid: UUID) async throws { try await deleteWorkouts(uuids: [uuid]) }
}

/// One session as one HealthKit workout (specs/08 "Yaşam döngüsü"): an activity and an energy sample per
/// block; an aborted session under 3 active minutes is discarded.
public final class HealthWorkout {
    private let store: HealthStore
    private let sport: String
    private let mainActivity: HealthActivity
    private var started = false

    /// - Parameter plan: the blocks with their estimated durations, for the workout's type.
    public init(store: HealthStore, sport: String, plan: [(blockKind: String, seconds: Int)]) {
        self.store = store
        self.sport = sport
        mainActivity = .main(plan, sport: sport)
    }

    /// When the first block starts (setup time is not part of the workout).
    public func begin(at t: Date) {
        guard !started else { return }
        started = true
        store.begin(at: t, activity: mainActivity)
    }

    /// A finished block; `kcal` nil without a weight (AC-8.2: no energy sample).
    public func block(_ kind: String, start: Date, end: Date, kcal: Double?) {
        guard started, end > start else { return }
        store.addActivity(HealthActivity(blockKind: kind, sport: sport), start: start, end: end)
        if let kcal, kcal > 0 { store.addEnergy(kcal: kcal, start: start, end: end) }
    }

    public func pause(at t: Date) { if started { store.pause(at: t) } }
    public func resume(at t: Date) { if started { store.resume(at: t) } }

    /// Returns whether the workout is written (AC-8.5); `saved` then gets its UUID, nil if saving failed.
    @discardableResult
    public func finish(at t: Date, aborted: Bool, activeMs: Int, saved: @escaping @Sendable (UUID?) -> Void = { _ in }) -> Bool {
        guard started else { return false }
        if aborted, activeMs < 180_000 {
            store.discard()
            return false
        }
        store.finish(at: t, saved: saved)
        return true
    }
}
