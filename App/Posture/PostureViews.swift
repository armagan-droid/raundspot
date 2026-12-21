import SoloCapture
import SoloEngine
import SwiftData
import SwiftUI

// specs/12 P0–P3. Language rules: specs/07 "Dil kuralları" (forbidden-phrase test).

/// P0: the İlerleme tab's card, then the past results by date.
struct PostureSection: SwiftUI.View {
    @Query(sort: \PostureRecord.takenAt, order: .reverse) private var records: [PostureRecord]
    @Environment(\.modelContext) private var context
    @State private var measuring = false

    var body: some SwiftUI.View {
        Section("posture.title") {
            VStack(alignment: .leading, spacing: 8) {
                if let last = records.first {
                    Text("posture.last \(last.takenAt.formatted(date: .abbreviated, time: .omitted))").font(.headline)
                    Text("posture.marked_count \(last.bands.values.filter { $0 == PostureBand.marked.rawValue }.count)")
                        .font(.callout).foregroundStyle(.secondary)
                } else {
                    Text("posture.intro").font(.headline)
                }
                Button { measuring = true } label: { Label("posture.start", systemImage: "figure.stand") }
                    .buttonStyle(AccentButtonStyle())
            }
            .padding(.vertical, 4)
            ForEach(records) { r in
                NavigationLink { PostureResultView(record: r).navigationTitle(Text(r.takenAt, style: .date)) } label: {
                    Text(r.takenAt, style: .date)
                }
            }
        }
        .fullScreenCover(isPresented: $measuring) {
            PostureFlowView(model: PostureModel(source: CameraFrameSource(position: .front), context: context))
        }
    }
}

/// P1 → P2 → P3.
struct PostureFlowView: SwiftUI.View {
    @State var model: PostureModel
    @Environment(\.dismiss) private var dismiss
    @State private var checks = Set<Int>()

    static let prepItems: [LocalizedStringKey] = ["posture.prep.clothes", "posture.prep.hair", "posture.prep.shoes", "posture.prep.phone"]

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
            if let r = model.savedRecord { ScrollView { PostureResultView(record: r).padding() }.navigationTitle(Text("posture.title")) }
        case .cameraDenied: Text("training.camera.denied").padding()
        case .cameraFailed: Text("training.camera.failed").padding()
        default: measuring
        }
    }

    /// P1: the user's confirmations and the tilt gauge.
    private var prep: some SwiftUI.View {
        Form {
            Section {
                ForEach(Self.prepItems.indices, id: \.self) { i in
                    Toggle(isOn: Binding(get: { checks.contains(i) }, set: { if $0 { checks.insert(i) } else { checks.remove(i) } })) {
                        Text(Self.prepItems[i])
                    }
                }
            } header: { Text("posture.prep.title") } footer: { Text("posture.prep.footer") }
            Section {
                TiltGauge(deg: model.tiltDeg)
                if model.tiltWarning { Text("posture.tilt.warning").foregroundStyle(.orange) }
            }
            Section {
                Button { Task { await model.begin() } } label: { Label("posture.start", systemImage: "play.fill").frame(maxWidth: .infinity) }
                    .buttonStyle(AccentButtonStyle())
                    .disabled(checks.count < Self.prepItems.count)
            } footer: {
                Text("posture.disclaimer")
            }
        }
        .navigationTitle(Text("posture.title"))
    }

    /// P2: camera, skeleton, instruction, progress and the gate's hint.
    private var measuring: some SwiftUI.View {
        ZStack {
            Color.black.ignoresSafeArea()
            if let camera = (model.source as? CameraFrameSource)?.camera {
                CameraPreview(camera: camera).ignoresSafeArea()
            }
            SkeletonOverlay(frame: model.frame, aspect: model.aspect, mirrored: model.source.isFrontCamera, minVisibility: PostureRules.minVisibility)
            VStack(spacing: 12) {
                Text(model.instruction).font(.title2.bold()).multilineTextAlignment(.center).foregroundStyle(.white)
                    .padding().background(.black.opacity(0.5), in: .rect(cornerRadius: 14))
                if model.tiltWarning { Text("posture.tilt.warning").font(.headline).foregroundStyle(.orange) }
                Spacer()
                if let w = model.window {
                    ProgressRing(progress: Self.progress(w.phase), measuring: Self.isMeasuring(w.phase))
                    if let issue = w.lastIssue { Text(Self.hint(issue)).font(.headline).foregroundStyle(.white) }
                }
            }
            .padding()
        }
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
        .frame(width: 96, height: 96)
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

/// P3: each measure's band and text, the figure, the findings, the disclaimer and the numbers.
struct PostureResultView: SwiftUI.View {
    let record: PostureRecord
    @State private var details = false

    var body: some SwiftUI.View {
        VStack(alignment: .leading, spacing: 16) {
            PostureFigure(record: record).frame(height: 220).frame(maxWidth: .infinity)
            ForEach(PostureMeasure.allCases, id: \.self) { m in
                let band = PostureStore.band(record, m)
                HStack {
                    Text(Self.name(m))
                    Spacer()
                    Text(Self.band(band)).foregroundStyle(band == .marked ? .orange : band == .unclear ? .secondary : .primary)
                }
                .accessibilityElement(children: .combine)
            }
            let flags = record.flags.compactMap(PostureMeasure.init(rawValue:))
            if !flags.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("posture.findings").font(.headline)
                    ForEach(flags, id: \.self) { Text(Self.finding($0)) }
                    Text("posture.program_later").font(.callout).foregroundStyle(.secondary)
                }
            }
            Text("posture.disclaimer").font(.callout).padding().background(Theme.cardSurface, in: .rect(cornerRadius: 12))
            DisclosureGroup("posture.details", isExpanded: $details) {
                ForEach(PostureMeasure.allCases, id: \.self) { m in
                    LabeledContent(Self.name(m), value: record.measures[m.rawValue].map { $0.formatted(.number.precision(.fractionLength(m.tolerance < 1 ? 3 : 1))) }
                                   ?? String(localized: "posture.band.unclear"))
                }
                LabeledContent("posture.quality", value: record.quality.formatted(.percent.precision(.fractionLength(0))))
            }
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
            case .balanced: (m, Theme.accent)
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
