#if canImport(HealthKit) && os(iOS)
import HealthKit

/// HealthKit on iPhone (specs/08): an `HKWorkoutSession` with its live builder. The builder's own energy
/// collection is off (the app writes one net sample per block, no double count; open question 3 of specs/08).
/// Its behaviour is checked on a device (AC-8.4).
public final class LiveHealthStore: HealthStore, @unchecked Sendable {
    private let store = HKHealthStore()
    private var session: HKWorkoutSession?
    private var builder: HKLiveWorkoutBuilder?

    public init() {}

    public static var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    /// Workouts can be written (the user allowed it); without it the app runs as before (specs/08 "İzinler").
    public static var canWriteWorkouts: Bool {
        isAvailable && HKHealthStore().authorizationStatus(for: HKObjectType.workoutType()) == .sharingAuthorized
    }

    /// Body mass and heart rate only; date of birth and sex come back with the heart-rate estimate in v1.1 (specs/08 "İzinler").
    public static var readTypes: Set<HKObjectType> { [HKQuantityType(.bodyMass), HKQuantityType(.heartRate)] }

    /// Write: workouts, active energy, heart rate. Read: `readTypes`.
    public func requestAuthorization() async -> Bool {
        let write: Set<HKSampleType> = [HKObjectType.workoutType(), HKQuantityType(.activeEnergyBurned), HKQuantityType(.heartRate)]
        return (try? await store.requestAuthorization(toShare: write, read: Self.readTypes)) != nil
    }

    /// Only the weight, for O5's "Sağlık'tan al" (specs/12).
    public func requestWeightAuthorization() async {
        try? await store.requestAuthorization(toShare: [], read: [HKQuantityType(.bodyMass)])
    }

    /// The latest body mass and its date (specs/08 "Kilo"); read each time, never stored by the app.
    public func latestBodyMass() async -> (kg: Double, date: Date)? {
        await withCheckedContinuation { c in
            let q = HKSampleQuery(sampleType: HKQuantityType(.bodyMass), predicate: nil, limit: 1,
                                  sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)]) { _, samples, _ in
                guard let s = samples?.first as? HKQuantitySample else { return c.resume(returning: nil) }
                c.resume(returning: (s.quantity.doubleValue(for: .gramUnit(with: .kilo)), s.endDate))
            }
            store.execute(q)
        }
    }

    private static func configuration(_ type: HealthActivity) -> HKWorkoutConfiguration {
        let c = HKWorkoutConfiguration()
        c.activityType = switch type {
        case .martialArts: .martialArts
        case .kickboxing: .kickboxing
        case .boxing: .boxing
        case .functionalStrengthTraining: .functionalStrengthTraining
        case .mixedCardio: .mixedCardio
        case .preparationAndRecovery: .preparationAndRecovery
        case .flexibility: .flexibility
        }
        c.locationType = .indoor
        return c
    }

    public func begin(at t: Date, activity: HealthActivity) {
        let config = Self.configuration(activity)
        guard let s = try? HKWorkoutSession(healthStore: store, configuration: config) else { return }
        let b = s.associatedWorkoutBuilder()
        let source = HKLiveWorkoutDataSource(healthStore: store, workoutConfiguration: config)
        source.disableCollection(for: HKQuantityType(.activeEnergyBurned))
        b.dataSource = source
        session = s
        builder = b
        s.startActivity(with: t)
        b.beginCollection(withStart: t) { _, _ in }
        b.addMetadata([HKMetadataKeyIndoorWorkout: true]) { _, _ in }
    }

    public func addActivity(_ type: HealthActivity, start: Date, end: Date) {
        let a = HKWorkoutActivity(workoutConfiguration: Self.configuration(type), start: start, end: end, metadata: nil)
        builder?.addWorkoutActivity(a) { _, _ in }
    }

    public func addEnergy(kcal: Double, start: Date, end: Date) {
        let sample = HKQuantitySample(type: HKQuantityType(.activeEnergyBurned), quantity: HKQuantity(unit: .kilocalorie(), doubleValue: kcal),
                                      start: start, end: end)
        builder?.add([sample]) { _, _ in }
    }

    public func pause(at t: Date) { session?.pause() }
    public func resume(at t: Date) { session?.resume() }

    public func finish(at t: Date, saved: @escaping @Sendable (UUID?) -> Void) {
        guard let session, let builder else { return saved(nil) }
        session.end()
        builder.endCollection(withEnd: t) { _, _ in
            builder.finishWorkout { workout, _ in saved(workout?.uuid) }
        }
        self.session = nil
        self.builder = nil
    }

    /// The workouts and the energy and heart rate this app wrote with them, in one delete; an app can always read its own samples.
    public func deleteWorkouts(uuids: [UUID]) async throws {
        guard !uuids.isEmpty else { return }
        let own = HKQuery.predicateForObjects(from: HKSource.default())
        let ids = HKQuery.predicateForObjects(with: Set(uuids))
        let workouts = try await HKSampleQueryDescriptor(
            predicates: [.workout(NSCompoundPredicate(andPredicateWithSubpredicates: [own, ids]))], sortDescriptors: []).result(for: store)
        var objects: [HKObject] = workouts
        for w in workouts {
            let attached = NSCompoundPredicate(andPredicateWithSubpredicates: [own, HKQuery.predicateForObjects(from: w)])
            objects += try await HKSampleQueryDescriptor(
                predicates: [.quantitySample(type: HKQuantityType(.activeEnergyBurned), predicate: attached),
                             .quantitySample(type: HKQuantityType(.heartRate), predicate: attached)],
                sortDescriptors: []).result(for: store)
        }
        if !objects.isEmpty { try await store.delete(objects) }
    }

    public func discard() {
        session?.end()
        builder?.discardWorkout()
        session = nil
        builder = nil
    }
}
#endif
