import Charts
import SoloEngine
import SoloHealth
import SwiftData
import SwiftUI

/// İlerleme (specs/12 G1–G3).
struct ProgressHome: SwiftUI.View {
    @Environment(\.modelContext) private var context
    @Query(sort: \StoredSession.startedAt, order: .reverse) private var sessions: [StoredSession]
    @Query private var customWorkouts: [CustomWorkoutRecord]
    @State private var posture: PostureModel?
    /// Sessions waiting for "Sağlık'taki kaydı da sil?".
    @State private var alsoInHealth: [StoredSession] = []
    @State private var healthDeleteFailed = false

    var body: some SwiftUI.View {
        NavigationStack {
            List {
                Group {
                    if sessions.isEmpty {
                        Text("progress.empty").foregroundStyle(Theme.muted)
                    } else {
                        overview
                    }
                    PostureSection { posture = PostureModel(source: CameraFrameSource(position: .front), context: context) }
                    DiarySection(diary: .shared)
                    if !sessions.isEmpty {
                        eskivSection
                        Section {
                            let custom = WorkoutNames.custom(customWorkouts)
                            ForEach(sessions) { s in
                                let name = WorkoutNames.name(s.workoutId, custom: custom)
                                NavigationLink { SessionDetail(session: s, name: name) } label: { SessionRow(session: s, name: name) }
                            }
                            .onDelete { idx in
                                delete(idx.map { sessions[$0] })
                            }
                        } header: { PlainHeader("progress.history") }
                    }
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 8, leading: Theme.margin, bottom: 8, trailing: Theme.margin))
                .listRowSeparatorTint(Theme.line)
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(Theme.pageBackground)
            .navigationTitle(Text("tab.progress"))
            .confirmationDialog("health.delete.one", isPresented: Binding(get: { !alsoInHealth.isEmpty }, set: { if !$0 { alsoInHealth = [] } }),
                                titleVisibility: .visible, presenting: alsoInHealth) { picked in
                Button("health.delete.both", role: .destructive) { deleteWithHealth(picked) }
                Button("health.delete.app_only", role: .destructive) { for s in picked { try? DataPortability.delete(s, context) } }
            }
            .alert("health.delete.failed", isPresented: $healthDeleteFailed) {} message: { Text("health.delete.failed.body") }
        }
        .fullScreenCover(item: $posture) { PostureFlowView(model: $0) }
    }

