import SoloCapture
import SoloEngine
import SoloHealth
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// The tabs (specs/12 "Gezinme") and what they open: H1 is here, and every workout starts here.
struct RootView: SwiftUI.View {
    private let packs = ExerciseCatalog.load()
    @State private var running: Running?
    @Environment(\.modelContext) private var context
    @Query private var profiles: [Profile]
    @Query(sort: \StoredSession.startedAt, order: .reverse) private var sessions: [StoredSession]
    /// H8 (specs/12): the user's workouts, newest first.
    @Query(sort: \CustomWorkoutRecord.createdAt, order: .reverse) private var customWorkouts: [CustomWorkoutRecord]
    /// H6: the workout being built or edited.
    @State private var builder: WorkoutDraft?
    /// H7, and the draft its "Düzenle" hands to H6 once the wizard is gone.
    @State private var showingWizard = false
    @State private var wizardDraft: WorkoutDraft?
    /// Debug: the fake camera's landmark sequence (specs/02 "Derleme yapılandırmaları").
    @State private var fakeSequence: LandmarkSequence?
    @State private var pickingSequence = false
    /// H3: a workout waiting for its reflex level.
    @State private var levelFor: Workout?
    /// H3, first step: a workout waiting for its eskiv picks (specs/06 "Seçim").
    @State private var choiceFor: Workout?
    @State private var resolvedChoice: Workout?
    /// HealthKit's latest weight, read when the list appears (specs/08 "Kilo"); never stored.
    @State private var healthWeight: (kg: Double, date: Date)?
    private let reflexCatalog = ExerciseCatalog.reflexCatalog()
    /// E6 (specs/12): a workout the app was closed in, waiting for "Antrenmana devam et" or "Bitir".
    @State private var unfinished: SessionCheckpoint?
    private let checkpoints = SessionCheckpointStore.shared

    struct Running: Identifiable {
        let id = UUID()
        let model: TrainingModel
    }

    private var byId: [String: LoadedRulePack] { Dictionary(uniqueKeysWithValues: packs.map { ($0.pack.id, $0) }) }

    var body: some SwiftUI.View {
        TabView {
            Tab("tab.today", systemImage: "figure.boxing") { today }
            Tab("home.moves", systemImage: "square.grid.2x2") {
                NavigationStack { MoveLibrary(packs: packs, start: startSingle, create: { builder = WorkoutDraft() }) }
            }
            Tab("tab.progress", systemImage: "chart.line.uptrend.xyaxis") { ProgressHome() }
            Tab("tab.settings", systemImage: "gearshape") { SettingsView() }
        }
        .onAppear { offerUnfinished() }
        .alert("session.unfinished.title", isPresented: Binding(get: { unfinished != nil }, set: { if !$0 { unfinished = nil } }), presenting: unfinished) { c in
            Button("session.resume_offer") { goOn(c) }
            // no destructive role: it would add a "Cancel", and the session would stay open
            Button("session.unfinished.finish") { restored(c)?.finishRestored() }
        } message: { c in
            Text(Lang.text(c.workout.name))
        }
        .task {
            if LiveHealthStore.isAvailable { healthWeight = await LiveHealthStore().latestBodyMass() }
        }
        .fileImporter(isPresented: $pickingSequence, allowedContentTypes: [.json]) { result in
            guard case .success(let url) = result else { return }
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            fakeSequence = (try? Data(contentsOf: url)).flatMap { try? LandmarkSequence.parse(data: $0).get() }
        }
        .fullScreenCover(item: $running, onDismiss: offerUnfinished) { TrainingView($0.model) }
        .sheet(item: $builder) { d in WorkoutBuilderView(draft: d, packs: packs, onSave: {}) }
        .sheet(isPresented: $showingWizard, onDismiss: {
            if let d = wizardDraft {
                wizardDraft = nil
                builder = d
            }
        }) {
            WorkoutWizardView(packs: packs, profile: profiles.first, healthWeightKg: healthWeight?.kg, edit: { d in
                wizardDraft = d
                showingWizard = false
            }, onSave: {})
        }
        .sheet(item: $choiceFor, onDismiss: {
            // the next step opens once this sheet is gone
            if let w = resolvedChoice {
                resolvedChoice = nil
                prepare(w, packs: byId)
            }
        }) { w in
            if let c = w.choices.first {
                TechniquePicker(choice: c, packs: byId) { picks in
                    // one choice per workout today (Hızlı karma); more would be asked in turn
                    resolvedChoice = try? w.resolving(picks: [picks])
                }
            }
        }
        .sheet(item: $levelFor) { w in
            if let catalog = reflexCatalog {
                LevelPicker(catalog: catalog, suggested: profiles.first?.reflexLevel ?? 1) { n in
                    remember(level: n)
                    start(w, packs: byId, level: n)
                }
            }
        }
        .environment(\.estimateWeightKg, estimateWeightKg)
    }

