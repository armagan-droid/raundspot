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
        Section("posture.title") {
            HStack(spacing: 14) {
                Image(systemName: "figure.stand").font(.title).foregroundStyle(Theme.accent).frame(width: 36).accessibilityHidden(true)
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
        }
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
        }
        .navigationTitle(Text("posture.history"))
    }
}

/// P1 → P2 → P3.
struct PostureFlowView: SwiftUI.View {
    @State var model: PostureModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var checks = Set<Int>()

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
        .onAppear { model.startMotion() }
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
                        ForEach(Self.steps.indices, id: \.self) { i in
                            HStack(spacing: 12) {
                                Text(verbatim: "\(i + 1)").font(.headline.monospacedDigit()).foregroundStyle(.white)
                                    .frame(width: 28, height: 28).background(Theme.accent, in: .circle)
                                Text(Self.steps[i])
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                    .card()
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
                            Label("posture.tilt.warning", systemImage: "exclamationmark.triangle.fill").font(.callout).foregroundStyle(.orange)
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
            Button { Task { await model.begin() } } label: { Label("posture.start", systemImage: "play.fill").frame(maxWidth: .infinity) }
                .buttonStyle(AccentButtonStyle())
                .disabled(!ready)
                .opacity(ready ? 1 : 0.45)
                .padding(.horizontal, 20).padding(.vertical, 12)
                .background(.bar)
        }
        .navigationTitle(Text("posture.title"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func checkRow(_ i: Int) -> some SwiftUI.View {
        let on = checks.contains(i)
        return Button { if on { checks.remove(i) } else { checks.insert(i) } } label: {
            HStack(spacing: 12) {
                Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.title3).foregroundStyle(on ? Theme.accent : .secondary)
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

    /// P2: camera, skeleton, step and instruction above, progress and one hint below.
    private var measuring: some SwiftUI.View {
        ZStack {
            Color.black.ignoresSafeArea()
            // the preview and the skeleton share one frame, so the lines sit on the body
            ZStack {
                if let camera = (model.source as? CameraFrameSource)?.camera { CameraPreview(camera: camera) }
                SkeletonOverlay(frame: model.frame, aspect: model.aspect, mirrored: model.source.isFrontCamera, minVisibility: PostureRules.minVisibility)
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
            Image(systemName: "iphone").rotationEffect(.degrees(deg)).font(.title).foregroundStyle(Swift.abs(deg) > PostureRules.tiltWarningDeg ? .orange : Theme.accent)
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
            PostureFigure(record: record).frame(height: 200).card()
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
        case .balanced: .green
        case .mild: .primary
        case .marked: .orange
        case .unclear: .secondary
        }
    }

    static func name(_ m: PostureMeasure) -> LocalizedStringKey { LocalizedStringKey("posture.measure." + m.rawValue) }
    static func band(_ b: PostureBand) -> LocalizedStringKey { LocalizedStringKey("posture.band." + b.rawValue) }
    static func finding(_ m: PostureMeasure) -> LocalizedStringKey { LocalizedStringKey("posture.finding." + m.rawValue) }
}

/// A plain front figure with the shoulder and hip lines at the measured angles (no photo, specs/07).
struct PostureFigure: SwiftUI.View {
    let record: PostureRecord

    var body: some SwiftUI.View {
        // colors resolved here: the canvas closure is not on the main actor
        let colors = Dictionary(uniqueKeysWithValues: [PostureMeasure.shoulderTilt, .hipTilt, .kneeInward].map { m -> (PostureMeasure, Color) in
            switch PostureStore.band(record, m) {
            case .marked: (m, .orange)
            case .mild: (m, .yellow)
            case .balanced: (m, .green)
            case .unclear: (m, .gray)
            }
        })
        let shoulder = record.measures["shoulder_tilt"] ?? 0, hip = record.measures["hip_tilt"] ?? 0
        Canvas { ctx, size in
            let cx = size.width / 2, s = size.height
            func line(_ a: CGPoint, _ b: CGPoint, _ color: Color, _ w: CGFloat = 4) {
                var p = Path()
                p.move(to: a)
                p.addLine(to: b)
                ctx.stroke(p, with: .color(color), style: StrokeStyle(lineWidth: w, lineCap: .round))
            }
            func tilted(_ y: CGFloat, half: CGFloat, deg: Double) -> (CGPoint, CGPoint) {
                let dy = half * CGFloat(tan(deg * .pi / 180))
                return (CGPoint(x: cx - half, y: y + dy), CGPoint(x: cx + half, y: y - dy))
            }
            func color(_ m: PostureMeasure) -> Color { colors[m] ?? .gray }
            let sh = tilted(s * 0.28, half: s * 0.14, deg: shoulder)
            let hp = tilted(s * 0.58, half: s * 0.10, deg: hip)
            ctx.stroke(Path(ellipseIn: CGRect(x: cx - s * 0.06, y: s * 0.06, width: s * 0.12, height: s * 0.14)), with: .color(.secondary), lineWidth: 3)
            let neck = CGPoint(x: cx, y: s * 0.22)
            line(neck, CGPoint(x: (sh.0.x + sh.1.x) / 2, y: (sh.0.y + sh.1.y) / 2), .secondary, 3)
            line(CGPoint(x: (sh.0.x + sh.1.x) / 2, y: (sh.0.y + sh.1.y) / 2), CGPoint(x: (hp.0.x + hp.1.x) / 2, y: (hp.0.y + hp.1.y) / 2), .secondary, 3)
            for (a, b) in [(sh.0, hp.0), (sh.1, hp.1)] { line(a, CGPoint(x: a.x, y: b.y - s * 0.1), .secondary, 3) }
            for p in [hp.0, hp.1] { line(p, CGPoint(x: p.x, y: s * 0.96), color(.kneeInward), 3) }
            line(sh.0, sh.1, color(.shoulderTilt), 6)
            line(hp.0, hp.1, color(.hipTilt), 6)
        }
        .accessibilityHidden(true)
    }
}
