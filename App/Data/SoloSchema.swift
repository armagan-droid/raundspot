import Foundation
import SoloEngine
import SwiftData

// Local data model (specs/11 Bölüm 1). Ids are UUIDs, times UTC `Date`,
// durations integer ms. Enumerations are stored as their raw strings so that a
// renamed Swift case never silently changes stored data. Engine records
// (Attempt, ReflexTrial) are written once and never change (AC-11.2): their
// properties are read-only outside this file and the only way in is
// `SessionRecorder`.
//
// Every schema change adds a new `VersionedSchema`, a stage in
// `SoloMigrationPlan` and a migration test (AC-11.1). v1.0 entities
// (RoundSummary, WeekPlan, EntitlementCache) come with their own schema
// version; V3 added CustomWorkout and PostureAssessment, V4 the profile's figure,
// V5 the equipment and MoveLoad.

enum SoloSchemaV1: VersionedSchema {
    static let versionIdentifier = Schema.Version(1, 0, 0)

    static var models: [any PersistentModel.Type] {
        [Profile.self, Session.self, SessionBlock.self, SetRecord.self, Attempt.self, ReflexTrial.self]
    }

    /// The single profile (onboarding, settings).
    @Model final class Profile {
        @Attribute(.unique) var id: UUID
        var createdAt: Date
        var language: String          // tr | en | system
        var stance: String            // orthodox | southpaw
        var level: String             // beginner | intermediate | advanced
        var goal: String              // defense | conditioning | balanced
        /// Entered by hand only; HealthKit weight is not stored (specs/08).
        var weightKg: Double?
        var heightCm: Double?
        var adultConfirmedAt: Date?
        var disclaimerShownVersion: Int?
        var healthScreeningShownAt: Date?
        var camera: String            // front | back
        var faultCueVoice: Bool
        var resultTones: Bool
        var techniqueTempo: String    // slow | normal
        var reflexLevel: Int
        var sportPack: String

        init(id: UUID = UUID(), createdAt: Date) {
            self.id = id
            self.createdAt = createdAt
            language = "system"
            stance = "orthodox"
            level = "beginner"
            goal = "balanced"
            camera = "front"
            faultCueVoice = true
            resultTones = true
            techniqueTempo = "slow"  // specs/05: slow by default
            reflexLevel = 1
            sportPack = "muay_thai"
        }
    }

    @Model final class Session {
        @Attribute(.unique) private(set) var id: UUID
        private(set) var workoutId: String
        /// Ready-made workout files carry no version yet (specs/11, specs/06).
        private(set) var workoutVersion: Int?
        private(set) var sport: String
        private(set) var startedAt: Date
        fileprivate(set) var endedAt: Date?
        fileprivate(set) var status: String       // active | paused | done | aborted
        fileprivate(set) var warmupSkipped: Bool
        fileprivate(set) var activeMs: Int
        var energyKcal: Double?
        var energyMethod: String?                 // met | heart_rate
        var healthKitWorkoutUUID: UUID?
        private(set) var stance: String
        private(set) var appVersion: String
        /// Empty: no degraded operation (specs/02).
        fileprivate(set) var degradations: [String]
        @Relationship(deleteRule: .cascade, inverse: \SessionBlock.session) private(set) var blocks: [SessionBlock] = []

        fileprivate init(id: UUID, workoutId: String, workoutVersion: Int?, sport: String, startedAt: Date, stance: String,
                         appVersion: String) {
            self.id = id
            self.workoutId = workoutId
            self.workoutVersion = workoutVersion
            self.sport = sport
            self.startedAt = startedAt
            status = "active"
            warmupSkipped = false
            activeMs = 0
            self.stance = stance
            self.appVersion = appVersion
            degradations = []
        }
    }

    @Model final class SessionBlock {
        @Attribute(.unique) private(set) var id: UUID
        fileprivate(set) var session: Session?
        private(set) var position: Int
        private(set) var kind: String             // warmup | technique | reflex | conditioning | round | guided
        private(set) var exerciseId: String?
        private(set) var exerciseVersion: Int?
        private(set) var catalogId: String?
        private(set) var catalogVersion: Int?
        private(set) var level: Int?
        private(set) var status: String           // done | skipped | partial
        @Relationship(deleteRule: .cascade, inverse: \SetRecord.block) private(set) var sets: [SetRecord] = []

