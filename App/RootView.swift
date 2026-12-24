import SoloCapture
import SoloEngine
import SoloHealth
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// H1 (specs/12): today's suggestion, reflex, the ready-made and the user's workouts, then the movement groups.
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

    struct Running: Identifiable {
        let id = UUID()
        let model: TrainingModel
    }

    var body: some SwiftUI.View {
        let byId = Dictionary(uniqueKeysWithValues: packs.map { ($0.pack.id, $0) })
        NavigationStack {
            ScrollView {
                let workouts = ExerciseCatalog.workouts(packs)
                LazyVStack(alignment: .leading, spacing: 28) {
                    // H1 (specs/12 "Görsel dil"): today, reflex, workouts, my workouts, movement groups
                    if let today = HomeSuggestion.pick(last: sessions.first?.workoutId, workouts: workouts, packs: byId) {
                        todayCard(today, byId)
                    }
                    // asked once, of a profile from before the figures (specs/04 "Sporcu figürü")
                    if let p = profiles.first, p.figure == nil {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("figure.title").font(.headline)
                            Text("figure.why").font(.caption).foregroundStyle(.secondary)
                            FigurePicker(figure: Binding(get: { p.figure }, set: { p.figure = $0; try? context.save() }))
                        }
                        .card()
                    }
                    if let reflex = workouts.first(where: { $0.id == "refleks" }) {
                        VStack(alignment: .leading, spacing: 12) {
                            SectionTitle(title: "home.reflex", symbol: "bolt.fill")
                            reflexCard(reflex, byId)
                        }
                    }
                    VStack(alignment: .leading, spacing: 12) {
                        SectionTitle(title: "list.workouts", symbol: "list.bullet.rectangle.portrait")
                        ScrollView(.horizontal, showsIndicators: false) {
                            LazyHStack(spacing: 12) {
                                ForEach(workouts, id: \.id) { w in
                                    Button { prepare(w, packs: byId) } label: { WorkoutCard(workout: w) }.buttonStyle(.plain)
                                }
                            }
                            .padding(.horizontal, 20)
                        }
                        .padding(.horizontal, -20)
                    }
                    MyWorkoutsSection(records: customWorkouts, packIds: Set(byId.keys), start: { prepare($0, packs: byId) },
                                      edit: { builder = WorkoutDraft(editing: $0) }, delete: deleteWorkout,
                                      create: { builder = WorkoutDraft() }, wizard: { showingWizard = true })
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            SectionTitle(title: "home.moves", symbol: "square.grid.2x2.fill")
                            NavigationLink { library(.all) } label: { Text("home.all \(packs.count)").font(.subheadline) }
                                .frame(minHeight: 44)
                        }
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                            ForEach(LibraryGroup.tiles(packs), id: \.group) { t in
                                NavigationLink { library(t.group) } label: { GroupTile(group: t.group, count: t.count) }.buttonStyle(.plain)
                            }
                        }
                    }
                    #if DEBUG
                    VStack(alignment: .leading, spacing: 8) {
                        Text("debug.section").font(.caption.bold()).foregroundStyle(.secondary)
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
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
            }
            .background(Theme.pageBackground)
            .fileImporter(isPresented: $pickingSequence, allowedContentTypes: [.json]) { result in
                guard case .success(let url) = result else { return }
                let scoped = url.startAccessingSecurityScopedResource()
                defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                fakeSequence = (try? Data(contentsOf: url)).flatMap { try? LandmarkSequence.parse(data: $0).get() }
            }
            .overlay {
                if packs.isEmpty { Text("list.empty") }
            }
            .navigationTitle(AppBrand.name)
            .task {
                if LiveHealthStore.isAvailable { healthWeight = await LiveHealthStore().latestBodyMass() }
            }
        }
        .fullScreenCover(item: $running) { TrainingView($0.model) }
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
                prepare(w, packs: Dictionary(uniqueKeysWithValues: packs.map { ($0.pack.id, $0) }))
            }
        }) { w in
            if let c = w.choices.first {
                TechniquePicker(choice: c, packs: Dictionary(uniqueKeysWithValues: packs.map { ($0.pack.id, $0) })) { picks in
                    // one choice per workout today (Hızlı karma); more would be asked in turn
                    resolvedChoice = try? w.resolving(picks: [picks])
                }
            }
        }
        .sheet(item: $levelFor) { w in
            if let catalog = reflexCatalog {
                LevelPicker(catalog: catalog, suggested: profiles.first?.reflexLevel ?? 1) { n in
                    remember(level: n)
                    start(w, packs: Dictionary(uniqueKeysWithValues: packs.map { ($0.pack.id, $0) }), level: n)
                }
            }
        }
        .environment(\.estimateWeightKg, estimateWeightKg)
    }

    private func library(_ group: LibraryGroup) -> MoveLibrary {
        MoveLibrary(packs: packs, start: startSingle, create: { builder = WorkoutDraft() }, group: group)
    }

    /// H1 (1): today's suggestion, large, with its start button.
    private func todayCard(_ today: HomeSuggestion, _ byId: [String: LoadedRulePack]) -> some SwiftUI.View {
        VStack(alignment: .leading, spacing: 10) {
            Label("home.today", systemImage: "sun.max.fill").font(.subheadline.weight(.semibold)).foregroundStyle(.white.opacity(0.85))
            Text(today.title).font(.largeTitle.bold()).foregroundStyle(.white).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 12) {
                Text(sessions.isEmpty ? "home.today.first" : "home.today.again").font(.callout).foregroundStyle(.white.opacity(0.85))
                if let minutes = today.minutes {
                    Label("list.workout.minutes \(minutes)", systemImage: "clock").font(.callout).foregroundStyle(.white.opacity(0.85))
                }
            }
            Button { start(today, byId) } label: { Label("home.start", systemImage: "play.fill") }
                .buttonStyle(TodayButtonStyle())
                .padding(.top, 4)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LinearGradient(colors: [Theme.accent, Theme.accentDeep], startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: .rect(cornerRadius: Theme.cornerRadius))
    }

    /// H1 (2): the last median RT large, then the start (the level picker, H3).
    private func reflexCard(_ reflex: Workout, _ byId: [String: LoadedRulePack]) -> some SwiftUI.View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(Lang.text(reflex.name)).font(.headline)
                if let rt = lastReflexMedianMs {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text("\(rt)").font(.system(.largeTitle, design: .rounded).weight(.bold)).foregroundStyle(Theme.accent).monospacedDigit()
                        Text("home.reflex.ms").font(.callout).foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                    Text("home.reflex.last").font(.caption).foregroundStyle(.secondary)
                } else {
                    Text("list.workout.minutes \(reflex.estimatedMinutes)").font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)
            Button { prepare(reflex, packs: byId) } label: { Label("home.start", systemImage: "play.fill") }
                .buttonStyle(AccentButtonStyle())
        }
        .card()
    }

    private func deleteWorkout(_ r: CustomWorkoutRecord) {
        context.delete(r)
        try? context.save()
    }

    private func startSingle(_ loaded: LoadedRulePack) {
        running = Running(model: TrainingModel(single: loaded, recorder: recorder(for: nil), source: frameSource(), settings: trainingSettings,
                                               health: healthStore()))
    }

    private func start(_ s: HomeSuggestion, _ byId: [String: LoadedRulePack]) {
        switch s {
        case .workout(let w): prepare(w, packs: byId)
        case .single(let p): startSingle(p)
        }
    }

    /// The last reflex set's median reaction time (H1 reflex card).
    private var lastReflexMedianMs: Int? { ProgressStats.lastReflex(sessions)?.medianMs }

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
                                               settings: trainingSettings, health: healthStore()))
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
    private func recorder(for workout: Workout?) -> SessionRecorder {
        let blocks = workout?.blocks ?? []
        let info = RecordContext(
            workoutVersion: nil, sport: workout?.sport ?? "muay_thai", stance: profiles.first?.stance ?? "orthodox",
            appVersion: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "",
            blockKind: { i in blocks.indices.contains(i) ? blocks[i].kind : "technique" },
            catalog: { i in
                guard blocks.indices.contains(i), case .reflex(let id, let level, _, _, _) = blocks[i] else { return nil }
                return (id, nil, level.storedLevel)
            })
        return SessionRecorder(context: context, info: info)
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

    var title: String {
        switch self {
        case .workout(let w): Lang.text(w.name)
        case .single(let p): Lang.text(p.pack.name)
        }
    }

    static func pick(last: String?, workouts: [Workout], packs: [String: LoadedRulePack]) -> HomeSuggestion? {
        if let last {
            if last.hasPrefix("single_"), let p = packs[String(last.dropFirst(7))] { return .single(p) }
            if let w = workouts.first(where: { $0.id == last }) { return .workout(w) }
        }
        return workouts.first { $0.id == "eskiv_temeli" }.map { .workout($0) } ?? workouts.first.map { .workout($0) }
    }
}

