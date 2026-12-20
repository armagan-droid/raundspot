// Movement Studio demo, Beta only (specs/09 "Gösterim", specs/12 X9 and X10).
#if RECORDING_MODE
import SoloEngine
import SoloRecording
import SwiftUI

/// X9's demo section: preview, extract or edit, whether the draft counts it.
struct StudioDemoSection: SwiftUI.View {
    let lib: RecordingLibrary
    let store: StudioStore
    let definition: StudioStore.Definition
    let loaded: LoadedRulePack
    let changed: () -> Void
    @State private var working = false
    @State private var failed = false

    var body: some SwiftUI.View {
        Section {
            if let demo = store.demo(definition.id) {
                DemoPanel(demo: demo, guides: demo.guides(loaded), mirrored: true, showsExtra: false)
                    .frame(height: 180)
                    .listRowBackground(Color.black)
                StudioDemoStatus(check: StudioDemo.check(demo, pack: loaded))
                NavigationLink("studio.demo.edit") {
                    StudioDemoEditor(lib: lib, store: store, definition: definition, loaded: loaded, demo: demo, saved: changed)
                }
            } else {
                Button {
                    extract()
                } label: {
                    HStack {
                        Text("studio.demo.make")
                        if working { Spacer(); ProgressView() }
                    }
                }
                .disabled(working)
            }
            if failed { Text("studio.demo.error").foregroundStyle(.red) }
        } header: { Text("studio.demo") } footer: { Text("studio.demo.footer") }
    }

    private func extract() {
        working = true
        failed = false
        Task {
            let demo = await StudioDemoFeature.extract(lib: lib, store: store, id: definition.id)
            working = false
            if let demo {
                try? store.saveDemo(demo, for: definition.id)
                changed()
            } else {
                failed = true
            }
        }
    }
}

enum StudioDemoFeature {
    /// specs/09 "Gösterim": off the main actor; nil when no attempt works.
    @MainActor static func extract(lib: RecordingLibrary, store: StudioStore, id: String) async -> ExerciseDemo? {
        guard let pack = store.draft(id) else { return nil }
        let seqs = store.sequences(id, in: lib)
        return await Task.detached { try? StudioDemo.extract(pack: pack, sequences: seqs).demo }.value
    }
}

struct StudioDemoStatus: SwiftUI.View {
    let check: DemoCheck

    var body: some SwiftUI.View {
        if check.counts {
            Label("studio.demo.counts", systemImage: "checkmark.circle").foregroundStyle(.green).font(.callout)
        } else {
            Label("studio.demo.not_counted", systemImage: "exclamationmark.triangle").foregroundStyle(.orange).font(.callout)
        }
    }
}

/// X10: the pose editor (specs/09 "Poz düzenleyici").
struct StudioDemoEditor: SwiftUI.View {
    let lib: RecordingLibrary
    let store: StudioStore
    let definition: StudioStore.Definition
    let loaded: LoadedRulePack
    let saved: () -> Void
    @State private var editor: DemoEditor
    @State private var frame = 0
    @State private var playing = false
    @State private var spread: StudioDemo.Spread = .near
    /// The drag in progress: the joint and the demo before it (one undo step per drag).
    @State private var drag: (joint: LandmarkName, base: ExerciseDemo)?
    @State private var preview: ExerciseDemo?
    @State private var confirmReextract = false
    @State private var working = false
    @State private var failed = false
    @Environment(\.dismiss) private var dismiss

    init(lib: RecordingLibrary, store: StudioStore, definition: StudioStore.Definition, loaded: LoadedRulePack,
         demo: ExerciseDemo, saved: @escaping () -> Void) {
        self.lib = lib
        self.store = store
        self.definition = definition
        self.loaded = loaded
        self.saved = saved
        _editor = State(initialValue: DemoEditor(demo))
    }

    /// Shown as the person sees it on the front camera.
    private let mirrored = true
    private var shown: ExerciseDemo { preview ?? editor.demo }