    // G1
    @ViewBuilder private var overview: some SwiftUI.View {
        let weeks = ProgressStats.weeks(sessions, now: Date())
        if let last = ProgressStats.lastReflex(sessions), let median = last.medianMs {
            let earlier = last.level.flatMap { ProgressStats.earlierRange(weeks, level: $0, screen: last.screen) }
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(verbatim: "\(median)").font(.display(120)).lineLimit(1)
                    Text("home.reflex.ms").font(.title3.weight(.semibold))
                }
                .frame(height: 100)
                VStack(alignment: .leading, spacing: 2) {
                    Text("progress.rt.last")
                    if let earlier { Text("progress.rt.range \(earlier.lowerBound) \(earlier.upperBound)") }
                }
                reactionChart(weeks, last: last, earlier: earlier)
            }
            .listRowSeparator(.hidden)
        }
        VStack(alignment: .leading, spacing: 12) {
            Text("progress.week.count \(weeks.last?.workouts ?? 0)").font(.title3.bold()).accessibilityAddTraits(.isHeader)
            Chart {
                ForEach(weeks, id: \.start) { w in
                    // a part per workout
                    ForEach(0..<w.workouts, id: \.self) { k in
                        BarMark(x: .value("week", w.start, unit: .weekOfYear), yStart: .value("from", Double(k) + 0.12), yEnd: .value("to", Double(k) + 1))
                            .foregroundStyle(w.start == weeks.last?.start ? Theme.accent : Theme.faint)
                            .cornerRadius(4)
                    }
                }
            }
            .chartXScale(domain: weeks[0].start...weeks[weeks.count - 1].start.addingTimeInterval(7 * 86_400))
            .chartYScale(domain: 0...Double(max(4, weeks.map(\.workouts).max() ?? 0)))
            .chartYAxis(.hidden)
            .chartXAxis { weekMarks }
            .frame(height: 110)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("progress.week.count \(weeks.last?.workouts ?? 0)"))
        }
        .padding(.top, 20)
        .listRowSeparator(.hidden)
        let hits = weeks.compactMap { w in w.hitRate.map { (week: w.start, rate: $0) } }
        if let rate = hits.last?.rate {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline) {
                    Text("progress.hits").font(.title3.bold()).accessibilityAddTraits(.isHeader)
                    Spacer()
                    Text(rate.formatted(.percent.precision(.fractionLength(0)))).font(.display(40))
                        .accessibilityLabel(Text("progress.stat.hits") + Text(verbatim: " " + rate.formatted(.percent.precision(.fractionLength(0)))))
                }
                Chart(hits, id: \.week) { p in
                    LineMark(x: .value("week", p.week, unit: .weekOfYear), y: .value("%", p.rate * 100)).foregroundStyle(Color.primary)
                    PointMark(x: .value("week", p.week, unit: .weekOfYear), y: .value("%", p.rate * 100)).foregroundStyle(Color.primary)
                }
                .chartYScale(domain: 0...100)
                .chartXAxis { weekMarks }
                .frame(height: 110)
            }
            .padding(.top, 20)
            .listRowSeparator(.hidden)
        }
    }

    private var weekMarks: some AxisContent {
        AxisMarks(values: .stride(by: .weekOfYear, count: 2)) { _ in AxisValueLabel(format: .dateTime.day().month(.abbreviated)) }
    }

    private struct ReactionPoint { var week: Date, level: Int, screen: Bool, ms: Double }

    /// Sound and screen cues are two measures (specs/05 "İşaret kanalı"): the screen's is its own dashed series. The last
    /// set's level and channel stand out, over the range of its earlier weeks.
    private func reactionChart(_ weeks: [ProgressStats.Week], last: ProgressStats.LastReflex, earlier: ClosedRange<Int>?) -> some SwiftUI.View {
        let points = weeks.flatMap { w in
            w.medianRtByLevel.map { ReactionPoint(week: w.start, level: $0.key, screen: false, ms: $0.value) }
                + w.screenMedianRtByLevel.map { ReactionPoint(week: w.start, level: $0.key, screen: true, ms: $0.value) }
        }
        let series = Set(points.map { Self.seriesName($0) })
        let ms = points.map(\.ms)
        let low = max(0, (ms.min() ?? 0) - 40), high = (ms.max() ?? 1) + 40
        return VStack(alignment: .leading, spacing: 8) {
            Chart {
                if let earlier {
                    RectangleMark(xStart: .value("from", weeks[0].start), xEnd: .value("to", weeks[weeks.count - 1].start.addingTimeInterval(7 * 86_400)),
                                  yStart: .value("low", earlier.lowerBound), yEnd: .value("high", earlier.upperBound))
                        .foregroundStyle(Theme.quietSurface)
                }
                ForEach(points.indices, id: \.self) { i in
                    let p = points[i], main = p.level == last.level && p.screen == last.screen
                    let isLast = p.week == points.filter { Self.seriesName($0) == Self.seriesName(p) }.map(\.week).max()
                    LineMark(x: .value("week", p.week, unit: .weekOfYear), y: .value("ms", p.ms), series: .value("series", Self.seriesName(p)))
                        .foregroundStyle(main ? Color.primary : Theme.muted)
                        .lineStyle(StrokeStyle(lineWidth: main ? 2.5 : 1.5, dash: p.screen ? [5, 4] : []))
                    PointMark(x: .value("week", p.week, unit: .weekOfYear), y: .value("ms", p.ms))
                        .foregroundStyle(main ? (isLast ? Theme.accent : Color.primary) : Theme.muted)
                        .symbolSize(main && isLast ? 90 : 28)
                        .annotation(position: .top, alignment: .trailing) {
                            // named on the line itself, only when there is more than one
                            if isLast, series.count > 1 { Text(Self.seriesName(p)).font(.caption2).foregroundStyle(main ? .primary : Theme.muted) }
                        }
                }
            }
            .chartXScale(domain: weeks[0].start...weeks[weeks.count - 1].start.addingTimeInterval(7 * 86_400))
            .chartYScale(domain: low...high)
            .chartYAxis { AxisMarks(values: .automatic(desiredCount: 3)) }
            .chartXAxis { weekMarks }
            .frame(height: 150)
            .accessibilityLabel(Text("progress.rt"))
            if earlier != nil { Text("progress.rt.band").font(.footnote).foregroundStyle(Theme.muted) }
        }
    }

    private static func seriesName(_ p: ReactionPoint) -> String {
        String(localized: "reflex.level \(p.level)") + (p.screen ? " · " + String(localized: "reflex.channel.screen.short") : "")
    }

    // G3
    @ViewBuilder private var eskivSection: some SwiftUI.View {
        let details = ProgressStats.eskivs(sessions, now: Date(), eskivIds: Set(ExerciseCatalog.eskivIds))
        if !details.isEmpty {
            Section {
                ForEach(details, id: \.exerciseId) { d in
                    let pack = ExerciseCatalog.pack(d.exerciseId)
                    HStack(spacing: 14) {
                        MoveFigure(id: d.exerciseId).frame(width: 46, height: 60)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(pack.map { Lang.text($0.pack.name) } ?? d.exerciseId).font(.headline)
                            Text("progress.clean \(Int((d.cleanRate * 100).rounded())) \(d.attempts)").font(.subheadline).foregroundStyle(Theme.muted)
                            ForEach(d.topFaults, id: \.id) { f in
                                let name = pack?.pack.faults.first { $0.id == f.id }.map { Lang.text($0.name) } ?? f.id
                                Text("progress.fault \(name) \(f.count)").font(.caption).foregroundStyle(Theme.muted)
                            }
                        }
                        Spacer(minLength: 0)
                        Text(d.cleanRate.formatted(.percent.precision(.fractionLength(0)))).font(.display(38)).accessibilityHidden(true)
                    }
                }
            } header: { PlainHeader("progress.eskivs") }
        }
    }

    /// G2 delete: a session Apple Health has too is asked about first (specs/08).
    private func delete(_ picked: [StoredSession]) {
        for s in picked where s.healthKitWorkoutUUID == nil { try? DataPortability.delete(s, context) }
        alsoInHealth = picked.filter { $0.healthKitWorkoutUUID != nil }
    }

    private func deleteWithHealth(_ picked: [StoredSession]) {
        Task {
            do {
                for s in picked { try await DataPortability.delete(s, context, health: LiveHealthStore()) }
            } catch {
                healthDeleteFailed = true
            }
        }
    }
}

