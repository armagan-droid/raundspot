import SoloCapture
import SoloEngine
import SwiftData
import SwiftUI

// specs/12 P0–P3. Language rules: specs/07 "Dil kuralları" (forbidden-phrase test).

/// P0: the İlerleme tab's card. The measuring screen is presented by the page, not by this list row.
struct PostureSection: SwiftUI.View {
    @Query(sort: \PostureRecord.takenAt, order: .reverse) private var records: [PostureRecord]
    let measure: () -> Void

    var body: some SwiftUI.View {
        Section {
            HStack(spacing: 14) {
                Image(systemName: "figure.stand").font(.title).foregroundStyle(Theme.accentText).frame(width: 36).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    if let last = records.first {
                        Text("posture.last \(last.takenAt.formatted(date: .abbreviated, time: .omitted))").font(.headline)
                        Text("posture.marked_count \(last.bands.values.filter { $0 == PostureBand.marked.rawValue }.count)")
                            .font(.callout).foregroundStyle(.secondary)
                    } else {
                        Text("posture.intro").font(.headline)
                    }
                }
                Spacer(minLength: 0)
                Button("posture.start", action: measure).buttonStyle(AccentButtonStyle())
            }
            .padding(.vertical, 4)
            if !records.isEmpty {
                NavigationLink("posture.history") { PostureHistory() }
            }
        } header: { PlainHeader("posture.title") }
    }
}

/// The past results by date.
struct PostureHistory: SwiftUI.View {
    @Query(sort: \PostureRecord.takenAt, order: .reverse) private var records: [PostureRecord]

    var body: some SwiftUI.View {
        List(records) { r in
            NavigationLink {
                ScrollView { PostureResultView(record: r).padding(20) }
                    .background(Theme.pageBackground)
                    .navigationTitle(Text(r.takenAt, style: .date))
            } label: {
                LabeledContent {
                    Text("posture.marked_count \(r.bands.values.filter { $0 == PostureBand.marked.rawValue }.count)")
                } label: {
                    Text(r.takenAt, style: .date)
                }
            }
            .listRowBackground(Theme.cardSurface)
        }
        .themedPage()
        .navigationTitle(Text("posture.history"))
    }
}

/// P1 → P2 → P3.
struct PostureFlowView: SwiftUI.View {
    @State var model: PostureModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var checks = Set<Int>()
    @Query private var profiles: [Profile]
    @Environment(\.modelContext) private var context
    /// Asked when the page opened without a choice; it stays while the user looks at both.
    @State private var asksFigure = false

    static let prepItems: [LocalizedStringKey] = ["posture.prep.clothes", "posture.prep.hair", "posture.prep.shoes", "posture.prep.phone"]
    static let steps: [LocalizedStringKey] = ["posture.step.front", "posture.step.again", "posture.step.side"]