/// White capsule on the today card's accent background.
private struct TodayButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some SwiftUI.View {
        configuration.label
            .font(.headline)
            .foregroundStyle(Theme.accentDeep)
            .padding(.horizontal, 22)
            .frame(minHeight: 44)
            .background(.white.opacity(configuration.isPressed ? 0.8 : 1), in: .capsule)
    }
}

/// A movement group's tile (specs/12 H1): icon, name, how many moves.
struct GroupTile: SwiftUI.View {
    let group: LibraryGroup
    let count: Int

    var body: some SwiftUI.View {
        HStack(spacing: 12) {
            Image(systemName: group.symbol).font(.title2).foregroundStyle(Theme.accent).frame(width: 32).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(group.title).font(.headline).fixedSize(horizontal: false, vertical: true)
                Text("mine.moves \(count)").font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: 76, maxHeight: .infinity, alignment: .leading)
        .background(Theme.cardSurface, in: .rect(cornerRadius: Theme.cornerRadius))
        .contentShape(.rect(cornerRadius: Theme.cornerRadius))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}

/// A ready-made workout's card: name, minutes and blocks.
struct WorkoutCard: SwiftUI.View {
    let workout: Workout

    var body: some SwiftUI.View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: Self.symbol(workout.id)).font(.title2).foregroundStyle(Theme.accent).accessibilityHidden(true)
            Text(Lang.text(workout.name)).font(.headline).lineLimit(2).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            HStack(spacing: 10) {
                Label("list.workout.minutes \(workout.estimatedMinutes)", systemImage: "clock")
                Label("home.blocks \(workout.blocks.count)", systemImage: "square.stack")
            }
            .font(.caption).foregroundStyle(.secondary)
        }
        .padding(14)
        .frame(width: 200, alignment: .leading)
        .frame(minHeight: 130, maxHeight: .infinity, alignment: .leading)
        .background(Theme.cardSurface, in: .rect(cornerRadius: Theme.cornerRadius))
        .contentShape(.rect(cornerRadius: Theme.cornerRadius))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }

    static func symbol(_ id: String) -> String {
        switch id {
        case "eskiv_temeli": "figure.boxing"
        case "refleks": "bolt.fill"
        case "yorgun_refleks": "bolt.heart.fill"
        case "kondisyon": "flame.fill"
        case "hizli_karma": "shuffle"
        default: "figure.mixed.cardio"
        }
    }
}