        fileprivate init(id: UUID, position: Int, kind: String, exerciseId: String?, exerciseVersion: Int?, catalogId: String?,
                         catalogVersion: Int?, level: Int?, status: String) {
            self.id = id
            self.position = position
            self.kind = kind
            self.exerciseId = exerciseId
            self.exerciseVersion = exerciseVersion
            self.catalogId = catalogId
            self.catalogVersion = catalogVersion
            self.level = level
            self.status = status
        }
    }

    @Model final class SetRecord {
        @Attribute(.unique) private(set) var id: UUID
        fileprivate(set) var block: SessionBlock?
        private(set) var setIndex: Int
        private(set) var startedAt: Date
        private(set) var endedAt: Date
        private(set) var plannedReps: Int?
        private(set) var validReps: Int
        private(set) var faultyReps: Int
        private(set) var incompleteReps: Int
        private(set) var view: String             // front | side | ambiguous
        private(set) var belowTarget: Bool
        @Relationship(deleteRule: .cascade, inverse: \Attempt.set) private(set) var attempts: [Attempt] = []
        @Relationship(deleteRule: .cascade, inverse: \ReflexTrial.set) private(set) var trials: [ReflexTrial] = []

        fileprivate init(id: UUID, setIndex: Int, startedAt: Date, endedAt: Date, plannedReps: Int?, validReps: Int,
                         faultyReps: Int, incompleteReps: Int, view: String, belowTarget: Bool) {
            self.id = id
            self.setIndex = setIndex
            self.startedAt = startedAt
            self.endedAt = endedAt
            self.plannedReps = plannedReps
            self.validReps = validReps
            self.faultyReps = faultyReps
            self.incompleteReps = incompleteReps
            self.view = view
            self.belowTarget = belowTarget
        }
    }

    /// A technique or conditioning repetition.
    @Model final class Attempt {
        @Attribute(.unique) private(set) var id: UUID
        fileprivate(set) var set: SetRecord?
        private(set) var index: Int
        private(set) var outcome: String          // valid | faulty | incomplete
        private(set) var durationMs: Int
        private(set) var faults: [String]

        fileprivate init(id: UUID, index: Int, outcome: String, durationMs: Int, faults: [String]) {
            self.id = id
            self.index = index
            self.outcome = outcome
            self.durationMs = durationMs
            self.faults = faults
        }
    }

    /// A reflex or round trial (written by the reflex loop, Phase 4).
    @Model final class ReflexTrial {
        @Attribute(.unique) private(set) var id: UUID
        fileprivate(set) var set: SetRecord?
        private(set) var index: Int
        private(set) var comboId: String?
        private(set) var comboIndex: Int?
        private(set) var strikeId: String
        private(set) var isFeint: Bool
        /// From the session start.
        private(set) var cueAtMs: Int
        private(set) var result: String           // correct | correct_faulty | wrong | partial | missed | early | feint_ok | feint_bitten
        private(set) var responseExerciseId: String?
        private(set) var preferred: Bool?
        private(set) var reactionMs: Int?
        private(set) var rtApproximate: Bool
        private(set) var faults: [String]

        fileprivate init(id: UUID, index: Int, comboId: String?, comboIndex: Int?, strikeId: String, isFeint: Bool, cueAtMs: Int,
                         result: String, responseExerciseId: String?, preferred: Bool?, reactionMs: Int?, rtApproximate: Bool,
                         faults: [String]) {
            self.id = id
            self.index = index
            self.comboId = comboId
            self.comboIndex = comboIndex
            self.strikeId = strikeId
            self.isFeint = isFeint
            self.cueAtMs = cueAtMs
            self.result = result
            self.responseExerciseId = responseExerciseId
            self.preferred = preferred
            self.reactionMs = reactionMs
            self.rtApproximate = rtApproximate
            self.faults = faults
        }
    }
}

/// v1.0 (2026-12-05): the cue channel (specs/05 "İşaret kanalı") on the profile and on every trial; a lightweight
/// migration from V1, whose trials were all `voice_screen`.
enum SoloSchemaV2: VersionedSchema {
    static let versionIdentifier = Schema.Version(2, 0, 0)

    static var models: [any PersistentModel.Type] {
        [Profile.self, Session.self, SessionBlock.self, SetRecord.self, Attempt.self, ReflexTrial.self]
    }