    var body: some SwiftUI.View {
        NavigationStack {
            content
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(isResult ? "training.close" : "training.cancel") {
                            model.stop()
                            dismiss()
                        }
                    }
                }
        }
        .onAppear {
            model.startMotion()
            asksFigure = profiles.first.map { $0.figure == nil } ?? false
        }
        .onDisappear { model.stop() }
    }

    private var isResult: Bool { if case .result = model.stage { true } else { false } }

    @ViewBuilder private var content: some SwiftUI.View {
        switch model.stage {
        case .prep: prep
        case .result:
            if let r = model.savedRecord {
                ScrollView { PostureResultView(record: r).padding(20) }
                    .background(Theme.pageBackground)
                    .navigationTitle(Text("posture.title"))
            }
        case .cameraDenied:
            VStack(spacing: 20) {
                Text("training.camera.denied").font(.title3).multilineTextAlignment(.center)
                Button("training.camera.settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
                .buttonStyle(AccentButtonStyle())
            }
            .padding(32)
        case .cameraFailed: Text("training.camera.failed").font(.title3).multilineTextAlignment(.center).padding(32)
        default: measuring
        }
    }

    /// P1: the steps, the user's confirmations and the tilt gauge; "Başla" stays at the bottom.
    private var prep: some SwiftUI.View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 12) {
                    SectionTitle(title: "posture.steps", symbol: "list.number")
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 0) {
                            BodyFigure(view: .front).frame(maxWidth: .infinity)
                            BodyFigure(view: .side).frame(maxWidth: .infinity)
                        }
                        .frame(height: 210)
                        ForEach(Self.steps.indices, id: \.self) { i in
                            HStack(spacing: 12) {
                                Text(verbatim: "\(i + 1)").font(.headline.monospacedDigit()).foregroundStyle(Theme.onAccent)
                                    .frame(width: 28, height: 28).background(Theme.accent, in: .circle)
                                Text(Self.steps[i])
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                    .card()
                }
                if asksFigure, let p = profiles.first {
                    VStack(alignment: .leading, spacing: 12) {
                        SectionTitle(title: "figure.title", symbol: "figure.stand")
                        Text("figure.why").font(.footnote).foregroundStyle(Theme.muted)
                        FigurePicker(figure: Binding(get: { p.figure }, set: { p.figure = $0; try? context.save() }))
                    }
                }
                VStack(alignment: .leading, spacing: 12) {
                    SectionTitle(title: "posture.prep.title", symbol: "checklist")
                    VStack(spacing: 0) {
                        ForEach(Self.prepItems.indices, id: \.self) { i in
                            if i > 0 { Divider() }
                            checkRow(i)
                        }
                        Divider()
                        TiltGauge(deg: model.tiltDeg)
                            .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                        if model.tiltWarning {
                            Label("posture.tilt.warning", systemImage: "exclamationmark.triangle.fill").font(.callout).foregroundStyle(Theme.warningText)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .card()
                    Text("posture.prep.footer").font(.footnote).foregroundStyle(.secondary)
                    Text("posture.disclaimer").font(.footnote).foregroundStyle(.secondary)
                }
            }
            .padding(20)
        }
        .background(Theme.pageBackground)
        .safeAreaInset(edge: .bottom) {
            let ready = checks.count == Self.prepItems.count
            Button { Task { await model.begin() } } label: { Label("posture.start", systemImage: "play.fill") }
                .buttonStyle(AccentButtonStyle(wide: true))
                .disabled(!ready)
                .padding(.horizontal, 20).padding(.vertical, 12)
                .background(Theme.pageBackground)
        }
        .navigationTitle(Text("posture.title"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func checkRow(_ i: Int) -> some SwiftUI.View {
        let on = checks.contains(i)
        return Button { if on { checks.remove(i) } else { checks.insert(i) } } label: {
            HStack(spacing: 12) {
                Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.title3).foregroundStyle(on ? Theme.accentText : .secondary)
                    .accessibilityHidden(true)
                Text(Self.prepItems[i]).multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .frame(minHeight: 52)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    /// P2: camera, measured points, step and instruction above, progress and one hint below.
    private var measuring: some SwiftUI.View {
        ZStack {
            Color.black.ignoresSafeArea()
            // the preview and the marks share one frame, so the lines sit on the body
            ZStack {
                if let camera = (model.source as? CameraFrameSource)?.camera { CameraPreview(camera: camera) }
                PostureMarks(frame: model.frame, view: model.window?.view, aspect: model.aspect, mirrored: model.source.isFrontCamera)
            }
            .ignoresSafeArea()
            VStack(spacing: 12) {
                VStack(spacing: 8) {
                    if let step = model.step {
                        Text("posture.step_of \(step) \(Self.steps.count)").font(.subheadline.weight(.semibold)).foregroundStyle(.white.opacity(0.8))
                    }
                    Text(model.instruction).font(.title.bold()).multilineTextAlignment(.center).foregroundStyle(.white)
                }
                .padding(16)
                .frame(maxWidth: .infinity)
                .background(.black.opacity(0.6), in: .rect(cornerRadius: Theme.cornerRadius))
                Spacer()
                if let w = model.window {
                    if let hint = hint(w) {
                        Text(hint).font(.title2.bold()).multilineTextAlignment(.center).foregroundStyle(.yellow)
                            .padding(.horizontal, 16).padding(.vertical, 10)
                            .background(.black.opacity(0.6), in: .rect(cornerRadius: 14))
                    }
                    ProgressRing(progress: Self.progress(w.phase), measuring: Self.isMeasuring(w.phase))
                        .padding(10).background(.black.opacity(0.5), in: .circle)
                }
            }
            .padding(20)
        }
        .toolbarColorScheme(.dark, for: .navigationBar)
    }

    /// One line at a time: the gate's problem first, then the phone's tilt.
    private func hint(_ w: PostureWindow) -> LocalizedStringKey? {
        if let issue = w.lastIssue { return Self.hint(issue) }
        return model.tiltWarning ? "posture.tilt.warning" : nil
    }

    static func progress(_ p: PostureWindow.Phase) -> Double {
        switch p {
        case .waiting(let x), .measuring(let x): x
        case .done: 1
        case .retry: 0
        }
    }

    static func isMeasuring(_ p: PostureWindow.Phase) -> Bool { if case .measuring = p { true } else { false } }

    static func hint(_ i: PostureWindow.Issue) -> LocalizedStringKey {
        switch i {
        case .notVisible: "posture.hint.visible"
        case .wrongView: "posture.hint.view"
        case .moving: "posture.say.still"
        case .ambiguousPerson: "posture.hint.person"
        }
    }
}

private struct ProgressRing: SwiftUI.View {
    let progress: Double
    let measuring: Bool
    var body: some SwiftUI.View {
        ZStack {
            Circle().stroke(.white.opacity(0.25), lineWidth: 10)
            Circle().trim(from: 0, to: progress).stroke(measuring ? Theme.accent : .white, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text(measuring ? "posture.measuring" : "posture.waiting").font(.caption.bold()).foregroundStyle(.white)
        }
        .frame(width: 112, height: 112)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(measuring ? "posture.measuring" : "posture.waiting"))
        .accessibilityValue(Text("\(Int(progress * 100))%"))
    }
}

private struct TiltGauge: SwiftUI.View {
    let deg: Double
    var body: some SwiftUI.View {
        HStack {
            Image(systemName: "iphone").rotationEffect(.degrees(deg)).font(.title).foregroundStyle(Swift.abs(deg) > PostureRules.tiltWarningDeg ? Theme.warningText : Theme.accentText)
            Text("posture.tilt \(Int(deg.rounded()))")
        }
        .accessibilityElement(children: .combine)
    }
}

/// P3: the figure, the findings, each view's measures with their bands, the disclaimer and the numbers.
struct PostureResultView: SwiftUI.View {
    let record: PostureRecord
    @State private var details = false

    var body: some SwiftUI.View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 0) {
                BodyFigure(view: .front, record: record).frame(maxWidth: .infinity)
                BodyFigure(view: .side, record: record).frame(maxWidth: .infinity)
            }
            .frame(height: 380)
            .card(padding: 12)
            let flags = record.flags.compactMap(PostureMeasure.init(rawValue:))
            if !flags.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("posture.findings").font(.headline)
                    ForEach(flags, id: \.self) { Text(Self.finding($0)) }
                    Text("posture.program_later").font(.footnote).foregroundStyle(.secondary)
                }
                .card()
            }
            measures("list.view.front", "person.fill", .front)
            measures("list.view.side", "figure.walk", .side)
            Text("posture.disclaimer").font(.footnote).foregroundStyle(.secondary)
            DisclosureGroup("posture.details", isExpanded: $details) {
                VStack(spacing: 10) {
                    ForEach(PostureMeasure.allCases, id: \.self) { m in
                        LabeledContent(Self.name(m), value: record.measures[m.rawValue].map { $0.formatted(.number.precision(.fractionLength(m.tolerance < 1 ? 3 : 1))) }
                                       ?? String(localized: "posture.band.unclear"))
                    }
                    LabeledContent("posture.quality", value: record.quality.formatted(.percent.precision(.fractionLength(0))))
                }
                .font(.callout)
                .padding(.top, 10)
            }
            .card()
        }
    }

    private func measures(_ title: LocalizedStringKey, _ symbol: String, _ view: CameraView) -> some SwiftUI.View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(title: title, symbol: symbol)
            VStack(spacing: 0) {
                let all = PostureMeasure.of(view)
                ForEach(all, id: \.self) { m in
                    if m != all.first { Divider() }
                    let band = PostureStore.band(record, m)
                    HStack {
                        Text(Self.name(m))
                        Spacer(minLength: 8)
                        Label(Self.band(band), systemImage: Self.symbol(band)).font(.callout).foregroundStyle(Self.color(band))
                    }
                    .frame(minHeight: 44)
                    .accessibilityElement(children: .combine)
                }
            }
            .card(padding: 14)
        }
    }

    /// Icon and text beside the color (specs/12: color alone says nothing).
    static func symbol(_ b: PostureBand) -> String {
        switch b {
        case .balanced: "checkmark.circle.fill"
        case .mild: "circle.lefthalf.filled"
        case .marked: "exclamationmark.circle.fill"
        case .unclear: "questionmark.circle"
        }
    }

    static func color(_ b: PostureBand) -> Color {
        switch b {
        case .balanced: Theme.successText
        case .mild: Theme.warningText
        case .marked: Theme.accentText
        case .unclear: Theme.muted
        }
    }

    static func name(_ m: PostureMeasure) -> LocalizedStringKey { LocalizedStringKey("posture.measure." + m.rawValue) }
    static func band(_ b: PostureBand) -> LocalizedStringKey { LocalizedStringKey("posture.band." + b.rawValue) }
    static func finding(_ m: PostureMeasure) -> LocalizedStringKey { LocalizedStringKey("posture.finding." + m.rawValue) }
}

