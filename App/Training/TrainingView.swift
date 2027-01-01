import SoloEngine
import SwiftUI

/// A workout through the session engine (specs/12 S2 → S1 → S3 → T1 → T2 → T3 → Y1).
struct TrainingView: SwiftUI.View {
    @State private var model: TrainingModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.verticalSizeClass) private var verticalSize
    @State private var taps = 0
    @State private var askingFinish = false

    init(_ model: TrainingModel) {
        _model = State(initialValue: model)
    }

    var body: some SwiftUI.View {
        ZStack {
            Color.black.ignoresSafeArea()
            switch model.screen {
            case .cameraDenied: message("training.camera.denied", button: "training.camera.settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
            case .cameraFailed: message("training.camera.failed", button: nil) {}
            case .deviceTooSlow: message("device.too_slow", button: nil) {}
            case .finished: finished
            case .live: model.spaceConfirmed ? AnyView(live) : AnyView(safety)
            }
        }
        .preferredColorScheme(.dark)
        .onDisappear { model.close() }
        .task { if model.isRestored { await model.startRestored() } }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { model.appWentToBackground() }
        }
    }

    // MARK: S2

    private var safety: some SwiftUI.View {
        // a single move shows itself and how it is done: H5's card has no how-to
        let single = model.workout.id.hasPrefix("single_") ? model.workout.blocks.first?.exerciseId : nil
        return ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(model.name).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.muted)
                        Text("training.safety.title").font(.display(56)).lineHeight(.multiple(factor: 0.88)).fixedSize(horizontal: false, vertical: true)
                            .accessibilityAddTraits(.isHeader)
                    }
                    Spacer(minLength: 12)
                    Button {
                        model.act(.abort)
                        dismiss()
                    } label: {
                        Image(systemName: "xmark").font(.headline).frame(width: 44, height: 44).background(Theme.quietSurface, in: .circle)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("training.cancel"))
                }
                .padding(.bottom, 12)
                // on its side the phone has no room for it: the questions come first
                if verticalSize != .compact {
                    ZStack(alignment: .bottom) {
                        ClearSpace().stroke(Theme.accentText, style: StrokeStyle(lineWidth: 2.5, lineJoin: .round, dash: [8, 7])).frame(height: 66)
                        MoveFigure(id: single ?? "guard_hold").frame(height: 160).padding(.bottom, 26)
                    }
                    .frame(maxWidth: 360)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .accessibilityHidden(true)
                }
                safetyRow("square.dashed", "training.safety.space.title", Text("training.safety.space.detail"))
                if model.workout.usesCamera, !model.setupHint.isEmpty { safetyRow("iphone", "training.safety.phone", Text(model.setupHint)) }
                if single != nil, !model.howTo.isEmpty { safetyRow("figure.boxing", "training.safety.how", Text(model.howTo)) }
            }
            .padding(Theme.margin)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .bottom) {
            // the notice stays with the button: on every screen size it is read without scrolling (AC-10.6)
            VStack(spacing: 10) {
                Label("training.safety.medical", systemImage: "cross.case").font(.subheadline.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button { Task { await model.confirmSpace() } } label: { Label("training.safety.confirm", systemImage: "checkmark") }
                    .buttonStyle(AccentButtonStyle(wide: true))
            }
            .frame(maxWidth: 560)
            .padding(.horizontal, Theme.margin).padding(.vertical, 12)
            .frame(maxWidth: .infinity)
            .background(Theme.pageBackground)
        }
        .background(Theme.pageBackground)
    }

    private func safetyRow(_ symbol: String, _ title: LocalizedStringKey, _ detail: Text) -> some SwiftUI.View {
        VStack(spacing: 0) {
            Divider().overlay(Theme.line)
            HStack(alignment: .firstTextBaseline, spacing: 14) {
                Image(systemName: symbol).font(.title3).frame(width: 28).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.headline)
                    detail.font(.subheadline).foregroundStyle(Theme.muted)
                }
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(.vertical, 12)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Live screens

    private var live: some SwiftUI.View {
        GeometryReader { geo in
            ZStack {
                if model.workout.usesCamera {
                    if let camera = (model.source as? CameraFrameSource)?.camera {
                        CameraPreview(camera: camera).ignoresSafeArea()
                    } else {
                        Color.black.ignoresSafeArea()
                    }
                    if model.showSkeleton {
                        SkeletonOverlay(frame: model.frame, aspect: model.aspect, mirrored: model.isFrontCamera,
                                        minVisibility: model.minVisibility)
                            .ignoresSafeArea()
                    }
                    if [.ready, .countdown, .active, .confirm].contains(model.state) {
                        GuideOverlay(guide: model.guide, line: model.targetLine, ready: model.readyCircle, aspect: model.aspect, mirrored: model.isFrontCamera)
                            .ignoresSafeArea()
                    }
                }
                if model.state == .paused, model.snapshot.pauseReason == .safety {
                    Rectangle().strokeBorder(.red, lineWidth: 12).ignoresSafeArea()
                }
                VStack {
                    panel
                    Spacer()
                    // E5 has its own band: a form warning must not replace it
                    if let until = model.saveWarningUntil, model.now < until {
                        band(Text("store.not_saved"), symbol: "exclamationmark.triangle.fill", color: Theme.warning)
                    }
                    if let text = model.band {
                        band(Text(text), symbol: model.bandIsWarning ? "exclamationmark.triangle.fill" : "checkmark.circle.fill",
                             color: model.bandIsWarning ? Theme.warning : Theme.success)
                    }
                    controls
                }
                .padding()
                if [.active, .confirm].contains(model.state) || (model.state == .paused && model.snapshot.resumeTo == .active) {
                    if model.reflexCount == nil { counter(screen: Self.screen(geo)) } else { reflexCounter }
                }
                if model.state == .active, model.reflexCount != nil { reflexLive(screen: Self.screen(geo)) }
                if model.state == .countdown {
                    Text("\(model.secondsLeft)")
                        .font(.display(max(geo.size.height * 0.35, 80)))
                        .shadow(radius: 8)
                        .accessibilityLabel(Text("training.countdown.accessibility \(model.secondsLeft)"))
                }
                if model.showDiagnostics { diagnostics }
                if model.isRecording { recordingBand }
            }
        }
    }

    private func band(_ text: Text, symbol: String, color: Color) -> some SwiftUI.View {
        Label { text } icon: { Image(systemName: symbol) }
            .font(.title2.bold())
            .multilineTextAlignment(.center)
            .padding(.horizontal, 20).padding(.vertical, 12)
            .foregroundStyle(Theme.onWarning)
            .background(color, in: .rect(cornerRadius: Theme.cornerRadius))
    }

    private func card<C: SwiftUI.View>(@ViewBuilder _ content: () -> C) -> some SwiftUI.View {
        VStack(spacing: 8, content: content)
            .multilineTextAlignment(.center)
            .padding()
            .frame(maxWidth: 620)
            .background(.black.opacity(0.6), in: .rect(cornerRadius: Theme.cornerRadius))
            .onTapGesture { tapForDiagnostics() }
    }

    @ViewBuilder private var panel: some SwiftUI.View {
        switch model.state {
        case .setup:
            card {
                Text(model.hints.first.map { LocalizedStringKey($0.rawValue) } ?? "training.setup.hold").font(.title.bold())
                Text(model.setupHint).font(.callout)
            }
        case .warmup, .cooldown:
            card {
                Text(LocalizedStringKey(model.stepTitle)).font(.headline)
                Text(model.stepText).font(.title.bold())
                if model.guidedStep?.isMove == true { Text("guided.not_counted").font(.subheadline) }
                if let demo = model.stepDemo {
                    DemoPanel(demo: demo, guides: [], mirrored: model.isFrontCamera)
                        .frame(maxWidth: 220, maxHeight: 220)
                        .padding(6)
                        .background(.white.opacity(0.08), in: .rect(cornerRadius: 12))
                }
                Text("\(model.secondsLeft)").font(.display(72)).monospacedDigit()
            }
        case .ready:
            card {
                Text(model.blockName).font(.title.bold())
                Text("training.set \(model.setLabel)").font(.headline)
                if let h = model.hints.first { Text(LocalizedStringKey(h.rawValue)).font(.title2.bold()).foregroundStyle(.yellow) }
                if !model.howTo.isEmpty { Text(model.howTo).font(.callout) }
                if model.reflexCount != nil { reflexInfo }
                demoPanel
                if model.usesDumbbell {
                    Stepper(value: Binding(get: { model.loadKg }, set: { model.setLoad($0) }), in: 0...60, step: 0.5) {
                        Text(model.loadKg == 0 ? "training.load.none" : "training.load \(model.loadKg.formatted(.number.precision(.fractionLength(0...1))))")
                    }
                    .frame(maxWidth: 340)
                }
                Text("training.ready.prompt").font(.headline)
            }
        case .active where model.reflex?.phase == .preparing:
            // R1
            card {
                Text("reflex.get_ready").font(.title.bold())
                reflexInfo
            }
        case .rest:
            card {
                Text("training.rest.title").font(.headline)
                Text("\(model.secondsLeft)").font(.display(80)).monospacedDigit()
                if let summary = model.reflexSummary {
                    reflexSummary(summary)
                } else if let last = model.lastSet {
                    Text("training.summary \(last.valid) \(last.faulty)").font(.callout)
                }
                Text("training.next \(model.blockName) \(model.setLabel)").font(.callout)
            }
        case .confirm:
            card { Text("prompt.set_confirm").font(.title.bold()) }
        case .paused:
            card {
                Text(pauseTitle).font(.title.bold())
                if model.snapshot.pauseReason == .tracking { Text("training.paused.tracking").font(.callout) }
                if model.snapshot.pauseReason == .safety { Text("training.paused.safety").font(.callout) }
            }
        case .active, .countdown:
            // T2: what is being done, small; the counter is on the other side
            VStack(alignment: .leading, spacing: 2) {
                Text(model.blockName).font(.headline)
                if model.reflexCount == nil { Text("training.set \(model.setLabel)").font(.subheadline).foregroundStyle(.white.opacity(0.85)) }
            }
            .frame(maxWidth: LiveText.nameWidth, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .shadow(radius: 6)
        default:
            EmptyView()
        }
    }

    /// specs/09 X4: always visible while recording, with the time; a red frame around the preview.
    private var recordingBand: some SwiftUI.View {
        ZStack(alignment: .top) {
            Rectangle().strokeBorder(.red, lineWidth: 6).ignoresSafeArea().allowsHitTesting(false)
            let secs = Int(max(0, model.now - (model.recordingStartedAt ?? model.now)) / 1000)
            Text("rec.band \(String(format: "%d:%02d", secs / 60, secs % 60))")
                .font(.headline.monospacedDigit()).foregroundStyle(.white)
                .padding(.horizontal, 12).padding(.vertical, 4)
                .background(.red, in: .capsule)
                .padding(.top, 4)
                .accessibilityLabel(Text("rec.band.accessibility"))
        }
    }

    // MARK: R1–R3 (specs/12)

    @ViewBuilder private var reflexInfo: some SwiftUI.View {
        if let count = model.reflexCount {
            HStack(spacing: 12) {
                if let n = model.reflexLevelNumber { Text("reflex.level \(n)") }
                Text("reflex.cues \(count.total)")
            }
            .font(.headline)
        }
        if model.reflexRTApproximate { Text("reflex.rt_approximate").font(.caption) }
        if model.reflexIsDraft {
            Text("reflex.draft").font(.caption.bold()).padding(.horizontal, 8).padding(.vertical, 2)
                .background(.yellow.opacity(0.3), in: .capsule)
        }
    }

    private var reflexCounter: some SwiftUI.View {
        VStack {
            HStack {
                Spacer()
                if let c = model.reflexCount {
                    Text("\(c.done)/\(c.total)").font(.display(52)).monospacedDigit()
                        .shadow(radius: 6).padding(.trailing, 24)
                        .accessibilityLabel(Text("reflex.count.accessibility \(c.done) \(c.total)"))
                }
            }
            Spacer()
        }
    }

    /// R2: the strike's name large at the cue (≥ 20 % of the height, 600 ms), then the result and RT for a second.
    @ViewBuilder private func reflexLive(screen: CGSize) -> some SwiftUI.View {
        let height = screen.height
        if let s = model.shownStrike, model.now < s.until {
            if s.fullScreen {
                // the screen cue (specs/05 "İşaret kanalı"): black on yellow over the whole screen, the same for every strike
                ZStack {
                    Color.yellow.ignoresSafeArea()
                    StrikeText(text: s.text, screen: screen).foregroundStyle(.black)
                }
                .allowsHitTesting(false)
                .accessibilityIdentifier("reflex.screen_cue")
            } else {
                StrikeText(text: s.text, screen: screen)
                    .shadow(radius: 10)
                    .allowsHitTesting(false)
            }
        } else if let t = model.lastTrial, model.now < t.until {
            VStack(spacing: 4) {
                Image(systemName: Self.icon(t.record.result)).font(.system(size: max(height * 0.14, 44)))
                    .foregroundStyle(t.record.result.isHit ? .green : .orange)
                if let rt = t.record.reactionMs { Text("reflex.rt \(Int(rt.rounded()))").font(.title.bold()).monospacedDigit() }
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel(Text(LocalizedStringKey(String("reflex.result.\(t.record.result.rawValue)"))))
            .allowsHitTesting(false)
        }
    }

    static func icon(_ r: ReflexResult) -> String {
        switch r {
        case .correct, .correctFaulty, .feintOk: "checkmark.circle.fill"
        case .missed: "timer"
        case .early: "bolt.fill"
        case .wrong, .partial, .feintBitten: "xmark.circle.fill"
        }
    }

    /// R3: hits, median and p90 RT, per strike, preferred responses, feints, the most frequent fault, the level advice.
    @ViewBuilder private func reflexSummary(_ s: ReflexSetSummary) -> some SwiftUI.View {
        Text("reflex.summary.title").font(.headline)
        if s.cueChannel == .screen { Text("reflex.channel.screen.label").font(.caption.bold()) }
        Text("reflex.summary.hits \(s.hits) \(s.total)").font(.title2.bold())
        if let m = s.medianRtMs { Text("reflex.summary.rt \(Int(m.rounded())) \(Int((s.p90RtMs ?? m).rounded()))").font(.callout) }
        ForEach(s.byStrike.keys.sorted(), id: \.self) { id in
            if let row = s.byStrike[id] {
                Text("reflex.summary.strike \(model.strikeName(id)) \(row.hits) \(row.total) \(Int((row.medianRtMs ?? 0).rounded()))")
                    .font(.caption)
            }
        }
        if let p = s.preferredRatio { Text("reflex.summary.preferred \(Int((p * 100).rounded()))").font(.caption) }
        if s.feints > 0 { Text("reflex.summary.feints \(s.feintsOk) \(s.feints)").font(.caption) }
        if let f = s.mostFrequentFault { Text("reflex.summary.fault \(model.faultName(f))").font(.caption) }
        switch model.reflexAdvice {
        case .tryHigher?: Text("reflex.advice.higher").font(.callout.bold()).foregroundStyle(.green)
        case .tryLower?: Text("reflex.advice.lower").font(.callout.bold()).foregroundStyle(.orange)
        case nil: EmptyView()
        }
    }

    private var pauseTitle: LocalizedStringKey {
        switch model.snapshot.pauseReason {
        case .safety?: "training.safety.paused"
        case .tracking?: "tracking.lost"
        case .restored?: "session.resume_offer"
        default: "session.paused"
        }
    }

    /// The full screen: the ratios of AC-12.2 count the safe area too.
    static func screen(_ geo: GeometryProxy) -> CGSize {
        CGSize(width: geo.size.width + geo.safeAreaInsets.leading + geo.safeAreaInsets.trailing,
               height: geo.size.height + geo.safeAreaInsets.top + geo.safeAreaInsets.bottom)
    }

    private func counter(screen: CGSize) -> some SwiftUI.View {
        VStack {
            HStack {
                Spacer()
                if let target = model.holdTargetSec {
                    // specs/12 T2 hold set: held seconds of the target, and the hold's state
                    VStack(alignment: .trailing, spacing: 4) {
                        CounterText(counted: model.heldSec, target: target, screen: screen)
                        Text(model.isHolding ? "training.hold.holding" : "training.hold.get_ready")
                            .font(.title3.bold())
                            .foregroundStyle(model.isHolding ? Theme.accentText : .white)
                    }
                    .shadow(radius: 6)
                    .padding(.trailing, LiveText.margin)
                    .onTapGesture { tapForDiagnostics() }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text("training.hold.accessibility \(model.heldSec) \(target)"))
                } else {
                    CounterText(counted: model.counted, target: model.target, screen: screen)
                        .shadow(radius: 6)
                        .padding(.trailing, LiveText.margin)
                        .onTapGesture { tapForDiagnostics() }
                        .accessibilityLabel(Text("training.count.accessibility \(model.counted)"))
                }
            }
            Spacer()
        }
    }

    @ViewBuilder private var demoPanel: some SwiftUI.View {
        if let id = model.block?.exerciseId, let (demo, guides) = model.demo(for: id) {
            DemoPanel(demo: demo, guides: guides, mirrored: model.isFrontCamera, equipment: model.currentPack?.pack.equipment)
                .frame(maxWidth: demo.extra == nil ? 180 : 300, maxHeight: 180)
                .padding(6)
                .background(.white.opacity(0.08), in: .rect(cornerRadius: 12))
        }
    }

    /// specs/02 "Tanı paneli": opened by 5 taps.
    private func tapForDiagnostics() {
        taps += 1
        if taps >= 5 {
            taps = 0
            model.showDiagnostics.toggle()
        }
    }

    /// Three large buttons while moving (specs/12 T2); the state's own choices above them otherwise.
    private var controls: some SwiftUI.View {
        VStack(spacing: 14) {
            HStack(spacing: 10) {
                switch model.state {
                case .warmup:
                    Button("training.skip_warmup") { model.act(.skipWarmup) }.buttonStyle(QuietButtonStyle())
                case .cooldown:
                    Button("training.skip") { model.act(.skipBlock) }.buttonStyle(QuietButtonStyle())
                case .ready:
                    Button("training.start") { model.act(.start) }.buttonStyle(AccentButtonStyle())
                    Button("training.skip") { model.act(.skipBlock) }.buttonStyle(QuietButtonStyle())
                    if model.snapshot.pendingSkip != nil { Button("training.undo_skip") { model.act(.undoSkip) }.buttonStyle(QuietButtonStyle()) }
                case .confirm:
                    Button("training.continue_set") { model.act(.continueSet) }.buttonStyle(AccentButtonStyle())
                    Button("training.end_set") { model.act(.endSet) }.buttonStyle(QuietButtonStyle())
                case .rest:
                    Button("training.ready_now") { model.act(.ready) }.buttonStyle(AccentButtonStyle())
                    Button("training.skip") { model.act(.skipBlock) }.buttonStyle(QuietButtonStyle())
                case .paused:
                    Button("training.resume") { model.act(.resume) }.buttonStyle(AccentButtonStyle())
                default:
                    EmptyView()
                }
            }
            HStack {
                round(model.soundOn ? "speaker.wave.2.fill" : "speaker.slash.fill", "training.sound") { model.soundOn.toggle() }
                Spacer()
                if ![.paused, .setup].contains(model.state) {
                    round("pause.fill", "training.pause") { model.act(.pause) }
                    Spacer()
                }
                if model.workout.usesCamera, [.setup, .ready, .paused].contains(model.state) {
                    round("figure.stand", "training.skeleton") { model.showSkeleton.toggle() }
                    Spacer()
                }
                round("xmark", "training.finish") {
                    if model.state == .active { askingFinish = true } else { model.act(.abort) }
                }
                .confirmationDialog("training.finish.ask", isPresented: $askingFinish, titleVisibility: .visible) {
                    Button("training.end_set") { model.act(.endSet) }
                    Button("training.finish.workout", role: .destructive) { model.act(.abort) }
                }
            }
            .frame(maxWidth: 420)
        }
    }

    private func round(_ symbol: String, _ label: LocalizedStringKey, action: @escaping () -> Void) -> some SwiftUI.View {
        Button(action: action) {
            Image(systemName: symbol).font(.title2.weight(.semibold)).foregroundStyle(.white)
                .frame(width: 64, height: 64).background(.black.opacity(0.6), in: .circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(label))
    }

    private var diagnostics: some SwiftUI.View {
        VStack(alignment: .leading, spacing: 2) {
            Text(String(format: "FPS %.1f · drop %d · lat %.0f ms", model.fps, model.dropped, model.latencyMs))
            Text("state \(model.state.rawValue) · block \(model.snapshot.blockIndex) · set \(model.snapshot.setIndex)")
            Text("view \(model.setupView.rawValue) · aspect \(String(format: "%.2f", model.aspect)) · people \(model.candidateCount)")
            Text("thermal \(model.thermal.rawValue) · degraded \(model.degradations.joined(separator: ","))")
            Text("hints \(model.hints.map { $0.rawValue.replacingOccurrences(of: "setup.hint.", with: "") }.joined(separator: ", "))")
            ForEach(model.metricRows, id: \.0) { row in
                Text(String(format: "%@ %.3f", row.0, row.1))
            }
        }
        .font(.caption.monospaced())
        .padding(8)
        .background(.black.opacity(0.7), in: .rect(cornerRadius: 8))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding()
        .allowsHitTesting(false)
    }

    // MARK: Y1 (minimal), E1

    private var finished: some SwiftUI.View {
        let sets = model.records.compactMap { r -> (Int, Int)? in
            if case .set(_, _, _, let v, let f, _, _, _, _) = r { (v, f) } else { nil }
        }
        let valid = sets.map(\.0).reduce(0, +), faulty = sets.map(\.1).reduce(0, +)
        return VStack(spacing: 20) {
            Text(model.name).font(.title2)
            Text(model.state == .aborted ? "training.finished.aborted" : "training.finished.done").font(.headline)
            Text("\(valid)").font(.display(120))
            Text("training.summary \(valid) \(faulty)").font(.headline)
            Text("training.finished.sets \(sets.count)").font(.callout)
            if let c = model.fatigueComparison { FatigueComparisonView(c: c) }
            EnergyEstimate(kcal: model.sessionKcal)
            if model.savedToHealth { Label("training.finished.health", systemImage: "heart.fill").font(.callout) }
            if model.notSaved {
                Label("store.not_saved", systemImage: "exclamationmark.triangle.fill").font(.callout.bold()).foregroundStyle(Theme.warningText)
                    .multilineTextAlignment(.center)
            }
            if !PhotoDiary.shared.photos.isEmpty { AddPhotosButton(diary: .shared).frame(maxWidth: 420) }
            Button("training.close") { dismiss() }.buttonStyle(AccentButtonStyle(wide: true)).frame(maxWidth: 420)
        }
        .padding()
    }

    private func message(_ text: LocalizedStringKey, button: LocalizedStringKey?, action: @escaping () -> Void) -> some SwiftUI.View {
        VStack(spacing: 20) {
            Text(text).font(.title3).multilineTextAlignment(.center)
            if let button { Button(button, action: action).buttonStyle(AccentButtonStyle()) }
            Button("training.close") { dismiss() }
        }
        .padding(32)
    }
}

/// S2's clear space: a floor square in perspective.
private nonisolated struct ClearSpace: Shape {
    func path(in r: CGRect) -> Path {
        Path { p in
            p.addLines([CGPoint(x: r.minX + r.width * 0.22, y: r.minY), CGPoint(x: r.maxX - r.width * 0.22, y: r.minY),
                        CGPoint(x: r.maxX, y: r.maxY), CGPoint(x: r.minX, y: r.maxY)])
            p.closeSubpath()
        }
    }
}

/// Y1's fresh and fatigued reflex (specs/06 "Dinç ve yorgun karşılaştırması"): numbers only, no comment.
struct FatigueComparisonView: SwiftUI.View {
    let c: ReflexFatigueComparison

    static func rt(_ ms: Double?) -> String { ms.map { "\(Int($0.rounded())) ms" } ?? "—" }
    static func signed(_ n: Int) -> String { n > 0 ? "+\(n)" : n < 0 ? "−\(-n)" : "0" }

    var body: some SwiftUI.View {
        VStack(spacing: 4) {
            Text("training.fatigue.title").font(.headline)
            Text("training.fatigue.fresh \(c.fresh.hits) \(c.fresh.total) \(Self.rt(c.fresh.medianRtMs))")
            Text("training.fatigue.tired \(c.tired.hits) \(c.tired.total) \(Self.rt(c.tired.medianRtMs))")
            Text("training.fatigue.change \(Self.signed(c.hitPointsChange)) \(c.rtChangeMs.map { Self.signed($0) + " ms" } ?? "—")")
                .font(.callout)
        }
        .monospacedDigit()
        .accessibilityElement(children: .combine)
    }
}

/// Y1's calorie line (specs/08 "Gösterim"): always called an estimate, with its method (AC-8.7).
struct EnergyEstimate: SwiftUI.View {
    let kcal: Double?

    var body: some SwiftUI.View {
        if let kcal {
            Text("energy.estimate \(Energy.display(kcal))").font(.title3.bold())
            Text("energy.method.met").font(.caption).foregroundStyle(.secondary)
        } else {
            Text("energy.no_weight").font(.caption).foregroundStyle(.secondary)
        }
    }
}

extension EnvironmentValues {
    /// The weight for the moves' calorie estimates, by specs/08's order; nil shows none.
    @Entry var estimateWeightKg: Double?
}

/// A move's net kcal in ten active minutes (specs/08 "Gösterim", AC-8.9); nothing without a weight.
struct MoveEnergyLabel: SwiftUI.View {
    let exerciseId: String
    @Environment(\.estimateWeightKg) private var weightKg
    private static let table = ExerciseCatalog.metTable()

    static func tenMinutes(_ id: String, weightKg: Double?) -> Int? {
        table.flatMap { Energy.tenMinutes(move: id, weightKg: weightKg, table: $0) }
    }

    var body: some SwiftUI.View {
        if let n = Self.tenMinutes(exerciseId, weightKg: weightKg) {
            Label("energy.ten_minutes \(n)", systemImage: "flame").font(.caption).foregroundStyle(.secondary)
        }
    }
}