    /// The single profile (onboarding, settings).
    @Model final class Profile {
        @Attribute(.unique) var id: UUID
        var createdAt: Date
        var language: String          // tr | en | system
        var stance: String            // orthodox | southpaw
        var level: String             // beginner | intermediate | advanced
        var goal: String              // defense | conditioning | balanced
        /// Entered by hand only; HealthKit weight is not stored (specs/08).
        var weightKg: Double?
        var heightCm: Double?
        var adultConfirmedAt: Date?
        var disclaimerShownVersion: Int?
        var healthScreeningShownAt: Date?
        var camera: String            // front | back
        var faultCueVoice: Bool
        var resultTones: Bool
        var techniqueTempo: String    // slow | normal
        var cueChannel: String = CueChannel.voiceScreen.rawValue  // voice_screen | voice | screen
        var reflexLevel: Int
        var sportPack: String

        init(id: UUID = UUID(), createdAt: Date) {
            self.id = id
            self.createdAt = createdAt
            language = "system"
            stance = "orthodox"
            level = "beginner"
            goal = "balanced"
            camera = "front"
            faultCueVoice = true
            resultTones = true
            techniqueTempo = "slow"  // specs/05: slow by default
            reflexLevel = 1
            sportPack = "muay_thai"
        }
    }

    @Model final class Session {
        @Attribute(.unique) private(set) var id: UUID
        private(set) var workoutId: String
        /// Ready-made workout files carry no version yet (specs/11, specs/06).
        private(set) var workoutVersion: Int?
        private(set) var sport: String
        private(set) var startedAt: Date
        fileprivate(set) var endedAt: Date?
        fileprivate(set) var status: String       // active | paused | done | aborted
        fileprivate(set) var warmupSkipped: Bool
        fileprivate(set) var activeMs: Int
        var energyKcal: Double?
        var energyMethod: String?                 // met | heart_rate
        var healthKitWorkoutUUID: UUID?
        private(set) var stance: String
        private(set) var appVersion: String
        /// Empty: no degraded operation (specs/02).
        fileprivate(set) var degradations: [String]
        @Relationship(deleteRule: .cascade, inverse: \SessionBlock.session) private(set) var blocks: [SessionBlock] = []

        fileprivate init(id: UUID, workoutId: String, workoutVersion: Int?, sport: String, startedAt: Date, stance: String,
                         appVersion: String) {
            self.id = id
            self.workoutId = workoutId
            self.workoutVersion = workoutVersion
            self.sport = sport
            self.startedAt = startedAt
            status = "active"
            warmupSkipped = false
            activeMs = 0
            self.stance = stance
            self.appVersion = appVersion
            degradations = []
        }
    }

    @Model final class SessionBlock {
        @Attribute(.unique) private(set) var id: UUID
        fileprivate(set) var session: Session?
        private(set) var position: Int
        private(set) var kind: String             // warmup | technique | reflex | conditioning | round | guided
        private(set) var exerciseId: String?
        private(set) var exerciseVersion: Int?
        private(set) var catalogId: String?
        private(set) var catalogVersion: Int?
        private(set) var level: Int?
        private(set) var status: String           // done | skipped | partial
        @Relationship(deleteRule: .cascade, inverse: \SetRecord.block) private(set) var sets: [SetRecord] = []

        fileprivate init(id: UUID, position: Int, kind: String, exerciseId: String?, exerciseVersion: Int?, catalogId: String?,
                         catalogVersion: Int?, level: Int?, status: String) {
            self.id = id
            self.position = position
            self.kind = kind
            self.exerciseId = exerciseId
            self.exerciseVersion = exerciseVersion
            self.catalogId = catalogId
            self.catalogVersion = catalogVersion
            self.level = level
            self.status = status
        }
    }

    @Model final class SetRecord {
        @Attribute(.unique) private(set) var id: UUID
        fileprivate(set) var block: SessionBlock?
        private(set) var setIndex: Int
        private(set) var startedAt: Date
        private(set) var endedAt: Date
        private(set) var plannedReps: Int?
        private(set) var validReps: Int
        private(set) var faultyReps: Int
        private(set) var incompleteReps: Int
        private(set) var view: String             // front | side | ambiguous
        private(set) var belowTarget: Bool
        @Relationship(deleteRule: .cascade, inverse: \Attempt.set) private(set) var attempts: [Attempt] = []
        @Relationship(deleteRule: .cascade, inverse: \ReflexTrial.set) private(set) var trials: [ReflexTrial] = []