    /// H1 (specs/12): today's workout, reflex, the other workouts, my workouts.
    private var today: some SwiftUI.View {
        GeometryReader { geo in
            let width = max(geo.size.width - 2 * Theme.margin, 1)
            ScrollView {
                let workouts = ExerciseCatalog.workouts(packs)
                let suggestion = HomeSuggestion.pick(last: sessions.first?.workoutId, workouts: workouts, packs: byId)
                VStack(alignment: .leading, spacing: 40) {
                    if let suggestion {
                        TodayHero(suggestion: suggestion, isFirst: sessions.isEmpty, width: width) { start(suggestion, byId) }
                    } else {
                        Text("list.empty")
                    }
                    if let reflex = workouts.first(where: { $0.id == "refleks" }) {
                        let last = ProgressStats.lastReflex(sessions), isToday = suggestion?.workoutId == reflex.id
                        if last?.medianMs != nil || !isToday {
                            ReflexCard(last: last, minutes: reflex.estimatedMinutes, start: isToday ? nil : { prepare(reflex, packs: byId) })
                        }
                    }
                    if let suggestion {
                        VStack(alignment: .leading, spacing: 6) {
                            SectionTitle(title: "home.other")
                            ForEach(HomeSuggestion.others(than: suggestion, workouts: workouts), id: \.id) { w in
                                Button { prepare(w, packs: byId) } label: {
                                    WorkoutRow(name: Lang.text(w.name), move: w.figureMove) {
                                        Text("list.workout.minutes \(w.estimatedMinutes)")
                                        Text("home.blocks \(w.blocks.count)")
                                    }
                                }
                                .buttonStyle(.plain)
                                Divider().overlay(Theme.line)
                            }
                        }
                    }
                    MyWorkoutsSection(records: customWorkouts, packIds: Set(byId.keys), start: { prepare($0, packs: byId) },
                                      edit: { builder = WorkoutDraft(editing: $0) }, delete: deleteWorkout,
                                      create: { builder = WorkoutDraft() }, wizard: { showingWizard = true })
                    #if DEBUG
                    VStack(alignment: .leading, spacing: 8) {
                        Text("debug.section").font(.caption.bold()).foregroundStyle(Theme.muted)
                        Button(fakeSequence == nil ? "debug.fake_camera.pick" : "debug.fake_camera.off") {
                            if fakeSequence == nil { pickingSequence = true } else { fakeSequence = nil }
                        }
                        if let seq = fakeSequence {
                            Text("debug.fake_camera.on \(seq.exerciseId) \(seq.frames.count)").font(.caption)
                        }
                    }
                    .card()
                    #endif
                }
                .padding(.horizontal, Theme.margin)
                .padding(.vertical, 12)
            }
        }
        .background(Theme.pageBackground)
        // no navigation bar here: keep the scrolled page out from under the clock
        .safeAreaInset(edge: .top, spacing: 0) { Color.clear.frame(height: 0).background(Theme.pageBackground, ignoresSafeAreaEdges: .top) }
    }

    private func deleteWorkout(_ r: CustomWorkoutRecord) {
        context.delete(r)
        try? context.save()
    }

    private func startSingle(_ loaded: LoadedRulePack) {
        running = Running(model: TrainingModel(single: loaded, recorder: recorder(for: nil), source: frameSource(), settings: trainingSettings,
                                               health: healthStore(), checkpoints: checkpoints))
    }

    private func start(_ s: HomeSuggestion, _ byId: [String: LoadedRulePack]) {
        switch s {
        case .workout(let w): prepare(w, packs: byId)
        case .single(let p): startSingle(p)
        }
    }

    /// H3: the start's questions in order (eskivs, then the reflex level), then the workout.
    private func prepare(_ w: Workout, packs: [String: LoadedRulePack]) {
        if w.choices.count == 1 {
            choiceFor = w
        } else if Self.choosesLevel(w), reflexCatalog != nil {
            levelFor = w
        } else {
            start(w, packs: packs, level: profiles.first?.reflexLevel ?? 1)
        }
    }

    private static func choosesLevel(_ w: Workout) -> Bool {
        w.blocks.contains { if case .reflex(_, .chosen, _, _, _) = $0 { true } else { false } }
    }

    private var stance: Stance { profiles.first.flatMap { Stance(rawValue: $0.stance) } ?? .orthodox }

    private func start(_ w: Workout, packs: [String: LoadedRulePack], level: Int) {
        running = Running(model: TrainingModel(workout: w, packs: packs, recorder: recorder(for: w), source: frameSource(),
                                               reflexCatalog: reflexCatalog, stance: stance, reflexLevel: level,
                                               settings: trainingSettings, health: healthStore(), checkpoints: checkpoints))
    }