/// A section's title on a plain page: it scrolls with the page's color behind it.
struct PlainHeader: SwiftUI.View {
    let title: LocalizedStringKey
    init(_ title: LocalizedStringKey) { self.title = title }

    var body: some SwiftUI.View {
        Text(title).font(.title3.bold()).foregroundStyle(Color.primary).textCase(nil)
            .padding(.horizontal, Theme.margin).padding(.top, 20).padding(.bottom, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.pageBackground)
            .listRowInsets(EdgeInsets())
    }
}

/// A workout's name: ready-made by id, single moves by their template.
enum WorkoutNames {
    private static let workouts = ExerciseCatalog.workouts(ExerciseCatalog.load())

    /// User workouts' names by workout id (`user_<uuid>`, specs/06 Bölüm 5).
    static func custom(_ records: [CustomWorkoutRecord]) -> [String: String] {
        Dictionary(records.map { ("user_" + $0.id.uuidString.lowercased(), $0.name) }, uniquingKeysWith: { a, _ in a })
    }

    static func name(_ id: String, custom: [String: String] = [:]) -> String {
        if let n = custom[id] { return n }
        if id.hasPrefix("user_") { return String(localized: "mine.deleted") }
        if id.hasPrefix("single_"), let p = ExerciseCatalog.pack(String(id.dropFirst(7))) { return Lang.text(p.pack.name) }
        if let w = workouts.first(where: { $0.id == id }) { return Lang.text(w.name) }
        return id
    }
}

struct SessionRow: SwiftUI.View {
    let session: StoredSession
    let name: String
    var body: some SwiftUI.View {
        VStack(alignment: .leading, spacing: 2) {
            Text(name).font(.headline)
            HStack {
                Text(session.startedAt, style: .date)
                Text("progress.minutes \(max(1, session.activeMs / 60_000))")
                if session.status == "aborted" { Text("progress.aborted") }
            }
            .font(.caption).foregroundStyle(.secondary)
        }
        .frame(minHeight: 44)
    }
}

/// G2 detail: blocks, sets, attempts and trials with their faults.
struct SessionDetail: SwiftUI.View {
    let session: StoredSession
    let name: String

    var body: some SwiftUI.View {
        List {
            ForEach(session.blocks.sorted { $0.position < $1.position }, id: \.id) { b in
                Section(Self.title(b)) {
                    ForEach(b.sets.sorted { $0.setIndex < $1.setIndex }, id: \.id) { s in
                        VStack(alignment: .leading, spacing: 2) {
                            if s.trials.isEmpty {
                                Text("training.summary \(s.validReps) \(s.faultyReps)").font(.callout)
                                ForEach(Self.faulty(s), id: \.id) { a in
                                    Text(Self.faultLine(a)).font(.caption)
                                }
                            } else {
                                let hits = s.trials.filter { ProgressStats.hits.contains($0.result) }.count
                                Text("reflex.summary.hits \(hits) \(s.trials.count)").font(.callout)
                                if let m = ProgressStats.median(s.trials.compactMap { $0.reactionMs.map(Double.init) }) {
                                    Text("reflex.rt \(Int(m))").font(.caption)
                                }
                            }
                        }
                    }
                }
                .listRowBackground(Theme.cardSurface)
            }
        }
        .themedPage()
        .navigationTitle(Text(name))
    }

    // split out: one long expression is too slow for the type checker on CI
    static func title(_ b: StoredBlock) -> String {
        if let id = b.exerciseId, let p = ExerciseCatalog.pack(id) { return Lang.text(p.pack.name) }
        return String(localized: String.LocalizationValue("progress.kind.\(b.kind)"))
    }

    static func faulty(_ s: StoredSet) -> [StoredAttempt] {
        s.attempts.filter { !$0.faults.isEmpty }.sorted { $0.index < $1.index }
    }

    static func faultLine(_ a: StoredAttempt) -> String {
        let faults: String = a.faults.joined(separator: ", ")
        let n: Int = a.index + 1
        return String(localized: "progress.attempt.faults \(n) \(faults)")
    }
}
