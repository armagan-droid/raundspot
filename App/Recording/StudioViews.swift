// Movement Studio, Beta only (specs/09 "Hareket Stüdyosu", specs/12 X8–X9). Compiled with recording mode;
// the drafts open only here: ExerciseCatalog never loads them.
#if RECORDING_MODE
import SoloEngine
import SoloRecording
import SwiftUI

enum StudioFeature {
    /// `Studio/` beside the recordings, with the same protection (specs/09 "Depolama ve sınırlar").
    @MainActor static let store: StudioStore? = {
        guard let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("Studio", isDirectory: true) else { return nil }
        return try? StudioStore(root: dir)
    }()

    static func errorKey(_ e: StudioError) -> LocalizedStringKey {
        switch e {
        case .unmarked: "studio.error.unmarked"
        case .tooFewValid(let n): "studio.error.too_few \(n)"
        case .indistinct: "studio.error.indistinct"
        case .invalidDraft: "studio.error.invalid"
        }
    }

    static func metricKey(_ id: String) -> LocalizedStringKey { LocalizedStringKey("studio.metric." + id) }
    static func warningKey(_ w: SuggestWarning) -> LocalizedStringKey { LocalizedStringKey("studio.warning." + w.rawValue) }
}

/// X8: the drafts and a new movement.
struct StudioHome: SwiftUI.View {
    let lib: RecordingLibrary
    @State private var refresh = 0
    @State private var name = ""
    @State private var view: CameraView = .side
    @State private var posture: Posture = .standing

    var body: some SwiftUI.View {
        Form {
            if let store = StudioFeature.store {
                Section("studio.drafts") {
                    let defs = store.definitions()
                    if defs.isEmpty { Text("studio.drafts.none").foregroundStyle(.secondary) }
                    ForEach(defs) { d in
                        NavigationLink { StudioDraftView(lib: lib, store: store, definition: d) { refresh += 1 } } label: { row(store, d) }
                    }
                }
                Section {
                    TextField("studio.name", text: $name)
                    Picker("studio.view", selection: $view) {
                        Text("studio.view.side").tag(CameraView.side)
                        Text("studio.view.front").tag(CameraView.front)
                    }
                    Picker("studio.posture", selection: $posture) {
                        Text("studio.posture.standing").tag(Posture.standing)
                        Text("studio.posture.horizontal").tag(Posture.horizontal)
                    }
                    Button("studio.create") {
                        let taken = Set(ExerciseCatalog.load().map(\.pack.id))
                        _ = try? store.create(name: name, view: view, posture: posture, at: Date(), taken: taken)
                        name = ""
                        refresh += 1
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                } header: { Text("studio.new") } footer: { Text("studio.new.footer") }
            }
        }
        .id(refresh)
        .navigationTitle(Text("studio.title"))
    }

    private func row(_ store: StudioStore, _ d: StudioStore.Definition) -> some SwiftUI.View {
        let counts = store.markCounts(d.id, in: lib)
        return VStack(alignment: .leading, spacing: 2) {
            Text(d.name).font(.headline)
            HStack(spacing: 6) {
                Text(d.cameraView == .side ? "studio.view.side" : "studio.view.front")
                Text("·")
                Text("studio.counts \(store.recordings(d.id, in: lib).count) \(counts.valid)")
                Text("·")
                Text(store.draft(d.id) == nil ? "studio.draft.none" : "studio.draft.ready")
            }
            .font(.caption).foregroundStyle(.secondary)
        }
    }
}

/// X9: one movement's recordings, recording, building, trying, sharing and deleting its draft.
struct StudioDraftView: SwiftUI.View {
    let lib: RecordingLibrary
    let store: StudioStore
    let definition: StudioStore.Definition
    let changed: () -> Void
    @State private var participant = ""
    @State private var running: TrainingModel?
    @State private var result: StudioResult?
    @State private var error: StudioError?
    @State private var building = false
    @State private var shareURLs: [URL] = []
    @State private var confirmDelete = false
    @State private var refresh = 0
    @Environment(\.dismiss) private var dismiss

    private var id: String { definition.id }

    var body: some SwiftUI.View {
        Form {
            recordingsSection
            recordSection
            buildSection
            if let pack = store.draft(id) {
                draftSection(pack)
                if let loaded = try? RulePackLoader.load(pack, capabilities: .vision19TwoD).get() {
                    StudioDemoSection(lib: lib, store: store, definition: definition, loaded: loaded) { refresh += 1; changed() }
                }
            }
            Section { Button("studio.delete", role: .destructive) { confirmDelete = true } } footer: { Text("studio.delete.footer") }
        }
        .id(refresh)
        .navigationTitle(Text(definition.name))
        .confirmationDialog("studio.delete", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("studio.delete", role: .destructive) {
                try? store.delete(id)
                changed()
                dismiss()
            }
        }
        .fullScreenCover(item: Binding(get: { running.map(RecordingHome.RunningBox.init) }, set: {
            running = $0?.model
            if $0 == nil { refresh += 1 }
        })) { TrainingView($0.model) }
    }

