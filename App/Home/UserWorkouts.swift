import Foundation
import SoloEngine
import SwiftData
import SwiftUI

// specs/06 Bölüm 5, specs/12 H6–H8: the user's own workouts, built from the
// library or made by the wizard, stored as ready-made workout JSON
// (specs/11 `CustomWorkout`).

enum UserWorkoutLibrary {
    /// The moves that need equipment (specs/04).
    static func equipment(_ packs: [LoadedRulePack]) -> [String: Equipment.Kind] {
        Dictionary(uniqueKeysWithValues: packs.compactMap { p in p.pack.equipment.map { (p.pack.id, $0.kind) } })
    }

    /// Every loaded template's block kind (technique, reps, hold).
    static func kinds(_ packs: [LoadedRulePack]) -> [String: UserWorkoutItem.Kind] {
        Dictionary(uniqueKeysWithValues: packs.map {
            ($0.pack.id, UserWorkout.kind(isTechnique: ExerciseCatalog.techniqueIds.contains($0.pack.id), isHold: $0.isHold))
        })
    }

    /// The standard warm-up and cool-down: those of the "Kondisyon" workout (specs/06 Bölüm 5).
    static func standardSteps(_ workouts: [Workout] = ExerciseCatalog.workouts(ExerciseCatalog.load())) -> (warmup: [GuidedStep], cooldown: [GuidedStep]) {
        guard let k = workouts.first(where: { $0.id == "kondisyon" }),
              case .warmup(let w) = k.blocks.first, case .guided(let c) = k.blocks.last else { return ([], []) }
        return (w, c)
    }

    static func workout(_ r: CustomWorkoutRecord) -> Workout? {
        (try? JSONValue.parse(String(decoding: r.workoutJSON, as: UTF8.self))).flatMap { try? Workout.parse($0) }
    }

    /// A workout whose every move still has its template; otherwise it cannot start (specs/06 Bölüm 5).
    static func isStartable(_ w: Workout, packs: Set<String>) -> Bool {
        w.blocks.allSatisfy { $0.exerciseId.map(packs.contains) ?? true }
    }

    static func usesLowImpactWarmup(_ w: Workout) -> Bool {
        if case .warmup(let s) = w.blocks.first { s.contains { $0.textKey == UserWorkout.marchStep } } else { false }
    }

    /// "Antrenmanım N": the first number no saved workout uses.
    static func defaultName(taken: [String]) -> String {
        var n = taken.count + 1
        while taken.contains(String(localized: "builder.default_name \(n)")) { n += 1 }
        return String(localized: "builder.default_name \(n)")
    }

    /// Validates, builds and stores the draft; returns the record (new or updated).
    @MainActor @discardableResult
    static func save(_ draft: WorkoutDraft, packs: [LoadedRulePack], context: ModelContext, now: Date = Date()) throws -> CustomWorkoutRecord {
        let taken = (try? context.fetch(FetchDescriptor<CustomWorkoutRecord>()))?.filter { $0.id != draft.editing?.id }.map(\.name) ?? []
        let name = draft.trimmedName.isEmpty ? defaultName(taken: taken) : draft.trimmedName
        let record = draft.editing ?? CustomWorkoutRecord(createdAt: now, name: name, source: draft.source, workoutJSON: Data())
        let steps = standardSteps()
        let w = try UserWorkout.build(id: "user_" + record.id.uuidString.lowercased(), name: name, items: draft.items, warmup: steps.warmup,
                                      cooldown: steps.cooldown, lowImpact: draft.lowImpact, kinds: kinds(packs))
        record.workoutJSON = Data(try w.json().serialized().utf8)
        record.name = name
        record.updatedAt = now
        if draft.editing == nil { context.insert(record) }
        try context.save()
        return record
    }
}

