import AVFoundation
import SoloCapture
import SoloEngine
import SoloHealth
import SwiftData
import SwiftUI

/// First launch (specs/12 O1–O7, O9; O8 is v1.0). The health questions' answers stay in this view
/// and are never stored (specs/10, AC-10.7); only that they were shown is.
struct OnboardingView: SwiftUI.View {
    enum Step: Int, CaseIterable { case welcome, safety, stance, level, weight, health, camera, first }

    @Environment(\.modelContext) private var context
    @Environment(\.openURL) private var openURL
    @State private var step = Step.welcome
    @State private var adult = false
    @State private var answers: [Bool?] = [nil, nil, nil]
    @State private var stance = "orthodox"
    @State private var years = "beginner"
    @State private var goal = "balanced"
    @State private var weightEntry = WeightEntry()
    @State private var cameraAsked = false

    /// - Parameter step: the page to open on (tests); the first launch starts at O1.
    init(step: Step = .welcome) { _step = State(initialValue: step) }

    var body: some SwiftUI.View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) { page }
                    .padding(24)
                    .frame(maxWidth: 560, alignment: .leading)
            }
            .background(Theme.pageBackground)
            .safeAreaInset(edge: .bottom) { footer.padding() }
        }
    }

    @ViewBuilder private var page: some SwiftUI.View {
        switch step {
        case .welcome:
            Text(AppBrand.name).font(.display(64))
            Text("onboarding.welcome.line").font(.title3)
            Button("onboarding.language") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
        case .safety:
            Text("onboarding.safety.title").font(.display(40))
            Label("onboarding.safety.camera", systemImage: "lock.shield")
            Label("training.safety.medical", systemImage: "cross.case")
            Toggle("onboarding.safety.adult", isOn: $adult)
            Text("onboarding.health.title").font(.headline)
            ForEach(0..<3, id: \.self) { i in
                VStack(alignment: .leading) {
                    Text(LocalizedStringKey(String("onboarding.health.q\(i + 1)")))
                    Picker("", selection: $answers[i]) {
                        Text("onboarding.no").tag(Bool?.some(false))
                        Text("onboarding.yes").tag(Bool?.some(true))
                    }
                    .pickerStyle(.segmented)
                    .accessibilityLabel(Text(LocalizedStringKey(String("onboarding.health.q\(i + 1)"))))
                }
            }
            if answers.contains(true) { Text("onboarding.health.advice").font(.callout.bold()).foregroundStyle(Theme.warningText) }
        case .stance:
            Text("onboarding.stance.title").font(.display(40))
            Picker("onboarding.stance.title", selection: $stance) {
                Text("stance.orthodox").tag("orthodox")
                Text("stance.southpaw").tag("southpaw")
            }
            .pickerStyle(.inline)
            Button("onboarding.stance.unsure") { stance = "orthodox" }
            Text("onboarding.stance.later").font(.caption).foregroundStyle(.secondary)
        case .level:
            Text("onboarding.level.title").font(.display(40))
            Picker("onboarding.level.title", selection: $years) {
                Text("level.beginner").tag("beginner")
                Text("level.intermediate").tag("intermediate")
                Text("level.advanced").tag("advanced")
            }
            .pickerStyle(.inline)
            Text("onboarding.goal.title").font(.headline)
            Picker("onboarding.goal.title", selection: $goal) {
                Text("goal.defense").tag("defense")
                Text("goal.conditioning").tag("conditioning")
                Text("goal.balanced").tag("balanced")
            }
            .pickerStyle(.inline)
        case .weight:
            Text("onboarding.weight.title").font(.display(40))
            Text("onboarding.weight.why").font(.callout)
            TextField("onboarding.weight.placeholder", text: $weightEntry.text).keyboardType(.decimalPad).textFieldStyle(.roundedBorder)
            switch weightEntry.health {
            case .notAsked:
                Button("onboarding.weight.health") { readWeight() }.disabled(!LiveHealthStore.isAvailable)
            case .found(let kg):
                Text("onboarding.weight.found \(WeightEntry.format(kg))").font(.callout)
                Button("onboarding.weight.use") { weightEntry.useHealthWeight() }
                Text("onboarding.weight.use.note").font(.caption).foregroundStyle(.secondary)
            case .none:
                Text("onboarding.weight.none").font(.callout).foregroundStyle(.secondary)
            }
        case .health:
            Text("onboarding.healthkit.title").font(.display(40))
            Text("onboarding.healthkit.body").font(.callout)
            Button("onboarding.healthkit.allow") {
                Task { _ = await LiveHealthStore().requestAuthorization() }
            }
            .buttonStyle(AccentButtonStyle())
            .disabled(!LiveHealthStore.isAvailable)
            Text("onboarding.healthkit.later").font(.caption).foregroundStyle(.secondary)
        case .camera:
            Text("onboarding.camera.title").font(.display(40))
            Text("onboarding.camera.body").font(.callout)
            Button("onboarding.camera.allow") {
                Task {
                    _ = await CameraSession.requestAccess()
                    cameraAsked = true
                }
            }
            .buttonStyle(AccentButtonStyle())
            if cameraAsked, AVCaptureDevice.authorizationStatus(for: .video) != .authorized {
                Text("training.camera.denied").font(.callout).foregroundStyle(Theme.warningText)
            }
        case .first:
            Text("onboarding.first.title").font(.display(40))
            Text("onboarding.first.body").font(.callout)
        }
    }

    private var canGoOn: Bool {
        switch step {
        case .safety: adult && !answers.contains(nil)
        case .weight: weightEntry.text.isEmpty || weightEntry.kg != nil
        default: true
        }
    }

    /// O5 "Sağlık'tan al": asks for the weight only, then shows it; nothing is kept until the user takes it.
    private func readWeight() {
        Task {
            let store = LiveHealthStore()
            await store.requestWeightAuthorization()
            weightEntry.show(await store.latestBodyMass(), now: Date())
        }
    }

    private var footer: some SwiftUI.View {
        HStack {
            if step.rawValue > 0 { Button("onboarding.back") { step = Step(rawValue: step.rawValue - 1)! } }
            Spacer()
            if step == .weight || step == .health {
                Button("onboarding.not_now") { next() }
            }
            Button(step == .first ? "onboarding.finish" : "onboarding.next") { next() }
                .buttonStyle(AccentButtonStyle())
                .disabled(!canGoOn)
        }
        .frame(minHeight: 44)
    }

    private func next() {
        if let n = Step(rawValue: step.rawValue + 1) { step = n } else { finish() }
    }

    /// The profile, with what was confirmed; the health answers are not part of it (AC-10.7).
    private func finish() {
        let now = Date()
        let p = (try? context.fetch(FetchDescriptor<Profile>()).first) ?? {
            let p = Profile(createdAt: now)
            context.insert(p)
            return p
        }()
        p.stance = stance
        p.level = years
        p.goal = goal
        p.weightKg = weightEntry.kg
        p.adultConfirmedAt = now
        p.disclaimerShownVersion = 1
        p.healthScreeningShownAt = now
        try? context.save()
    }
}

/// O5's weight: what the user typed, or took from Apple Health with "Bu kiloyu kullan" (specs/08 "Kilo").
struct WeightEntry: Equatable {
    enum Health: Equatable { case notAsked, found(Double), none }

    var text = ""
    private(set) var health = Health.notAsked

    /// Only this goes to the profile.
    var kg: Double? {
        Double(text.replacingOccurrences(of: ",", with: ".")).flatMap { (30...300).contains($0) ? $0 : nil }
    }

    /// The latest weight of the last 90 days, shown only.
    mutating func show(_ latest: (kg: Double, date: Date)?, now: Date) {
        health = Energy.weight(healthKit: latest, profile: nil, now: now).map(Health.found) ?? .none
    }

    mutating func useHealthWeight() {
        if case .found(let kg) = health { text = Self.format(kg) }
    }

    static func format(_ kg: Double) -> String { kg.formatted(.number.precision(.fractionLength(0...1)).grouping(.never)) }
}
