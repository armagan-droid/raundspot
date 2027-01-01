import Foundation
import SoloHealth
import SwiftData

/// The user's rights over the local data (specs/10 "Kullanıcı hakları").
enum DataPortability {
    /// Fields of each exported object, exactly (AC-10.4: the schema is strict).
    static let fields: [String: Set<String>] = [
        "root": ["exportVersion", "exportedAt", "profile", "sessions", "customWorkouts", "postureAssessments", "loads"],
        "profile": ["id", "createdAt", "language", "stance", "level", "goal", "weightKg", "heightCm", "adultConfirmedAt",
                    "disclaimerShownVersion", "healthScreeningShownAt", "camera", "faultCueVoice", "resultTones", "techniqueTempo",
                    "cueChannel", "reflexLevel", "sportPack", "figure", "equipment"],
        "session": ["id", "workoutId", "workoutVersion", "sport", "startedAt", "endedAt", "status", "warmupSkipped", "activeMs",
                    "energyKcal", "energyMethod", "healthKitWorkoutUUID", "stance", "appVersion", "degradations", "blocks"],
        "block": ["id", "position", "kind", "exerciseId", "exerciseVersion", "catalogId", "catalogVersion", "level", "status", "sets"],
        "set": ["id", "setIndex", "startedAt", "endedAt", "plannedReps", "validReps", "faultyReps", "incompleteReps", "view",
                "belowTarget", "attempts", "trials"],
        "attempt": ["id", "index", "outcome", "durationMs", "faults"],
        "trial": ["id", "index", "comboId", "comboIndex", "strikeId", "isFeint", "cueAtMs", "result", "responseExerciseId",
                  "preferred", "reactionMs", "rtApproximate", "faults", "cueChannel"],
        "customWorkout": ["id", "createdAt", "updatedAt", "name", "source", "workout"],
        "posture": ["id", "takenAt", "measures", "bands", "flags", "quality", "tiltDeg"],
        "load": ["id", "sessionId", "exerciseId", "kg", "at"],
    ]

    /// `exportVersion: 5` JSON (2: the cue channel; 3: user workouts and posture observations; 4: the demo figure; 5: equipment and dumbbell weights) of the profile and every session (specs/10, specs/11): no landmark, no image.
    @MainActor static func export(_ context: ModelContext, now: Date = Date()) throws -> Data {
        let iso = ISO8601DateFormatter()
        func d(_ x: Date?) -> Any { x.map { iso.string(from: $0) } ?? NSNull() }
        func o(_ x: Any?) -> Any { x ?? NSNull() }
        let profile: Any = try context.fetch(FetchDescriptor<Profile>()).first.map { p in
            [
                "id": p.id.uuidString, "createdAt": d(p.createdAt), "language": p.language, "stance": p.stance, "level": p.level,
                "goal": p.goal, "weightKg": o(p.weightKg), "heightCm": o(p.heightCm), "adultConfirmedAt": d(p.adultConfirmedAt),
                "disclaimerShownVersion": o(p.disclaimerShownVersion), "healthScreeningShownAt": d(p.healthScreeningShownAt),
                "camera": p.camera, "faultCueVoice": p.faultCueVoice, "resultTones": p.resultTones, "techniqueTempo": p.techniqueTempo,
                "cueChannel": p.cueChannel, "reflexLevel": p.reflexLevel, "sportPack": p.sportPack, "figure": o(p.figure),
                "equipment": p.equipment,
            ] as [String: Any]
        } ?? NSNull()
        let sessions = try context.fetch(FetchDescriptor<StoredSession>(sortBy: [SortDescriptor(\.startedAt)])).map { s -> [String: Any] in
            [
                "id": s.id.uuidString, "workoutId": s.workoutId, "workoutVersion": o(s.workoutVersion), "sport": s.sport,
                "startedAt": d(s.startedAt), "endedAt": d(s.endedAt), "status": s.status, "warmupSkipped": s.warmupSkipped,
                "activeMs": s.activeMs, "energyKcal": o(s.energyKcal), "energyMethod": o(s.energyMethod),
                "healthKitWorkoutUUID": o(s.healthKitWorkoutUUID?.uuidString), "stance": s.stance, "appVersion": s.appVersion,
                "degradations": s.degradations,
                "blocks": s.blocks.sorted { $0.position < $1.position }.map { b -> [String: Any] in
                    [
                        "id": b.id.uuidString, "position": b.position, "kind": b.kind, "exerciseId": o(b.exerciseId),
                        "exerciseVersion": o(b.exerciseVersion), "catalogId": o(b.catalogId), "catalogVersion": o(b.catalogVersion),
                        "level": o(b.level), "status": b.status,
                        "sets": b.sets.sorted { $0.setIndex < $1.setIndex }.map { st -> [String: Any] in
                            [
                                "id": st.id.uuidString, "setIndex": st.setIndex, "startedAt": d(st.startedAt), "endedAt": d(st.endedAt),
                                "plannedReps": o(st.plannedReps), "validReps": st.validReps, "faultyReps": st.faultyReps,
                                "incompleteReps": st.incompleteReps, "view": st.view, "belowTarget": st.belowTarget,
                                "attempts": st.attempts.sorted { $0.index < $1.index }.map { a -> [String: Any] in
                                    ["id": a.id.uuidString, "index": a.index, "outcome": a.outcome, "durationMs": a.durationMs, "faults": a.faults]
                                },
                                "trials": st.trials.sorted { $0.index < $1.index }.map { t -> [String: Any] in
                                    [
                                        "id": t.id.uuidString, "index": t.index, "comboId": o(t.comboId), "comboIndex": o(t.comboIndex),
                                        "strikeId": t.strikeId, "isFeint": t.isFeint, "cueAtMs": t.cueAtMs, "result": t.result,
                                        "responseExerciseId": o(t.responseExerciseId), "preferred": o(t.preferred),
                                        "reactionMs": o(t.reactionMs), "rtApproximate": t.rtApproximate, "faults": t.faults, "cueChannel": t.cueChannel,
                                    ]
                                },
                            ]
                        },
                    ]
                },
            ]
        }
        let workouts = try context.fetch(FetchDescriptor<CustomWorkoutRecord>(sortBy: [SortDescriptor(\.createdAt)])).map { w -> [String: Any] in
            ["id": w.id.uuidString, "createdAt": d(w.createdAt), "updatedAt": d(w.updatedAt), "name": w.name, "source": w.source,
             "workout": (try? JSONSerialization.jsonObject(with: w.workoutJSON)) ?? NSNull()]
        }
        let postures = try context.fetch(FetchDescriptor<PostureRecord>(sortBy: [SortDescriptor(\.takenAt)])).map { a -> [String: Any] in
            ["id": a.id.uuidString, "takenAt": d(a.takenAt), "measures": a.measures, "bands": a.bands, "flags": a.flags, "quality": a.quality,
             "tiltDeg": a.tiltDeg]
        }
        let loads = try context.fetch(FetchDescriptor<MoveLoad>(sortBy: [SortDescriptor(\.at)])).map { l -> [String: Any] in
            ["id": l.id.uuidString, "sessionId": l.sessionId.uuidString, "exerciseId": l.exerciseId, "kg": l.kg, "at": d(l.at)]
        }
        let root: [String: Any] = ["exportVersion": 5, "exportedAt": iso.string(from: now), "profile": profile, "sessions": sessions,
                                   "customWorkouts": workouts, "postureAssessments": postures, "loads": loads]
        return try JSONSerialization.data(withJSONObject: root, options: [.prettyPrinted, .sortedKeys])
    }