/// H6's state: the name, the moves in order, and the record being edited.
@MainActor @Observable final class WorkoutDraft: Identifiable {
    let id = UUID()
    var name: String
    var items: [UserWorkoutItem]
    var lowImpact: Bool
    var source: String
    let editing: CustomWorkoutRecord?

    init(name: String = "", items: [UserWorkoutItem] = [], lowImpact: Bool = false, source: String = "builder", editing: CustomWorkoutRecord? = nil) {
        self.name = name
        self.items = items
        self.lowImpact = lowImpact
        self.source = source
        self.editing = editing
    }

    convenience init?(editing r: CustomWorkoutRecord) {
        guard let w = UserWorkoutLibrary.workout(r), let items = UserWorkout.items(of: w) else { return nil }
        self.init(name: r.name, items: items, lowImpact: UserWorkoutLibrary.usesLowImpactWarmup(w), source: r.source, editing: r)
    }

    var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// H5's picks, appended in the order they were ticked, with the builder's defaults (AC-12.11).
    func add(_ ids: [String], kinds: [String: UserWorkoutItem.Kind]) {
        for id in ids {
            guard let k = kinds[id], items.count < UserWorkoutLimits.moves.upperBound else { continue }
            items.append(.defaults(id, kind: k))
        }
    }

    func issues(kinds: [String: UserWorkoutItem.Kind]) -> [UserWorkoutIssue] {
        // an empty name gets the default at save
        UserWorkout.issues(name: trimmedName.isEmpty ? "-" : trimmedName, items: items, kinds: kinds)
    }

    func estimatedMinutes(_ steps: (warmup: [GuidedStep], cooldown: [GuidedStep])) -> Int {
        UserWorkout.estimatedMinutes([.warmup(steps: steps.warmup)] + items.map { item in
            switch item.kind {
            case .technique: Block.technique(exerciseId: item.exerciseId, sets: item.sets, reps: item.reps ?? 0, restSec: item.restSec, mode: .lenient)
            case .reps, .hold: Block.conditioning(exerciseId: item.exerciseId, sets: item.sets, reps: item.reps, durationSec: item.holdSec,
                                                  restSec: item.restSec, mode: .lenient)
            }
        } + [.guided(steps: steps.cooldown)])
    }
}

// MARK: - H8

/// H1's "Antrenmanlarım" section (specs/12 H8).
struct MyWorkoutsSection: SwiftUI.View {
    let records: [CustomWorkoutRecord]
    let packIds: Set<String>
    let start: (Workout) -> Void
    let edit: (CustomWorkoutRecord) -> Void
    let delete: (CustomWorkoutRecord) -> Void
    let create: () -> Void
    let wizard: () -> Void
    @State private var deleting: CustomWorkoutRecord?

    var body: some SwiftUI.View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(title: "mine.title")
            if records.isEmpty {
                Text("mine.empty").font(.callout).foregroundStyle(Theme.muted)
            }
            ForEach(records) { r in
                let w = UserWorkoutLibrary.workout(r)
                let startable = w.map { UserWorkoutLibrary.isStartable($0, packs: packIds) } ?? false
                Button { if let w, startable { start(w) } } label: { MyWorkoutRow(record: r, workout: w, startable: startable) }
                    .buttonStyle(.plain)
                    .contextMenu {
                        Button { edit(r) } label: { Label("mine.edit", systemImage: "pencil") }
                        Button(role: .destructive) { deleting = r } label: { Label("mine.delete", systemImage: "trash") }
                    }
                    .accessibilityAction(named: Text("mine.edit")) { edit(r) }
                    .accessibilityAction(named: Text("mine.delete")) { deleting = r }
                Divider().overlay(Theme.line)
            }
            HStack(spacing: 10) {
                Button(action: create) { Label("mine.create", systemImage: "plus") }.buttonStyle(QuietButtonStyle(wide: true))
                Button(action: wizard) { Label("mine.wizard", systemImage: "wand.and.stars") }.buttonStyle(QuietButtonStyle(wide: true))
            }
        }
        .confirmationDialog("mine.delete.confirm", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
                            titleVisibility: .visible) {
            Button("mine.delete", role: .destructive) {
                if let r = deleting { delete(r) }
                deleting = nil
            }
        }
    }
}