        fileprivate init(id: UUID, setIndex: Int, startedAt: Date, endedAt: Date, plannedReps: Int?, validReps: Int,
                         faultyReps: Int, incompleteReps: Int, view: String, belowTarget: Bool) {
            self.id = id
            self.setIndex = setIndex
            self.startedAt = startedAt
            self.endedAt = endedAt
            self.plannedReps = plannedReps
            self.validReps = validReps
            self.faultyReps = faultyReps
            self.incompleteReps = incompleteReps
            self.view = view
            self.belowTarget = belowTarget
        }
    }

    /// A technique or conditioning repetition.
    @Model final class Attempt {
        @Attribute(.unique) private(set) var id: UUID
        fileprivate(set) var set: SetRecord?
        private(set) var index: Int
        private(set) var outcome: String          // valid | faulty | incomplete
        private(set) var durationMs: Int
        private(set) var faults: [String]

        fileprivate init(id: UUID, index: Int, outcome: String, durationMs: Int, faults: [String]) {
            self.id = id
            self.index = index
            self.outcome = outcome
            self.durationMs = durationMs
            self.faults = faults
        }
    }

    /// A reflex or round trial (written by the reflex loop, Phase 4).
    @Model final class ReflexTrial {
        @Attribute(.unique) private(set) var id: UUID
        fileprivate(set) var set: SetRecord?
        private(set) var index: Int
        private(set) var comboId: String?
        private(set) var comboIndex: Int?
        private(set) var strikeId: String
        private(set) var isFeint: Bool
        /// From the session start.
        private(set) var cueAtMs: Int
        private(set) var result: String           // correct | correct_faulty | wrong | partial | missed | early | feint_ok | feint_bitten
        private(set) var responseExerciseId: String?
        private(set) var preferred: Bool?
        private(set) var reactionMs: Int?
        private(set) var rtApproximate: Bool
        private(set) var faults: [String]
        private(set) var cueChannel: String = CueChannel.voiceScreen.rawValue

        fileprivate init(id: UUID, index: Int, comboId: String?, comboIndex: Int?, strikeId: String, isFeint: Bool, cueAtMs: Int,
                         result: String, responseExerciseId: String?, preferred: Bool?, reactionMs: Int?, rtApproximate: Bool,
                         faults: [String], cueChannel: String) {
            self.cueChannel = cueChannel
            self.id = id
            self.index = index
            self.comboId = comboId
            self.comboIndex = comboIndex
            self.strikeId = strikeId
            self.isFeint = isFeint
            self.cueAtMs = cueAtMs
            self.result = result
            self.responseExerciseId = responseExerciseId
            self.preferred = preferred
            self.reactionMs = reactionMs
            self.rtApproximate = rtApproximate
            self.faults = faults
        }
    }
}

/// v1.0 (2026-12-21): user workouts (specs/06 Bölüm 5) and posture observations (specs/07); a lightweight migration
/// from V2 that adds two entities. The V2 entities are unchanged and shared.
enum SoloSchemaV3: VersionedSchema {
    static let versionIdentifier = Schema.Version(3, 0, 0)

    static var models: [any PersistentModel.Type] {
        SoloSchemaV2.models + [CustomWorkout.self, PostureAssessment.self]
    }

    /// A workout the user built or the wizard made, in the ready-made workout format (specs/11 `CustomWorkout`).
    @Model final class CustomWorkout {
        @Attribute(.unique) var id: UUID
        var createdAt: Date
        var updatedAt: Date
        var name: String
        var source: String              // builder | wizard
        var workoutJSON: Data

        init(id: UUID = UUID(), createdAt: Date, name: String, source: String, workoutJSON: Data) {
            self.id = id
            self.createdAt = createdAt
            updatedAt = createdAt
            self.name = name
            self.source = source
            self.workoutJSON = workoutJSON
        }
    }

    /// A posture observation: values, bands, flags and quality only, never an image (specs/07 "Veri ve gizlilik").
    @Model final class PostureAssessment {
        @Attribute(.unique) var id: UUID
        var takenAt: Date
        /// code → value; a missing code is "belirsiz".
        var measures: [String: Double]
        var bands: [String: String]
        var flags: [String]
        /// The lowest passing-frame ratio of the windows (0–1).
        var quality: Double
        var tiltDeg: Double