    /// E4 (specs/06): a workout the app was closed in is offered for 30 minutes, then its record is closed.
    private func offerUnfinished() {
        guard running == nil, unfinished == nil, let c = checkpoints.load() else { return }
        if c.packs(from: byId) != nil, c.elapsedMs(now: Date()) <= SessionTiming.resumeOfferMs {
            unfinished = c
        } else {
            restored(c)?.finishRestored()
        }
    }

    private func goOn(_ c: SessionCheckpoint) {
        // the 30 minutes may have run out with the question on screen
        guard let model = restored(c), !model.state.isTerminal else { return }
        running = Running(model: model)
    }

    /// The saved session's model; nil, and the file gone, when the store no longer has the session.
    private func restored(_ c: SessionCheckpoint) -> TrainingModel? {
        let id = c.records.lazy.compactMap { if case .session(let id, _, _, _) = $0 { id } else { nil } }.first
        guard let id, let recorder = SessionRecorder(context: context, info: recordContext(c.workoutId.hasPrefix("single_") ? nil : c.workout),
                                                     resuming: id) else {
            checkpoints.clear()
            return nil
        }
        return TrainingModel(restoring: c, packs: byId, recorder: recorder, source: frameSource(), reflexCatalog: reflexCatalog,
                             settings: trainingSettings, health: healthStore(), checkpoints: checkpoints)
    }

    /// The picked level becomes the next suggestion (specs/11 `Profile.reflexLevel`).
    private func remember(level: Int) {
        let p = profiles.first ?? {
            let p = Profile(createdAt: Date())
            context.insert(p)
            return p
        }()
        p.reflexLevel = level
        try? context.save()
    }

    /// The profile's settings, with the weight by specs/08's order: HealthKit (≤ 90 days), then the profile.
    private var trainingSettings: TrainingSettings {
        var s = TrainingSettings(profiles.first)
        s.weightKg = estimateWeightKg
        return s
    }

    private var estimateWeightKg: Double? {
        Energy.weight(healthKit: healthWeight, profile: profiles.first?.weightKg, now: Date())
    }

    /// Apple Health when the user allowed workouts (specs/08); nil otherwise, and nothing stops.
    private func healthStore() -> HealthStore? { LiveHealthStore.canWriteWorkouts ? LiveHealthStore() : nil }

    /// The camera, or in Debug the chosen sequence file replayed on the host clock.
    private func frameSource() -> FrameSource {
        if let seq = fakeSequence { return SequenceFrameSource(sequence: seq, clock: LiveClock.shared, autoPump: true) }
        return CameraFrameSource(position: profiles.first?.camera == "back" ? .back : .front)
    }

    /// Writes the workout's records to the store (specs/11).
    private func recorder(for workout: Workout?) -> SessionRecorder { SessionRecorder(context: context, info: recordContext(workout)) }

    private func recordContext(_ workout: Workout?) -> RecordContext {
        let blocks = workout?.blocks ?? []
        return RecordContext(
            workoutVersion: nil, sport: workout?.sport ?? "muay_thai", stance: profiles.first?.stance ?? "orthodox",
            appVersion: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "",
            blockKind: { i in blocks.indices.contains(i) ? blocks[i].kind : "technique" },
            catalog: { i in
                guard blocks.indices.contains(i), case .reflex(let id, let level, _, _, _) = blocks[i] else { return nil }
                return (id, nil, level.storedLevel)
            })
    }
}

extension Workout: @retroactive Identifiable {}

/// H1's suggestion in the MVP (specs/12): the last workout again, else "Eskiv temeli" for a first workout.
enum HomeSuggestion {
    case workout(Workout)
    case single(LoadedRulePack)

    /// A ready-made workout's estimate; nil for a single move.
    var minutes: Int? {
        if case .workout(let w) = self { w.estimatedMinutes } else { nil }
    }

    var workoutId: String? {
        if case .workout(let w) = self { w.id } else { nil }
    }

    var title: String {
        switch self {
        case .workout(let w): Lang.text(w.name)
        case .single(let p): Lang.text(p.pack.name)
        }
    }

    /// The move whose figure stands beside the title.
    var figureMove: String {
        switch self {
        case .workout(let w): w.figureMove
        case .single(let p): p.pack.id
        }
    }

    /// "Diğer antrenmanlar": neither today's workout nor the reflex card's (AC-12.13).
    static func others(than today: HomeSuggestion, workouts: [Workout]) -> [Workout] {
        workouts.filter { $0.id != today.workoutId && $0.id != "refleks" }
    }

    static func pick(last: String?, workouts: [Workout], packs: [String: LoadedRulePack]) -> HomeSuggestion? {
        if let last {
            if last.hasPrefix("single_"), let p = packs[String(last.dropFirst(7))] { return .single(p) }
            if let w = workouts.first(where: { $0.id == last }) { return .workout(w) }
        }
        return workouts.first { $0.id == "eskiv_temeli" }.map { .workout($0) } ?? workouts.first.map { .workout($0) }
    }
}