struct MyWorkoutRow: SwiftUI.View {
    let record: CustomWorkoutRecord
    let workout: Workout?
    let startable: Bool

    var body: some SwiftUI.View {
        VStack(alignment: .leading, spacing: 4) {
            WorkoutRow(name: record.name, move: workout?.figureMove, dimmed: !startable) {
                if let w = workout {
                    Text("list.workout.minutes \(w.estimatedMinutes)")
                    Text("mine.moves \(max(0, w.blocks.count - 2))")
                }
                if record.source == "wizard" { Image(systemName: "wand.and.stars").accessibilityHidden(true) }
            }
            if !startable { Text("mine.missing").font(.caption).foregroundStyle(Theme.warningText) }
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - H6

struct WorkoutBuilderView: SwiftUI.View {
    @Bindable var draft: WorkoutDraft
    let packs: [LoadedRulePack]
    let onSave: () -> Void
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var picking = false
    @State private var failed = false
    private let steps = UserWorkoutLibrary.standardSteps()

    private var kinds: [String: UserWorkoutItem.Kind] { UserWorkoutLibrary.kinds(packs) }
    private var byId: [String: LoadedRulePack] { Dictionary(uniqueKeysWithValues: packs.map { ($0.pack.id, $0) }) }

    var body: some SwiftUI.View {
        let issues = draft.issues(kinds: kinds)
        NavigationStack {
            List { Group {
                Section("builder.name") {
                    TextField("builder.name.placeholder", text: $draft.name)
                        .textInputAutocapitalization(.sentences)
                }
                Section {
                    FixedRow(title: "builder.warmup", symbol: "figure.cooldown")
                    // by position: the same move may be in the list twice
                    ForEach(draft.items.indices, id: \.self) { i in
                        let item = draft.items[i]
                        NavigationLink {
                            BuilderItemEditor(item: $draft.items[i], name: byId[item.exerciseId].map { Lang.text($0.pack.name) } ?? item.exerciseId)
                        } label: {
                            BuilderRow(item: item, loaded: byId[item.exerciseId])
                        }
                    }
                    .onMove { draft.items.move(fromOffsets: $0, toOffset: $1) }
                    .onDelete { draft.items.remove(atOffsets: $0) }
                    Button { picking = true } label: { Label("builder.add", systemImage: "plus.circle.fill") }
                        .disabled(draft.items.count >= UserWorkoutLimits.moves.upperBound)
                    FixedRow(title: "builder.cooldown", symbol: "wind")
                } footer: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("builder.estimate \(draft.estimatedMinutes(steps))")
                        if let reason = Self.reason(issues) { Text(reason).foregroundStyle(Theme.warningText) }
                    }
                }
            }.listRowBackground(Theme.cardSurface) }
            .themedPage()
            .environment(\.editMode, .constant(.active))
            .navigationTitle(Text("builder.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("training.cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("builder.save") {
                        do {
                            try UserWorkoutLibrary.save(draft, packs: packs, context: context)
                            onSave()
                            dismiss()
                        } catch {
                            failed = true
                        }
                    }
                    .disabled(!issues.isEmpty)
                }
            }
            .sheet(isPresented: $picking) {
                NavigationStack {
                    MoveLibrary(packs: packs, start: { _ in }, picking: { ids in
                        draft.add(ids, kinds: kinds)
                        picking = false
                    }, pickLimit: UserWorkoutLimits.moves.upperBound - draft.items.count)
                    .toolbar { ToolbarItem(placement: .cancellationAction) { Button("training.cancel") { picking = false } } }
                }
            }
            .alert("builder.failed", isPresented: $failed) { Button("training.close", role: .cancel) {} }
        }
    }

    /// Why "Kaydet" is off, in one line.
    static func reason(_ issues: [UserWorkoutIssue]) -> LocalizedStringKey? {
        guard let first = issues.first else { return nil }
        switch first.code {
        case .moveCount: return "builder.invalid.moves"
        case .name: return "builder.invalid.name"
        case .unknownExercise: return "mine.missing"
        default: return "builder.invalid.values"
        }
    }
}

private struct FixedRow: SwiftUI.View {
    let title: LocalizedStringKey
    let symbol: String
    var body: some SwiftUI.View {
        Label(title, systemImage: symbol).foregroundStyle(.secondary)
            .moveDisabled(true).deleteDisabled(true)
    }
}

struct BuilderRow: SwiftUI.View {
    let item: UserWorkoutItem
    let loaded: LoadedRulePack?