        init(id: UUID = UUID(), takenAt: Date, measures: [String: Double], bands: [String: String], flags: [String], quality: Double,
             tiltDeg: Double) {
            self.id = id
            self.takenAt = takenAt
            self.measures = measures
            self.bands = bands
            self.flags = flags
            self.quality = quality
            self.tiltDeg = tiltDeg
        }
    }
}

/// v1.0 (2026-12-24): the drawn body on the profile (specs/07 "Vücut çizimi"); a lightweight migration from V3.
/// Only the profile changes; the other entities are shared.
enum SoloSchemaV4: VersionedSchema {
    static let versionIdentifier = Schema.Version(4, 0, 0)

    static var models: [any PersistentModel.Type] {
        [Profile.self, SoloSchemaV2.Session.self, SoloSchemaV2.SessionBlock.self, SoloSchemaV2.SetRecord.self, SoloSchemaV2.Attempt.self,
         SoloSchemaV2.ReflexTrial.self, SoloSchemaV3.CustomWorkout.self, SoloSchemaV3.PostureAssessment.self]
    }

    /// The single profile (onboarding, settings).
    @Model final class Profile {
        @Attribute(.unique) var id: UUID
        var createdAt: Date
        var language: String          // tr | en | system
        var stance: String            // orthodox | southpaw
        var level: String             // beginner | intermediate | advanced
        var goal: String              // defense | conditioning | balanced
        /// Entered by hand only; HealthKit weight is not stored (specs/08).
        var weightKg: Double?
        var heightCm: Double?
        var adultConfirmedAt: Date?
        var disclaimerShownVersion: Int?
        var healthScreeningShownAt: Date?
        var camera: String            // front | back
        var faultCueVoice: Bool
        var resultTones: Bool
        var techniqueTempo: String    // slow | normal
        var cueChannel: String = CueChannel.voiceScreen.rawValue  // voice_screen | voice | screen
        var reflexLevel: Int
        var sportPack: String
        /// The demos' body, chosen by the user (specs/07 "Vücut çizimi"); nil until chosen.
        var figure: String?           // female | male

        init(id: UUID = UUID(), createdAt: Date) {
            self.id = id
            self.createdAt = createdAt
            language = "system"
            stance = "orthodox"
            level = "beginner"
            goal = "balanced"
            camera = "front"
            faultCueVoice = true
            resultTones = true
            techniqueTempo = "slow"  // specs/05: slow by default
            reflexLevel = 1
            sportPack = "muay_thai"
        }
    }
}

/// v1.0 (2026-12-26): the user's equipment and the dumbbell weights they type (specs/04 "Ekipmanlı hareketler", T8.37);
/// a lightweight migration from V4.
enum SoloSchemaV5: VersionedSchema {
    static let versionIdentifier = Schema.Version(5, 0, 0)

    static var models: [any PersistentModel.Type] {
        [Profile.self, SoloSchemaV2.Session.self, SoloSchemaV2.SessionBlock.self, SoloSchemaV2.SetRecord.self, SoloSchemaV2.Attempt.self,
         SoloSchemaV2.ReflexTrial.self, SoloSchemaV3.CustomWorkout.self, SoloSchemaV3.PostureAssessment.self, MoveLoad.self]
    }

    /// The weight of one dumbbell as the user typed it: one row for each session and move.
    @Model final class MoveLoad {
        @Attribute(.unique) var id: UUID
        var sessionId: UUID
        var exerciseId: String
        var kg: Double
        var at: Date

        init(id: UUID = UUID(), sessionId: UUID, exerciseId: String, kg: Double, at: Date) {
            self.id = id
            self.sessionId = sessionId
            self.exerciseId = exerciseId
            self.kg = kg
            self.at = at
        }
    }

    /// The single profile (onboarding, settings).
    @Model final class Profile {
        @Attribute(.unique) var id: UUID
        var createdAt: Date
        var language: String          // tr | en | system
        var stance: String            // orthodox | southpaw
        var level: String             // beginner | intermediate | advanced
        var goal: String              // defense | conditioning | balanced
        /// Entered by hand only; HealthKit weight is not stored (specs/08).
        var weightKg: Double?
        var heightCm: Double?
        var adultConfirmedAt: Date?
        var disclaimerShownVersion: Int?
        var healthScreeningShownAt: Date?
        var camera: String            // front | back
        var faultCueVoice: Bool
        var resultTones: Bool
        var techniqueTempo: String    // slow | normal
        var cueChannel: String = CueChannel.voiceScreen.rawValue  // voice_screen | voice | screen
        var reflexLevel: Int
        var sportPack: String
        /// The demos' body, chosen by the user (specs/07 "Vücut çizimi"); nil until chosen.
        var figure: String?           // female | male
        /// What the user trains with (specs/04 "Ekipmanlı hareketler"), the wizard's default; empty: nothing.
        var equipment: [String] = []  // dumbbell | band