    /// The workouts Apple Health has from this app (specs/08).
    @MainActor static func healthWorkouts(_ context: ModelContext) -> [UUID] {
        ((try? context.fetch(FetchDescriptor<StoredSession>())) ?? []).compactMap(\.healthKitWorkoutUUID)
    }

    /// "Tüm verilerimi sil" with the workouts in Apple Health. Those go first: if that fails, nothing here is deleted.
    @MainActor static func deleteAll(_ context: ModelContext, health: HealthStore, photos: PhotoDiary = .shared,
                                     checkpoints: SessionCheckpointStore = .shared) async throws {
        try await health.deleteWorkouts(uuids: healthWorkouts(context))
        try deleteAll(context, photos: photos, checkpoints: checkpoints)
    }

    /// G2: one session with everything under it; with `health`, its workout in Apple Health first (specs/08).
    @MainActor static func delete(_ s: StoredSession, _ context: ModelContext, health: HealthStore) async throws {
        if let id = s.healthKitWorkoutUUID { try await health.deleteWorkout(uuid: id) }
        try delete(s, context)
    }

    @MainActor static func delete(_ s: StoredSession, _ context: ModelContext) throws {
        for b in s.blocks {
            for set in b.sets {
                for a in set.attempts { context.delete(a) }
                for t in set.trials { context.delete(t) }
                context.delete(set)
            }
            context.delete(b)
        }
        let sid = s.id
        for l in try context.fetch(FetchDescriptor<MoveLoad>(predicate: #Predicate { $0.sessionId == sid })) { context.delete(l) }
        context.delete(s)
        try context.save()
    }

    /// "Tüm verilerimi sil" (AC-10.3): every stored object; the app is back at its first launch (no profile).
    @MainActor static func deleteAll(_ context: ModelContext, photos: PhotoDiary = .shared,
                                     checkpoints: SessionCheckpointStore = .shared) throws {
        checkpoints.clear()
        try photos.deleteAll()
        StoryVideo.clean()
        // one by one, children first: a batch delete trips over the relationships' inverses
        for t in try context.fetch(FetchDescriptor<StoredReflexTrial>()) { context.delete(t) }
        for a in try context.fetch(FetchDescriptor<StoredAttempt>()) { context.delete(a) }
        for s in try context.fetch(FetchDescriptor<StoredSet>()) { context.delete(s) }
        for b in try context.fetch(FetchDescriptor<StoredBlock>()) { context.delete(b) }
        for s in try context.fetch(FetchDescriptor<StoredSession>()) { context.delete(s) }
        for p in try context.fetch(FetchDescriptor<Profile>()) { context.delete(p) }
        for w in try context.fetch(FetchDescriptor<CustomWorkoutRecord>()) { context.delete(w) }
        for a in try context.fetch(FetchDescriptor<PostureRecord>()) { context.delete(a) }
        for l in try context.fetch(FetchDescriptor<MoveLoad>()) { context.delete(l) }
        try context.save()
        // no other preferences or caches outside the store today (specs/10; the CI privacy check guards that)
    }
}