    var body: some SwiftUI.View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 8).fill(Theme.quietSurface)
                MoveFigure(id: item.exerciseId).padding(3)
            }
            .frame(width: 44, height: 44)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(loaded.map { Lang.text($0.pack.name) } ?? item.exerciseId).font(.headline)
                    if ExerciseCatalog.trial.contains(item.exerciseId) { Pill(text: "list.trial", color: Theme.warning) }
                }
                HStack(spacing: 8) {
                    if item.kind == .hold {
                        Text("builder.sets_hold \(item.sets) \(item.holdSec ?? 0)")
                    } else {
                        Text("builder.sets_reps \(item.sets) \(item.reps ?? 0)")
                    }
                    Text("builder.rest \(item.restSec)")
                }
                .font(.caption).foregroundStyle(.secondary)
                MoveEnergyLabel(exerciseId: item.exerciseId)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

struct BuilderItemEditor: SwiftUI.View {
    @Binding var item: UserWorkoutItem
    let name: String

    var body: some SwiftUI.View {
        Form { Group {
            Stepper(value: $item.sets, in: UserWorkoutLimits.sets) { LabeledContent("builder.sets", value: "\(item.sets)") }
            if item.kind == .hold {
                Stepper(value: Binding(get: { item.holdSec ?? 30 }, set: { item.holdSec = $0 }), in: UserWorkoutLimits.holdSec,
                        step: UserWorkoutLimits.holdStep) {
                    LabeledContent("builder.hold", value: "\(item.holdSec ?? 30)")
                }
            } else {
                Stepper(value: Binding(get: { item.reps ?? 10 }, set: { item.reps = $0 }), in: UserWorkoutLimits.reps) {
                    LabeledContent("builder.reps", value: "\(item.reps ?? 10)")
                }
            }
            Stepper(value: $item.restSec, in: UserWorkoutLimits.restSec, step: UserWorkoutLimits.restStep) {
                LabeledContent("builder.rest_label", value: "\(item.restSec)")
            }
        }.listRowBackground(Theme.cardSurface) }
        .themedPage()
        .navigationTitle(name)
    }
}

// MARK: - H7

/// The wizard's steps (specs/12 H7): body, level, focus, minutes, then the preview.
struct WorkoutWizardView: SwiftUI.View {
    let packs: [LoadedRulePack]
    let profile: Profile?
    let healthWeightKg: Double?
    /// "Düzenle": the generated workout goes to H6.
    let edit: (WorkoutDraft) -> Void
    let onSave: () -> Void
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var step = 0
    @State private var height: Double?
    @State private var weight: Double?
    @State private var weightFromHealth = false
    @State private var level: WizardLevel = .beginner
    @State private var focus: WizardFocus = .fullBody
    @State private var equipment: Set<Equipment.Kind> = []
    @State private var minutes = 20
    @State private var seed = UInt64.random(in: 0...UInt64.max)
    @State private var failed = false