        init(id: UUID = UUID(), createdAt: Date) {
            self.id = id
            self.createdAt = createdAt
            language = "system"
            stance = "orthodox"
            level = "beginner"
            goal = "balanced"
            camera = "front"
            faultCueVoice = true
            resultTones = true
            techniqueTempo = "slow"  // specs/05: slow by default
            reflexLevel = 1
            sportPack = "muay_thai"
        }
    }
}

typealias CustomWorkoutRecord = SoloSchemaV3.CustomWorkout
typealias PostureRecord = SoloSchemaV3.PostureAssessment
typealias Profile = SoloSchemaV5.Profile
typealias MoveLoad = SoloSchemaV5.MoveLoad
typealias StoredSession = SoloSchemaV2.Session
typealias StoredBlock = SoloSchemaV2.SessionBlock
typealias StoredSet = SoloSchemaV2.SetRecord
typealias StoredAttempt = SoloSchemaV2.Attempt
typealias StoredReflexTrial = SoloSchemaV2.ReflexTrial

enum SoloMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [SoloSchemaV1.self, SoloSchemaV2.self, SoloSchemaV3.self, SoloSchemaV4.self, SoloSchemaV5.self] }
    static var stages: [MigrationStage] {
        [.lightweight(fromVersion: SoloSchemaV1.self, toVersion: SoloSchemaV2.self),
         .lightweight(fromVersion: SoloSchemaV2.self, toVersion: SoloSchemaV3.self),
         .lightweight(fromVersion: SoloSchemaV3.self, toVersion: SoloSchemaV4.self),
         .lightweight(fromVersion: SoloSchemaV4.self, toVersion: SoloSchemaV5.self)]
    }
}

enum SoloStore {
    /// The current schema: the last one of the migration plan.
    static var schema: Schema { Schema(versionedSchema: SoloSchemaV5.self) }

    /// The app's store. `inMemory` for tests and previews. The file is protected
    /// until first unlock so a backgrounded session can still write (specs/10).
    static func container(inMemory: Bool = false, url: URL? = nil) throws -> ModelContainer {
        let config = if inMemory {
            ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        } else if let url {
            ModelConfiguration(schema: schema, url: url)
        } else {
            ModelConfiguration(schema: schema)
        }
        let container = try ModelContainer(for: schema, migrationPlan: SoloMigrationPlan.self, configurations: [config])
        if !inMemory { protect(config.url) }
        return container
    }

    static func protect(_ url: URL) {
        #if os(iOS)
        let dir = url.deletingLastPathComponent()
        let names = (try? FileManager.default.contentsOfDirectory(atPath: dir.path)) ?? []
        for name in names where name.hasPrefix(url.lastPathComponent) {
            try? FileManager.default.setAttributes([.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication],
                                                   ofItemAtPath: dir.appendingPathComponent(name).path)
        }
        #endif
    }
}

// MARK: - Writes (the only mutations of engine records)

extension SoloSchemaV2.Session {
    fileprivate func addDegradation(_ d: String) {
        if !degradations.contains(d) { degradations.append(d) }
    }

    fileprivate func finish(status: String, warmupSkipped: Bool, endedAt: Date?, activeMs: Int) {
        self.status = status
        self.warmupSkipped = warmupSkipped
        self.endedAt = endedAt
        self.activeMs = activeMs
    }
}

/// Context the session engine's records do not carry (specs/11 fields).
struct RecordContext {
    var workoutVersion: Int?
    var sport: String
    var stance: String
    var appVersion: String
    var blockKind: (Int) -> String
    var catalog: (Int) -> (id: String, version: Int?, level: Int?)?
}