    private var recordingsSection: some SwiftUI.View {
        Section {
            let recs = store.recordings(id, in: lib)
            if recs.isEmpty { Text("studio.recordings.none").foregroundStyle(.secondary) }
            ForEach(recs, id: \.meta.recordingId) { p in
                NavigationLink { PlaybackView(package: p) } label: {
                    HStack {
                        Text(p.meta.createdAt, style: .time)
                        Spacer()
                        Text("studio.marks \(RecordingMarks.load(p.url).count)").font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        } header: { Text("studio.recordings") } footer: { Text("studio.recordings.footer") }
    }

    private var recordSection: some SwiftUI.View {
        let allowed = lib.participants.map(\.code).filter(lib.canRecord)
        return Section {
            Picker("rec.participant", selection: $participant) {
                Text("rec.participant.none").tag("")
                ForEach(allowed, id: \.self) { Text($0).tag($0) }
            }
            Button("studio.record") { record() }.disabled(!allowed.contains(participant))
        } footer: { Text("studio.record.footer") }
    }

    private var buildSection: some SwiftUI.View {
        Section {
            Button {
                build()
            } label: {
                HStack {
                    Text("studio.build")
                    if building { Spacer(); ProgressView() }
                }
            }
            .disabled(building || store.recordings(id, in: lib).isEmpty)
            if let error { Text(StudioFeature.errorKey(error)).foregroundStyle(.red) }
            if let result {
                LabeledContent("studio.result.metric") { Text(StudioFeature.metricKey(result.metric)) }
                LabeledContent("studio.result.accuracy",
                               value: result.suggestion.suggested.countAccuracy.formatted(.percent.precision(.fractionLength(0))))
                ForEach(Array(result.ranking.prefix(3).enumerated()), id: \.offset) { _, s in
                    LabeledContent { Text(s.score.formatted(.number.precision(.fractionLength(1)))) } label: {
                        Text(StudioFeature.metricKey(s.metric)).font(.callout)
                    }
                }
                ForEach(result.suggestion.warningKinds, id: \.self) { w in
                    Label(StudioFeature.warningKey(w), systemImage: "exclamationmark.triangle").font(.callout)
                }
            }
        } footer: { Text("studio.build.footer") }
    }

    private func draftSection(_ pack: JSONValue) -> some SwiftUI.View {
        Section("studio.draft") {
            if let loaded = try? RulePackLoader.load(pack, capabilities: .vision19TwoD).get() {
                LabeledContent("studio.result.metric") { Text(StudioFeature.metricKey(loaded.pack.rep?.metric ?? "")) }
                Button("studio.try") {
                    let model = TrainingModel(single: loaded, source: CameraFrameSource())
                    if let demo = store.demo(id) { model.extraDemos[id] = demo }  // S1 and T1 show the draft's demo
                    running = model
                }
            }
            if shareURLs.isEmpty {
                Button("studio.share.make") {
                    let dir = FileManager.default.temporaryDirectory.appendingPathComponent("studio-\(id)", isDirectory: true)
                    try? FileManager.default.removeItem(at: dir)
                    shareURLs = (try? store.shareFiles(id, in: lib, to: dir)) ?? []
                }
            } else {
                ShareLink(items: shareURLs) { Label("studio.share", systemImage: "square.and.arrow.up") }
            }
            Text("studio.share.footer").font(.caption).foregroundStyle(.secondary)
        }
    }

    /// X4 with the placeholder: no counting, no form cues (specs/09 "Akış" 2).
    private func record() {
        guard let json = try? JSONValue.parse(Data(StudioStore.placeholderText(definition).utf8)),
              let pack = try? RulePackLoader.load(json, capabilities: .vision19TwoD).get() else { return }
        running = RecordingFeature.technique(lib, participant: participant, pack: pack, templateText: StudioStore.placeholderText(definition))
    }

    private func build() {
        let seqs = store.sequences(id, in: lib)
        let d = definition
        building = true
        error = nil
        Task {
            let outcome = await Task.detached { () -> Result<StudioResult, StudioError> in
                do throws(StudioError) {
                    return .success(try Studio.build(id: d.id, name: d.name, view: d.cameraView, posture: d.bodyPosture, sequences: seqs))
                } catch { return .failure(error) }
            }.value
            building = false
            switch outcome {
            case .success(let r):
                result = r
                try? store.saveDraft(r.pack, for: id)  // rebuilding replaces the draft (specs/09 "Akış" 4)
                shareURLs = []
                changed()
            case .failure(let e):
                result = nil
                error = e
            }
        }
    }
}
#endif
