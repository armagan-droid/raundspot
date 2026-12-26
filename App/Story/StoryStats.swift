import Foundation
import SoloEngine

/// The closing lines' numbers (specs/15 "Özet satırları"), from the stored records only.
struct StoryStats: Equatable {
    struct Reps: Equatable { var exerciseId: String, from: Int, to: Int }
    struct Reaction: Equatable { var from: Int, to: Int }

    var days: Int
    var workouts: Int
    /// The mean of the workouts that have an estimate; nil without one.
    var averageKcal: Int?
    var reps: Reps?
    var reaction: Reaction?

    /// From the first photo's day to the end of the last photo's day.
    static func make(_ sessions: [StoredSession], first: Date, last: Date, eskivIds: Set<String>, calendar: Calendar = .current) -> StoryStats {
        let start = calendar.startOfDay(for: first)
        let end = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: last))!
        let done = sessions.filter { $0.status == "done" && $0.startedAt >= start && $0.startedAt < end }.sorted { $0.startedAt < $1.startedAt }
        let kcal = done.compactMap(\.energyKcal)

        var best: [String: [Int]] = [:]  // a workout's best set, in time order
        var medians: [(level: Int, ms: Double)] = []
        for s in done {
            var sets: [String: Int] = [:], times: [Int: [Double]] = [:]
            for b in s.blocks {
                if let id = b.exerciseId, !eskivIds.contains(id) {
                    for set in b.sets { sets[id] = max(sets[id] ?? 0, set.validReps) }
                }
                guard b.kind == "reflex", let level = b.level else { continue }
                for t in b.sets.flatMap(\.trials) where CueChannel(rawValue: t.cueChannel)?.measuresSound ?? true {
                    if let ms = t.reactionMs { times[level, default: []].append(Double(ms)) }
                }
            }
            for (id, n) in sets where n > 0 { best[id, default: []].append(n) }
            for (level, ms) in times.sorted(by: { $0.key < $1.key }) { if let m = ProgressStats.median(ms) { medians.append((level, m)) } }
        }
        let reps = best.compactMap { id, n in n.count > 1 && n[n.count - 1] > n[0] ? Reps(exerciseId: id, from: n[0], to: n[n.count - 1]) : nil }
            .max { ($0.to - $0.from, $1.exerciseId) < ($1.to - $1.from, $0.exerciseId) }
        var reaction: Reaction?
        if let level = medians.last?.level {
            let ms = medians.filter { $0.level == level }.map { Int($0.ms.rounded()) }
            if ms.count > 1, ms[ms.count - 1] < ms[0] { reaction = Reaction(from: ms[0], to: ms[ms.count - 1]) }
        }
        return StoryStats(days: PhotoDiary.day(last, from: first, calendar: calendar), workouts: done.count,
                          averageKcal: kcal.isEmpty ? nil : Energy.display(kcal.reduce(0, +) / Double(kcal.count)), reps: reps, reaction: reaction)
    }

    /// The lines as they are written on the video.
    func lines(kcal: Bool) -> [String] {
        var out = workouts == 0 ? [] : [String(localized: "story.line.workouts \(days) \(workouts)")]
        if kcal, let averageKcal { out.append(String(localized: "story.line.kcal \(averageKcal)")) }
        if let reps { out.append(String(localized: "story.line.reps \(WorkoutNames.name("single_" + reps.exerciseId)) \(reps.from) \(reps.to)")) }
        if let reaction { out.append(String(localized: "story.line.reaction \(reaction.from) \(reaction.to)")) }
        return out
    }
}