    private static let config: WizardConfig? = {
        guard let url = Bundle.main.url(forResource: "wizard", withExtension: "json", subdirectory: "exercises/programs"),
              let json = try? JSONValue.parse(contentsOf: url) else { return nil }
        return try? WizardConfig.parse(json)
    }()

    private var input: WizardInput {
        WizardInput(heightCm: height ?? 0, weightKg: weight ?? 0, level: level, focus: focus, minutes: minutes, equipment: equipment)
    }

    var body: some SwiftUI.View {
        NavigationStack {
            Form { Group {
                switch step {
                case 0: bodyStep
                case 1: choiceStep("wizard.level", WizardLevel.allCases, $level) { Text(Self.title($0)) }
                case 2: choiceStep("wizard.focus", WizardFocus.allCases, $focus) { Text(Self.title($0)) }
                case 3: equipmentStep
                case 4: choiceStep("wizard.minutes", WizardInput.durations, $minutes) { Text("list.workout.minutes \($0)") }
                default: preview
                }
            }.listRowBackground(Theme.cardSurface) }
            .themedPage()
            .navigationTitle(Text("wizard.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("training.cancel") { dismiss() } }
                if step > 0 {
                    ToolbarItem(placement: .bottomBar) { Button("onboarding.back") { step -= 1 } }
                }
                if step < 5 {
                    ToolbarItem(placement: .confirmationAction) {
                        Button(step == 4 ? "wizard.create" : "onboarding.next") { step += 1 }
                            .disabled(step == 0 && !input.isValid)
                    }
                }
            }
            .alert("builder.failed", isPresented: $failed) { Button("training.close", role: .cancel) {} }
            .onAppear {
                height = height ?? profile?.heightCm
                if weight == nil {
                    if let w = profile?.weightKg { weight = w } else if let w = healthWeightKg { weight = w; weightFromHealth = true }
                }
                equipment = Set((profile?.equipment ?? []).compactMap(Equipment.Kind.init))
                level = profile.flatMap { WizardLevel(rawValue: $0.level) } ?? .beginner
            }
        }
    }

    @ViewBuilder private var bodyStep: some SwiftUI.View {
        Section {
            LabeledContent("wizard.height") {
                TextField("wizard.height", value: $height, format: .number.precision(.fractionLength(0...1)))
                    .keyboardType(.decimalPad).multilineTextAlignment(.trailing)
            }
            LabeledContent("wizard.weight") {
                TextField("wizard.weight", value: Binding(get: { weight }, set: { weight = $0; weightFromHealth = false }),
                          format: .number.precision(.fractionLength(0...1)))
                    .keyboardType(.decimalPad).multilineTextAlignment(.trailing)
            }
            if weightFromHealth { Text("wizard.weight.health").font(.caption).foregroundStyle(.secondary) }
        } footer: {
            if !input.isValid, height != nil || weight != nil { Text("wizard.invalid").foregroundStyle(Theme.warningText) }
        }
        if input.isValid {
            Section {
                Text("wizard.bmi \(input.bmi.formatted(.number.precision(.fractionLength(1))))").font(.title3.bold())
                Text("wizard.bmi.note").font(.callout)
                Text("settings.medical").font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    /// Any number of them; none is a bodyweight workout (specs/06, AC-6.18).
    private var equipmentStep: some SwiftUI.View {
        Section {
            ForEach(Equipment.Kind.allCases, id: \.self) { k in
                Toggle(LocalizedStringKey("equipment." + k.rawValue), isOn: Binding(get: { equipment.contains(k) }, set: { on in
                    if on { equipment.insert(k) } else { equipment.remove(k) }
                }))
            }
        } header: { Text("equipment.title") } footer: { Text("wizard.equipment.note") }
    }

    private func choiceStep<T: Hashable, L: SwiftUI.View>(_ title: LocalizedStringKey, _ values: [T], _ selection: Binding<T>,
                                                       label: @escaping (T) -> L) -> some SwiftUI.View {
        Section(title) {
            ForEach(values, id: \.self) { v in
                Button { selection.wrappedValue = v } label: {
                    HStack {
                        label(v).foregroundStyle(.primary)
                        Spacer()
                        if selection.wrappedValue == v { Image(systemName: "checkmark").foregroundStyle(Theme.accentText) }
                    }
                }
                .accessibilityAddTraits(selection.wrappedValue == v ? .isSelected : [])
            }
        }
    }

    private var generated: Workout? {
        guard let config = Self.config, input.isValid else { return nil }
        let steps = UserWorkoutLibrary.standardSteps()
        return try? WorkoutWizard.generate(input, config: config, kinds: UserWorkoutLibrary.kinds(packs), excluded: ExerciseCatalog.trial,
                                           equipment: UserWorkoutLibrary.equipment(packs),
                                           warmup: steps.warmup, cooldown: steps.cooldown, seed: seed, id: "user_wizard",
                                           name: String(localized: "wizard.name \(String(localized: Self.title(focus))) \(minutes)"))
    }

    @ViewBuilder private var preview: some SwiftUI.View {
        if let w = generated, let items = UserWorkout.items(of: w) {
            let byId = Dictionary(uniqueKeysWithValues: packs.map { ($0.pack.id, $0) })
            Section {
                Text(Lang.text(w.name)).font(.headline)
                Label("builder.estimate \(w.estimatedMinutes)", systemImage: "clock")
                if WorkoutWizard.impact(bmi: input.bmi) != .normal { Text("wizard.low_impact").font(.caption).foregroundStyle(.secondary) }
            }
            Section {
                Label("builder.warmup", systemImage: "figure.cooldown").foregroundStyle(.secondary)
                ForEach(Array(items.enumerated()), id: \.offset) { _, item in BuilderRow(item: item, loaded: byId[item.exerciseId]) }
                    .environment(\.estimateWeightKg, weight)
                Label("builder.cooldown", systemImage: "wind").foregroundStyle(.secondary)
            }
            Section {
                Button { seed = UInt64.random(in: 0...UInt64.max) } label: { Label("wizard.again", systemImage: "arrow.triangle.2.circlepath") }
                Button {
                    rememberBody()
                    edit(draft(w, items))
                } label: { Label("mine.edit", systemImage: "pencil") }
                Button {
                    do {
                        try UserWorkoutLibrary.save(draft(w, items), packs: packs, context: context)
                        rememberBody()
                        onSave()
                        dismiss()
                    } catch {
                        failed = true
                    }
                } label: { Label("builder.save", systemImage: "checkmark.circle.fill") }
            } footer: {
                Text("settings.medical")
            }
        }
    }

    private func draft(_ w: Workout, _ items: [UserWorkoutItem]) -> WorkoutDraft {
        WorkoutDraft(name: Lang.text(w.name), items: items, lowImpact: WorkoutWizard.impact(bmi: input.bmi) == .low, source: "wizard")
    }

    /// Height and a hand-entered weight go to the profile; a HealthKit weight is never stored (specs/08, 06 Bölüm 5).
    private func rememberBody() {
        let p = profile ?? {
            let p = Profile(createdAt: Date())
            context.insert(p)
            return p
        }()
        p.heightCm = height
        if !weightFromHealth { p.weightKg = weight }
        p.equipment = equipment.map(\.rawValue).sorted()
        try? context.save()
    }

    static func title(_ l: WizardLevel) -> LocalizedStringResource {
        switch l {
        case .beginner: "wizard.level.beginner"
        case .intermediate: "wizard.level.intermediate"
        case .advanced: "wizard.level.advanced"
        }
    }

    static func title(_ f: WizardFocus) -> LocalizedStringResource {
        switch f {
        case .fullBody: "wizard.focus.full_body"
        case .lower: "wizard.focus.lower"
        case .upperCore: "wizard.focus.upper_core"
        case .cardio: "wizard.focus.cardio"
        }
    }
}