    var body: some SwiftUI.View {
        Form {
            Section {
                stage.frame(height: 360).listRowInsets(EdgeInsets()).listRowBackground(Color.black)
                HStack {
                    Button { playing.toggle() } label: {
                        Image(systemName: playing ? "pause.fill" : "play.fill")
                            .accessibilityLabel(Text(playing ? "studio.editor.pause" : "studio.editor.play"))
                    }
                    .buttonStyle(.borderless)
                    Slider(value: Binding(get: { Double(frame) }, set: { frame = Int($0.rounded()) }),
                           in: 0...Double(max(editor.demo.frames.count - 1, 1)), step: 1)
                        .disabled(playing)
                }
                Text("studio.editor.frame \(frame + 1) \(editor.demo.frames.count)").font(.caption).foregroundStyle(.secondary)
                StudioDemoStatus(check: StudioDemo.check(editor.demo, pack: loaded))
            } footer: { Text("studio.editor.hint") }
            Section {
                Picker("studio.editor.spread", selection: $spread) {
                    ForEach(StudioDemo.Spread.allCases, id: \.self) { Text(LocalizedStringKey("studio.editor.spread." + $0.rawValue)).tag($0) }
                }
                .pickerStyle(.segmented)
                Stepper(value: Binding(get: { editor.demo.frameMs }, set: { editor.setFrameMs($0) }),
                        in: StudioDemo.frameMsRange, step: 10) {
                    Text("studio.editor.speed \(editor.demo.frameMs)")
                }
            }
            Section {
                Button {
                    confirmReextract = true
                } label: {
                    HStack {
                        Text("studio.editor.reextract")
                        if working { Spacer(); ProgressView() }
                    }
                }
                .disabled(working)
                if failed { Text("studio.demo.error").foregroundStyle(.red) }
            } footer: { Text("studio.editor.reextract.footer") }
        }
        .navigationTitle(Text("studio.editor.title"))
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button("studio.editor.undo") { editor.undo(); frame = min(frame, editor.demo.frames.count - 1) }.disabled(!editor.canUndo)
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("studio.editor.save") {
                    try? store.saveDemo(editor.demo, for: definition.id)
                    saved()
                    dismiss()
                }
            }
        }
        .confirmationDialog("studio.editor.reextract", isPresented: $confirmReextract, titleVisibility: .visible) {
            Button("studio.editor.reextract", role: .destructive) { reextract() }
        } message: { Text("studio.editor.reextract.footer") }
    }

    // MARK: Stage

    private var stage: some SwiftUI.View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: !playing)) { context in
            Canvas { ctx, size in
                let geo = Geometry(size: size, mirrored: mirrored)
                let demo = shown
                let map = GuideDrawing.Map(mirrored: false, scale: 0.35, place: geo.place, unit: { geo.side })
                DemoPanel.stick(demo.frames[0], &ctx, map, color: .white.opacity(0.22), width: 4)
                if playing {
                    DemoPanel.stick(demo.pose(atMs: context.date.timeIntervalSinceReferenceDate * 1000), &ctx, map, color: .white, width: 5)
                } else {
                    let pose = demo.frames[min(frame, demo.frames.count - 1)]
                    DemoPanel.stick(pose, &ctx, map, color: .white, width: 5)
                    for (n, p) in pose {
                        let c = geo.place(p), r: CGFloat = drag?.joint == n ? 9 : 6
                        ctx.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)),
                                 with: .color(drag?.joint == n ? .yellow : .orange))
                    }
                }
            }
            .onGeometryChange(for: CGSize.self) { $0.size } action: { stageSize = $0 }
            .gesture(playing ? nil : dragGesture)
        }
    }

    /// The demo's unit square in a centered square of the stage.
    private struct Geometry {
        let side: CGFloat
        let origin: CGPoint
        let mirrored: Bool

        init(size: CGSize, mirrored: Bool) {
            side = min(size.width, size.height)
            origin = CGPoint(x: (size.width - side) / 2, y: (size.height - side) / 2)
            self.mirrored = mirrored
        }

        func place(_ p: GuidePoint) -> CGPoint {
            CGPoint(x: origin.x + (mirrored ? 1 - p.x : p.x) * side, y: origin.y + p.y * side)
        }

        func point(_ c: CGPoint) -> GuidePoint {
            let x = (c.x - origin.x) / side
            return GuidePoint(x: mirrored ? 1 - x : x, y: (c.y - origin.y) / side)
        }
    }

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .local)
            .onChanged { v in
                let geo = Geometry(size: stageSize, mirrored: mirrored)
                if drag == nil {
                    let pose = editor.demo.frames[frame]
                    let hit = pose.map { ($0.key, hypot(geo.place($0.value).x - v.startLocation.x, geo.place($0.value).y - v.startLocation.y)) }
                        .filter { $0.1 < 28 }.min { $0.1 < $1.1 }
                    guard let hit else { return }
                    drag = (hit.0, editor.demo)
                }
                guard let drag else { return }
                preview = StudioDemo.move(drag.base, frame: frame, joint: drag.joint, to: geo.point(v.location), spread: spread)
            }
            .onEnded { v in
                if let drag {
                    let geo = Geometry(size: stageSize, mirrored: mirrored)
                    editor.move(frame: frame, joint: drag.joint, to: geo.point(v.location), spread: spread)
                }
                drag = nil
                preview = nil
            }
    }

    @State private var stageSize = CGSize(width: 360, height: 360)

    private func reextract() {
        working = true
        failed = false
        Task {
            let demo = await StudioDemoFeature.extract(lib: lib, store: store, id: definition.id)
            working = false
            if let demo {
                editor.replace(demo)
                frame = 0
            } else {
                failed = true
            }
        }
    }
}
#endif
