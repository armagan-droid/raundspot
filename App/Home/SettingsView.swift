import SoloEngine
import SoloHealth
import SwiftData
import SwiftUI

/// Ayarlar (specs/12 A). The reflex cue has no switch, only a channel (specs/05 "İşaret kanalı").
struct SettingsView: SwiftUI.View {
    @Environment(\.modelContext) private var context
    @Environment(\.openURL) private var openURL
    @Query private var profiles: [Profile]
    @State private var confirmDelete = false
    @State private var confirmPosture = false
    @State private var healthDeleteFailed = false
    @State private var exportURL: URL?
    @State private var sheet: Sheet?

    enum Sheet: String, Identifiable { case privacy, terms, medical; var id: String { rawValue } }

    var body: some SwiftUI.View {
        NavigationStack {
            Form { Group {
                if let p = profiles.first { profileSections(p) }
                Section("settings.data") {
                    if let exportURL {
                        ShareLink(item: exportURL) { Label("settings.export.share", systemImage: "square.and.arrow.up") }
                    } else {
                        Button("settings.export") { export() }
                    }
                    Button("settings.delete_posture", role: .destructive) { confirmPosture = true }
                    Button("settings.delete_all", role: .destructive) { confirmDelete = true }
                }
                Section("settings.about") {
                    Button("settings.privacy_policy") { sheet = .privacy }
                    Button("settings.terms") { sheet = .terms }
                    Button("settings.medical") { sheet = .medical }
                    LabeledContent("settings.version", value: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")
                }
                #if DEBUG || BETA
                Section("settings.developer") {
                    Text("settings.developer.diagnostics").font(.callout)
                    #if RECORDING_MODE
                    NavigationLink("rec.title") { RecordingHome() }
                    #endif
                }
                #endif
                }.listRowBackground(Theme.cardSurface) }
                .themedPage()
            .navigationTitle(Text("tab.settings"))
            .confirmationDialog("settings.delete_all.confirm", isPresented: $confirmDelete, titleVisibility: .visible) {
                if DataPortability.healthWorkouts(context).isEmpty {
                    Button("settings.delete_all", role: .destructive) { try? DataPortability.deleteAll(context) }
                } else {
                    Button("health.delete.both", role: .destructive) {
                        Task {
                            do { try await DataPortability.deleteAll(context, health: LiveHealthStore()) } catch { healthDeleteFailed = true }
                        }
                    }
                    Button("health.delete.app_only", role: .destructive) { try? DataPortability.deleteAll(context) }
                }
            } message: {
                if !DataPortability.healthWorkouts(context).isEmpty { Text("settings.delete_all.health") }
            }
            .alert("health.delete.failed", isPresented: $healthDeleteFailed) {} message: { Text("health.delete.failed.body") }
            .confirmationDialog("settings.delete_posture.confirm", isPresented: $confirmPosture, titleVisibility: .visible) {
                Button("settings.delete_posture", role: .destructive) { try? PostureStore.deleteAll(context) }
            }
            .sheet(item: $sheet) { s in
                NavigationStack {
                    ScrollView { Text(LocalizedStringKey(String("settings.text.\(s.rawValue)"))).padding() }
                        .toolbar { Button("training.close") { sheet = nil } }
                }
            }
        }
    }

    @ViewBuilder private func profileSections(_ p: Profile) -> some SwiftUI.View {
        @Bindable var p = p
        Section("settings.language") {
            Button("onboarding.language") { if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) } }
        }
        Section("settings.you") {
            Picker("onboarding.stance.title", selection: $p.stance) {
                Text("stance.orthodox").tag("orthodox")
                Text("stance.southpaw").tag("southpaw")
            }
            VStack(alignment: .leading, spacing: 8) {
                Text("figure.title")
                FigurePicker(figure: $p.figure)
            }
            Picker("onboarding.level.title", selection: $p.level) {
                Text("level.beginner").tag("beginner")
                Text("level.intermediate").tag("intermediate")
                Text("level.advanced").tag("advanced")
            }
            Picker("onboarding.goal.title", selection: $p.goal) {
                Text("goal.defense").tag("defense")
                Text("goal.conditioning").tag("conditioning")
                Text("goal.balanced").tag("balanced")
            }
            LabeledContent("settings.weight") {
                TextField("onboarding.weight.placeholder", value: $p.weightKg, format: .number).keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
            }
            LabeledContent("settings.height") {
                TextField("settings.height.placeholder", value: $p.heightCm, format: .number).keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
            }
        }
        Section("settings.training") {
            Picker("settings.camera", selection: $p.camera) {
                Text("settings.camera.front").tag("front")
                Text("settings.camera.back").tag("back")
            }
            Toggle("settings.fault_voice", isOn: $p.faultCueVoice)
            Toggle("settings.result_tones", isOn: $p.resultTones)
            // specs/05 "İşaret kanalı": the cue is never off, only its channel chosen; screen-only needs the front camera
            Picker("settings.cue_channel", selection: $p.cueChannel) {
                ForEach(CueChannel.allowed(camera: p.camera), id: \.self) { c in
                    Text(LocalizedStringKey(String("settings.cue_channel.\(c.rawValue)"))).tag(c.rawValue)
                }
            }
            .onChange(of: p.camera) { _, camera in p.cueChannel = CueChannel.normalized(p.cueChannel, camera: camera).rawValue }
            Text("settings.cue_channel.footer").font(.caption).foregroundStyle(.secondary)
            Picker("settings.tempo", selection: $p.techniqueTempo) {
                Text("settings.tempo.slow").tag("slow")
                Text("settings.tempo.normal").tag("normal")
            }
        }
        Section("settings.health") {
            Text(LiveHealthStore.canWriteWorkouts ? "settings.health.on" : "settings.health.off").font(.callout)
            Button("onboarding.healthkit.allow") { Task { _ = await LiveHealthStore().requestAuthorization() } }
                .disabled(!LiveHealthStore.isAvailable)
            Button("settings.health.system") { if let url = URL(string: "x-apple-health://") { openURL(url) } }
        }
    }

    private func export() {
        guard let data = try? DataPortability.export(context) else { return }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("gymspot-solo-export.json")
        if (try? data.write(to: url, options: [.atomic, .completeFileProtection])) != nil { exportURL = url }
    }
}

extension CueChannel {
    /// The channels the camera allows (specs/05 "İşaret kanalı"): screen-only needs the screen in sight, so not with the back camera.
    static func allowed(camera: String) -> [CueChannel] { camera == "back" ? [.voiceScreen, .voice] : allCases }

    /// The stored channel as the camera allows it: an unknown value or screen-only on the back camera becomes the default.
    static func normalized(_ raw: String, camera: String) -> CueChannel {
        let c = CueChannel(rawValue: raw) ?? .voiceScreen
        return allowed(camera: camera).contains(c) ? c : .voiceScreen
    }
}