/// What P2 measures, on the camera picture: the joints and the measured lines, no skeleton (specs/07 "Vücut çizimi").
private struct PostureMarks: SwiftUI.View {
    let frame: Frame?
    let view: CameraView?
    let aspect: Double
    let mirrored: Bool

    var body: some SwiftUI.View {
        let lineColor = Theme.accent, dotColor = Theme.warning
        Canvas { ctx, size in
            guard let frame, let view else { return }
            let rect = SkeletonOverlay.contentRect(size: size, aspect: aspect)
            func point(_ n: LandmarkName) -> CGPoint? {
                let l = frame[image: n]
                guard l.visibility >= PostureRules.minVisibility, l.x.isFinite, l.y.isFinite else { return nil }
                return CGPoint(x: rect.minX + (mirrored ? 1 - l.x : l.x) * rect.width, y: rect.minY + l.y * rect.height)
            }
            let chains: [[LandmarkName]]
            if view == .front {
                chains = [[.leftEye, .rightEye], [.leftShoulder, .rightShoulder], [.leftHip, .rightHip], [.leftKnee], [.rightKnee], [.leftAnkle], [.rightAnkle]]
            } else {
                // the side nearer to the camera is the one seen better
                let left = frame[image: .leftShoulder].visibility >= frame[image: .rightShoulder].visibility
                chains = [left ? [.leftEar, .leftShoulder, .leftHip, .leftKnee, .leftAnkle] : [.rightEar, .rightShoulder, .rightHip, .rightKnee, .rightAnkle]]
            }
            for c in chains {
                let p = c.compactMap(point)
                if p.count > 1 {
                    var path = Path()
                    path.addLines(p)
                    ctx.stroke(path, with: .color(lineColor), style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
                }
                for q in p { ctx.fill(Path(ellipseIn: CGRect(x: q.x - 6, y: q.y - 6, width: 12, height: 12)), with: .color(dotColor)) }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