/// Writes the session engine's `PERSIST` records (specs/06) into the store.
/// A record is written when it is final (specs/11): reps wait for their set,
/// sets for their block. Engine records are insert-only; a record id seen
/// twice is ignored (AC-11.2). The session row is created at the start and
/// gets its final status at the end.
@MainActor final class SessionRecorder {
    private let context: ModelContext
    /// Kept alive with the recorder: Apple Health answers after the workout is over (`noteHealthWorkout`).
    private let container: ModelContainer
    private let info: RecordContext
    private var session: StoredSession?
    private var pendingReps: [String: [SessionRecord]] = [:]
    private var pendingTrials: [String: [ReflexTrialRecord]] = [:]
    private var pendingSets: [String: [StoredSet]] = [:]
    private var setStarts: [String: Date] = [:]
    private var written: Set<String> = []
    /// Saves the records; tests make it fail as on a full phone (specs/12 E5). What was not saved stays in the context for the next save.
    var save: (ModelContext) throws -> Void = { try $0.save() }

    init(context: ModelContext, info: RecordContext) {
        self.context = context
        container = context.container
        self.info = info
    }

    /// A saved session's recorder (specs/06 E4): its row, or nil when the store does not have it.
    convenience init?(context: ModelContext, info: RecordContext, resuming sessionId: String) {
        guard let id = UUID(uuidString: sessionId),
              let row = try? context.fetch(FetchDescriptor<StoredSession>(predicate: #Predicate { $0.id == id })).first else { return nil }
        self.init(context: context, info: info)
        session = row
    }

    /// What waits for its set or block to be written, as it was when the app was closed.
    func resume(records: [SessionRecord], trials: [ReflexTrialRecord], setId: String?, setStartedAt: Date?) {
        var sets: Set<String> = [], blocks: Set<String> = []
        for r in records {
            switch r {
            case .set(let id, _, _, _, _, _, _, _, _): sets.insert(id)
            case .block(let id, _, _, _, _, _): blocks.insert(id)
            default: break
            }
        }
        written = sets.union(blocks)
        for r in records {
            switch r {
            case .rep(let id, let set, _, _, _, _):
                written.insert(id)
                if !sets.contains(set) { pendingReps[set, default: []].append(r) }
            case .set(let id, let block, _, _, _, _, _, _, _) where !blocks.contains(block):
                guard let uuid = UUID(uuidString: id),
                      let row = try? context.fetch(FetchDescriptor<StoredSet>(predicate: #Predicate { $0.id == uuid })).first else { continue }
                pendingSets[block, default: []].append(row)
            default: break
            }
        }
        if let setId {
            if !trials.isEmpty { pendingTrials[setId] = trials }
            if let setStartedAt { setStarts[setId] = setStartedAt }
        }
    }

    /// Degraded operation during the session (specs/02, specs/11 `degradations`: no3d, fps24).
    func noteDegradation(_ d: String) {
        session?.addDegradation(d)
        try? context.save()
    }

    /// The workout's estimate as Y1 shows it (specs/08); nil without a weight.
    func noteEnergy(kcal: Double?, method: String) {
        guard let session, let kcal else { return }
        session.energyKcal = kcal
        session.energyMethod = method
        try? context.save()
    }

    /// The workout Apple Health saved for this session (specs/08), to delete it with the session.
    func noteHealthWorkout(_ id: UUID) {
        guard let session, session.modelContext != nil, !session.isDeleted else { return }
        session.healthKitWorkoutUUID = id
        try? context.save()
    }

    /// The weight the user typed last for a move (specs/11 `MoveLoad`).
    func lastLoad(_ exerciseId: String) -> Double? {
        var d = FetchDescriptor<MoveLoad>(predicate: #Predicate { $0.exerciseId == exerciseId }, sortBy: [SortDescriptor(\.at, order: .reverse)])
        d.fetchLimit = 1
        return (try? context.fetch(d))?.first?.kg
    }

    /// One row for each session and move: a later set's weight replaces the earlier one.
    func noteLoad(_ exerciseId: String, kg: Double, at: Date) {
        guard let sid = session?.id, kg > 0 else { return }
        let rows = try? context.fetch(FetchDescriptor<MoveLoad>(predicate: #Predicate { $0.sessionId == sid && $0.exerciseId == exerciseId }))
        if let row = rows?.first {
            row.kg = kg
            row.at = at
        } else {
            context.insert(MoveLoad(sessionId: sid, exerciseId: exerciseId, kg: kg, at: at))
        }
        try? context.save()
    }

    /// The set in progress started at `at` (the first record of a set is its end).
    func setStarted(_ setId: String, at: Date) {
        if setStarts[setId] == nil { setStarts[setId] = at }
    }

    /// A reflex trial of the set in progress (specs/05 "Set özeti ve kayıt"); written with its set.
    func writeReflexTrial(_ r: ReflexTrialRecord, setId: String, at: Date) {
        pendingTrials[setId, default: []].append(r)
        setStarted(setId, at: at)
    }

    /// Host time the session started (ms), for `ReflexTrial.cueAtMs` (specs/11).
    var sessionStartMs: Double = 0

    /// - Parameters:
    ///   - now: when the record was emitted.
    ///   - view: the view of the set in progress.
    ///   - activeMs: time spent in sets so far.
    func write(_ record: SessionRecord, now: Date, view: String, activeMs: Int) throws {
        switch record {
        case .session(let id, let workoutId, let status, let warmupSkipped):
            if let session {
                if status != .active {
                    session.finish(status: status.rawValue, warmupSkipped: warmupSkipped, endedAt: now, activeMs: activeMs)
                }
            } else {
                let s = StoredSession(id: UUID(uuidString: id) ?? UUID(), workoutId: workoutId, workoutVersion: info.workoutVersion,
                                      sport: info.sport, startedAt: now, stance: info.stance, appVersion: info.appVersion)
                context.insert(s)
                session = s
            }
        case .rep(let id, let setId, _, _, _, _):
            guard written.insert(id).inserted else { return }
            pendingReps[setId, default: []].append(record)
            setStarted(setId, at: now)
        case .set(let id, let blockId, let index, let valid, let faulty, let attempts, let target, let below, _):
            guard written.insert(id).inserted else { return }
            let reps = pendingReps.removeValue(forKey: id) ?? []
            // a reflex set's attempts are its trials, not incomplete reps
            let isReflex = pendingTrials[id] != nil
            let set = StoredSet(id: UUID(uuidString: id) ?? UUID(), setIndex: index, startedAt: setStarts.removeValue(forKey: id) ?? now,
                                endedAt: now, plannedReps: target, validReps: valid, faultyReps: faulty,
                                incompleteReps: isReflex ? 0 : max(0, attempts - valid - faulty), view: view, belowTarget: below)
            context.insert(set)
            for (i, r) in reps.enumerated() {
                guard case .rep(let rid, _, let outcome, let faults, let durationMs, _) = r else { continue }
                let a = StoredAttempt(id: UUID(uuidString: rid) ?? UUID(), index: i, outcome: outcome.rawValue, durationMs: durationMs,
                                      faults: faults)
                context.insert(a)
                a.set = set
            }
            for r in pendingTrials.removeValue(forKey: id) ?? [] {
                let trial = StoredReflexTrial(
                    id: UUID(), index: r.index, comboId: r.comboId.map { "\($0)" }, comboIndex: r.comboIndex, strikeId: r.strikeId,
                    isFeint: r.isFeint, cueAtMs: Int((r.cueAt - sessionStartMs).rounded()), result: r.result.rawValue,
                    responseExerciseId: r.responseExerciseId, preferred: r.preferred, reactionMs: r.reactionMs.map { Int($0.rounded()) },
                    rtApproximate: r.rtApproximate, faults: r.faults, cueChannel: r.cueChannel.rawValue)
                context.insert(trial)
                trial.set = set
            }
            pendingSets[blockId, default: []].append(set)
        case .block(let id, _, let index, let exerciseId, let exerciseVersion, let status):
            guard written.insert(id).inserted, let session else { return }
            let catalog = info.catalog(index)
            let block = StoredBlock(id: UUID(uuidString: id) ?? UUID(), position: index, kind: info.blockKind(index),
                                    exerciseId: exerciseId, exerciseVersion: exerciseVersion, catalogId: catalog?.id,
                                    catalogVersion: catalog?.version, level: catalog?.level, status: status.rawValue)
            context.insert(block)
            block.session = session
            for set in pendingSets.removeValue(forKey: id) ?? [] { set.block = block }
        }
        try save(context)
    }
}

// MARK: - Stored names of engine values

extension Block {
    /// `SessionBlock.kind` (specs/11).
    var kind: String {
        switch self {
        case .warmup: "warmup"
        case .technique: "technique"
        case .reflex: "reflex"
        case .conditioning: "conditioning"
        case .guided: "guided"
        }
    }
}

extension ReflexLevel {
    /// `SessionBlock.level`: nil until the user's pick is known (H3, Phase 4).
    var storedLevel: Int? {
        if case .fixed(let n) = self { n } else { nil }
    }
}
