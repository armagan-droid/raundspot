import SoloCapture
import SoloEngine
import SwiftData
import SwiftUI
import Testing
import UIKit
import Vision
@testable import GymSpotSolo

/// Snapshot tests of what a screen shows: the screen is drawn in a window and its picture is read with Vision's
/// on-device text recognition (no network), in TR and EN.
/// - AC-10.6: the medical notice on the first launch (O2), at every workout's start (S2) and in Settings.
/// - AC-8.7: every calorie display (Y1's `EnergyEstimate`, a move's `MoveEnergyLabel`) says "estimate".
@MainActor @Suite(.serialized) struct ScreenTextTests {
    nonisolated static let languages = ["tr", "en"]

    /// The words a screen shows, lower-cased, read from its picture.
    static func shownText<V: SwiftUI.View>(_ view: V, language: String, size: CGSize = CGSize(width: 393, height: 852),
                                                store: ModelContainer? = nil, name: String? = nil, dark: Bool = false) async throws -> String {
        let container = try store ?? SoloStore.container(inMemory: true)
        let host = UIHostingController(rootView: view.tint(Theme.accentText).environment(\.locale, Locale(identifier: language)).modelContainer(container))
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(origin: .zero, size: size)
        window.rootViewController = host
        window.overrideUserInterfaceStyle = dark ? .dark : .light
        window.makeKeyAndVisible()
        defer { window.isHidden = true }
        try await Task.sleep(for: .milliseconds(400))
        let image = UIGraphicsImageRenderer(bounds: window.bounds).image { _ in _ = window.drawHierarchy(in: window.bounds, afterScreenUpdates: true) }
        let cg = try #require(image.cgImage)
        if let dir = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"] {
            try? image.pngData()?.write(to: URL(fileURLWithPath: dir).appendingPathComponent("screen-\(name ?? "\(V.self)")-\(language).png".replacingOccurrences(of: "<", with: "_").replacingOccurrences(of: ">", with: "_").replacingOccurrences(of: " ", with: "")))
        }
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.recognitionLanguages = [language == "tr" ? "tr-TR" : "en-US"]
        request.usesLanguageCorrection = false
        try VNImageRequestHandler(cgImage: cg).perform([request])
        let lines = (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }
        let text = lines.joined(separator: " ").lowercased(with: Locale(identifier: language))
        // a key shown instead of its text (an interpolated `LocalizedStringKey` looks up the wrong key)
        #expect(text.range(of: #"\b[a-z]+\.[a-z_]+\.[a-z0-9_]+\b"#, options: .regularExpression) == nil, "raw key on screen [\(language)]: \(text)")
        return text
    }

    /// Whether the read text has the words. Text recognition mixes up ı/i and ğ/g ("hazırlik"), so both sides are folded
    /// as in H5's search; the catalog's spelling is not this test's subject.
    static func reads(_ text: String, _ words: String) -> Bool { MoveLibraryFilter.fold(text).contains(MoveLibraryFilter.fold(words)) }

    static func medical(_ language: String) -> String { language == "tr" ? "tıbbi tavsiye değildir" : "not medical advice" }

    @Test(arguments: languages) func firstLaunchShowsTheMedicalNotice(_ language: String) async throws {
        let text = try await Self.shownText(OnboardingView(step: .safety), language: language)
        #expect(Self.reads(text, Self.medical(language)), "O2 [\(language)]: \(text)")
    }

    @Test(arguments: languages) func workoutStartShowsTheMedicalNotice(_ language: String) async throws {
        let clock = ManualClock()
        let source = SequenceFrameSource(sequence: try FakeCameraTests.slips(), clock: clock)
        let model = TrainingModel(single: try #require(ExerciseCatalog.pack("slip_left")), source: source, clock: clock)
        defer { model.close() }
        #expect(!model.spaceConfirmed)
        let text = try await Self.shownText(TrainingView(model), language: language)
        #expect(Self.reads(text, Self.medical(language)), "S2 [\(language)]: \(text)")
        // the card in H5 leaves the how-to out: it is here, before the user agrees
        #expect(Self.reads(text, language == "tr" ? "nasıl yapılır" : "how to do it"), "S2 [\(language)]: \(text)")
        #expect(Self.reads(text, "2×2") || Self.reads(text, "2x2"), "S2 [\(language)]: \(text)")
        #expect(Self.reads(text, language == "tr" ? "alan güvenli" : "the space is safe"), "S2 [\(language)]: \(text)")
    }

    @Test(arguments: languages) func settingsShowTheMedicalNotice(_ language: String) async throws {
        let text = try await Self.shownText(SettingsView(), language: language, size: CGSize(width: 393, height: 1600))
        #expect(Self.reads(text, Self.medical(language)), "A [\(language)]: \(text)")
    }

    /// AC-6.13: Y1's fresh and fatigued reflex, numbers only, in both languages; the workout is listed.
    @Test(arguments: languages) func freshAndFatiguedReflex(_ language: String) async throws {
        let c = ReflexFatigueComparison(fresh: .init(hits: 14, total: 15, medianRtMs: 380), tired: .init(hits: 11, total: 15, medianRtMs: 450),
                                        hitPointsChange: -20, rtChangeMs: 70)
        let text = try await Self.shownText(VStack { FatigueComparisonView(c: c) }.padding(), language: language)
        #expect(Self.reads(text, language == "tr" ? "dinç" : "fresh") && Self.reads(text, "14/15") && Self.reads(text, "450 ms"), "Y1 [\(language)]: \(text)")
        #expect(Self.reads(text, "+70 ms"), "Y1 [\(language)]: \(text)")
        #expect(ExerciseCatalog.workouts(ExerciseCatalog.load()).contains { $0.id == "yorgun_refleks" })
    }

    @Test(arguments: languages) func caloriesAreAlwaysAnEstimate(_ language: String) async throws {
        let text = try await Self.shownText(VStack { EnergyEstimate(kcal: 237) }.padding(), language: language)
        #expect(Self.reads(text, "kcal") && Self.reads(text, language == "tr" ? "tahmin" : "estimate"), "Y1 [\(language)]: \(text)")
    }

    /// AC-8.9: H5's rows say ten minutes' kcal as an estimate with a weight, and nothing without one.
    @Test(arguments: languages) func movesShowTheirCalories(_ language: String) async throws {
        let tr = language == "tr"
        let packs = ["burpee", "squat"].compactMap(ExerciseCatalog.pack)
        let library = NavigationStack { MoveLibrary(packs: packs, start: { _ in }) }
        let with = try await Self.shownText(library.environment(\.estimateWeightKg, 70), language: language)
        #expect(Self.reads(with, tr ? "75 kcal (tahmin)" : "75 kcal (estimate)"), "H5 [\(language)]: \(with)")
        #expect(Self.reads(with, tr ? "35 kcal (tahmin)" : "35 kcal (estimate)"), "H5 [\(language)]: \(with)")
        let without = try await Self.shownText(library, language: language)
        #expect(!Self.reads(without, "kcal") && Self.reads(without, tr ? "kilonu girersen" : "enter your weight"), "H5 [\(language)]: \(without)")
        let burpee = try #require(packs.first)
        #expect(MoveTile.spoken(burpee, weightKg: 70).contains("kcal") && !MoveTile.spoken(burpee).contains("kcal"))
    }

    /// P1 asks whose body it draws while the profile has no choice (specs/07 "Vücut çizimi"); O3 and H1 no longer ask.
    @Test(arguments: languages) func theBodyIsAsked(_ language: String) async throws {
        let words = language == "tr" ? ["vücut çizimi", "kadın", "erkek"] : ["body drawing", "woman", "man"]
        for chosen in [nil, "female"] {
            let c = try SoloStore.container(inMemory: true)
            let p = Profile(createdAt: Date())
            p.figure = chosen
            c.mainContext.insert(p)
            try c.mainContext.save()
            let model = PostureModel(source: PostureFlowTests.StillSource(), context: c.mainContext)
            let text = try await Self.shownText(PostureFlowView(model: model).environment(\.figureStyle, chosen.flatMap(FigureStyle.init)), language: language,
                                                size: CGSize(width: 393, height: 1400), store: c, name: "p1-\(chosen ?? "ask")", dark: chosen != nil)
            for w in words { #expect(Self.reads(text, w) == (chosen == nil), "P1 \(w) [\(language)]: \(text)") }
        }
        let stance = try await Self.shownText(OnboardingView(step: .stance), language: language)
        #expect(!Self.reads(stance, words[0]), "O3 [\(language)]: \(stance)")
        let weight = try await Self.shownText(OnboardingView(step: .weight), language: language)
        #expect(Self.reads(weight, language == "tr" ? "Sağlık'tan al" : "Get from Health"), "O5 [\(language)]: \(weight)")
        _ = try await Self.shownText(SettingsView(), language: language, size: CGSize(width: 393, height: 1500), store: try { () throws -> ModelContainer in
            let c = try SoloStore.container(inMemory: true)
            c.mainContext.insert(Profile(createdAt: Date()))
            return c
        }(), name: "settings", dark: true)
        let library = NavigationStack { MoveLibrary(packs: ["squat", "slip_left", "pushup", "teep"].compactMap(ExerciseCatalog.pack), start: { _ in }) }
        _ = try await Self.shownText(library, language: language, name: "h5")
    }

    /// H1, İlerleme and P1–P3 as tidied (specs/12): no raw key, and each page's own words are on it.
    @Test(arguments: languages) func tidiedScreens(_ language: String) async throws {
        let tr = language == "tr"
        let home = try await Self.shownText(RootView(), language: language, size: CGSize(width: 393, height: 1500))
        #expect(Self.reads(home, tr ? "diğer antrenmanlar" : "other workouts") && Self.reads(home, tr ? "antrenmanlarım" : "my workouts"), "H1 [\(language)]: \(home)")
        #expect(Self.reads(home, tr ? "refleks çalış" : "train reflexes"), "H1 [\(language)]: \(home)")
        #expect(!Self.reads(home, tr ? "taslak" : "draft"))
        let progress = try await Self.shownText(ProgressHome(), language: language)
        #expect(Self.reads(progress, tr ? "duruş gözlemi" : "posture observation"), "G1 [\(language)]: \(progress)")
        let c = try SoloStore.container(inMemory: true)
        let model = PostureModel(source: PostureFlowTests.StillSource(), context: c.mainContext)
        let prep = try await Self.shownText(PostureFlowView(model: model), language: language)
        #expect(Self.reads(prep, tr ? "hazırlık" : "before you start"), "P1 [\(language)]: \(prep)")
        model.startFront(0)
        var person = StandingBody()
        model.receive([person.frame(.front, t: 0)], 0)
        _ = try await Self.shownText(VStack { PostureFlowView(model: model) }, language: language)
        let front: [PostureMeasure: Double?] = [.shoulderTilt: 5, .hipTilt: 1, .headTilt: 3.5, .headShift: 0.02, .kneeInward: 0.01]
        let side = PostureRun(view: .side, values: [.headForward: 0.25, .shoulderForward: 0.05, .trunkLean: 3], quality: 0.9)
        let rec = PostureStore.save(PostureAssessor.result(front: front, side: side, quality: 0.9), tiltDeg: 0, context: c.mainContext)
        let result = try await Self.shownText(ScrollView { PostureResultView(record: rec).padding(20) }.background(Theme.pageBackground), language: language,
                                              size: CGSize(width: 393, height: 1300), name: "p3", dark: tr)
        #expect(Self.reads(result, tr ? "belirgin fark" : "marked") || Self.reads(result, "clear"), "P3 [\(language)]: \(result)")
        #expect(Self.reads(result, tr ? "sağlık değerlendirmesi değildir" : "not a health"), "P3 [\(language)]: \(result)")
    }

    /// H1 and G1 with a history (specs/12): the last set's median and level, the earlier weeks' range, this week's count.
    @Test(arguments: languages) func pagesWithAHistory(_ language: String) async throws {
        let tr = language == "tr"
        let store = try SoloStore.container(inMemory: true)
        let make = ProgressStatsTests()
        let week = 7 * 86_400.0, now = Date()
        let set = [455.0, 430, 468, 410, 398, 442, 425, 377, 412, 520, 405, 391, 408, 402, 436]
        for (back, ms) in [(1, 429.0), (2, 424), (3, 440), (5, 452)] {
            try make.session(store, at: now.addingTimeInterval(-Double(back) * week), reflex: (1, [(.correct, ms), (.wrong, ms)]))
        }
        try make.session(store, at: now.addingTimeInterval(-3 * week), technique: ("slip_left", [(.valid, []), (.valid, []), (.faulty, ["guard_drop"])]))
        try make.session(store, at: now, reflex: (1, set.map { (.correct, $0) }))
        // text recognition misreads the compressed large digits ("112"): the value is checked in the data, the picture for its last two
        let newest = try store.mainContext.fetch(FetchDescriptor<StoredSession>(sortBy: [SortDescriptor(\.startedAt, order: .reverse)]))
        #expect(ProgressStats.lastReflex(newest)?.medianMs == 412)
        let home = try await Self.shownText(RootView(), language: language, size: CGSize(width: 393, height: 1500), store: store, name: "home", dark: true)
        #expect(Self.reads(home, "12") && Self.reads(home, tr ? "seviye 1" : "level 1"), "H1 [\(language)]: \(home)")
        #expect(Self.reads(home, tr ? "son setteki 15" : "last set's 15") || Self.reads(home, "15"), "H1 [\(language)]: \(home)")
        let progress = try await Self.shownText(ProgressHome(), language: language, size: CGSize(width: 393, height: 1500), store: store, name: "progress", dark: true)
        #expect(Self.reads(progress, "12") && Self.reads(progress, "424") && Self.reads(progress, "452"), "G1 [\(language)]: \(progress)")
    }

    /// AC-10.6: the notice is read without scrolling on the smallest screen and with the phone on its side.
    @Test(arguments: languages) func theMedicalNoticeNeedsNoScrolling(_ language: String) async throws {
        for (name, size) in [("s2-small", CGSize(width: 375, height: 667)), ("s2-wide", CGSize(width: 667, height: 375))] {
            let model = TrainingModel(single: try #require(ExerciseCatalog.pack("slip_left")),
                                      source: SequenceFrameSource(sequence: try FakeCameraTests.slips(), clock: ManualClock()), clock: ManualClock())
            defer { model.close() }
            let text = try await Self.shownText(TrainingView(model), language: language, size: size, name: name)
            #expect(Self.reads(text, Self.medical(language)), "\(name) [\(language)]: \(text)")
        }
    }

    /// T1 and T2 with the fake camera: the move's name and set beside the counter.
    @Test func theLiveSetShowsItsMove() async throws {
        let seq = try FakeCameraTests.slips()
        let pack = try #require(ExerciseCatalog.pack("slip_left"))
        let clock = ManualClock(startMs: 5_000_000)
        let source = SequenceFrameSource(sequence: seq, clock: clock)
        let model = TrainingModel(single: pack, source: source, clock: clock)
        defer { model.close() }
        await model.confirmSpace()
        func run(until done: () -> Bool) {
            for _ in 0..<Int(60 * seq.fps) where !done() {
                clock.advance(byMs: 1000 / seq.fps)
                source.pump()
                model.tick()
            }
        }
        run { model.state == .ready }
        _ = try await Self.shownText(TrainingView(model), language: "tr", name: "t1")
        model.act(.start)
        run { model.snapshot.counted >= 2 }
        for (name, size) in [("t2", CGSize(width: 393, height: 852)), ("t2-wide", CGSize(width: 852, height: 393))] {
            let text = try await Self.shownText(TrainingView(model), language: "tr", size: size, name: name)
            #expect(Self.reads(text, "set 1/"), "\(name): \(text)")
        }
    }

    /// AC-12.16: a guided move says it is not counted; its rest and the cool-down do not.
    @Test(arguments: languages) func guidedMovesSayTheyAreNotCounted(_ language: String) async throws {
        let tr = language == "tr"
        let home = try #require(ExerciseCatalog.workouts(ExerciseCatalog.load()).first { $0.id == "evde_muay_thai" })
        let round = try #require(home.blocks.first { $0.steps.contains { $0.textKey == "guided.combo_jab_cross_knee" } })
        let steps = [try #require(round.steps.first), try #require(round.steps.last)]
        let clock = ManualClock()
        let w = Workout(id: "g", name: home.name, estimatedMinutes: 1, blocks: [.guided(steps: steps), try #require(home.blocks.last)])
        let model = TrainingModel(workout: w, packs: [:], source: SequenceFrameSource(sequence: try FakeCameraTests.slips(), clock: clock), clock: clock)
        defer { model.close() }
        await model.confirmSpace()
        model.tick()
        let note = tr ? "sayılmıyor" : "not counted"
        // the first step runs from its start, also without a camera
        #expect(model.stepTitle == "training.guided.title" && model.secondsLeft == 15)
        let move = try await Self.shownText(TrainingView(model), language: language, name: "guided-move")
        #expect(Self.reads(move, note) && Self.reads(move, model.stepText), "S3 [\(language)]: \(move)")
        clock.advance(byMs: 15_100)
        model.tick()
        #expect(model.stepTitle == "training.rest.title")
        let rest = try await Self.shownText(TrainingView(model), language: language, name: "guided-rest")
        #expect(!Self.reads(rest, note), "rest [\(language)]: \(rest)")
        clock.advance(byMs: 45_100)
        model.tick()
        #expect(model.stepTitle == "training.cooldown.title")
        let cool = try await Self.shownText(TrainingView(model), language: language, name: "guided-cooldown")
        #expect(!Self.reads(cool, note), "cool-down [\(language)]: \(cool)")
    }

    /// H5 and T1 of an equipment move: the group, the equipment's name and the weight the user types.
    @Test(arguments: languages) func equipmentMovesShowWhatTheyNeed(_ language: String) async throws {
        let tr = language == "tr", packs = ExerciseCatalog.load()
        let grid = try await Self.shownText(NavigationStack { MoveLibrary(packs: packs.filter { $0.pack.equipment != nil }, start: { _ in }) },
                                            language: language, size: CGSize(width: 393, height: 1700), name: "equipment")
        #expect(Self.reads(grid, tr ? "Dambıl" : "Dumbbell") && Self.reads(grid, tr ? "Lastik" : "Band"), "H5 [\(language)]: \(grid)")
        let store = try SoloStore.container(inMemory: true)
        let recorder = SessionRecorder(context: store.mainContext, info: RecordContext(workoutVersion: nil, sport: "muay_thai", stance: "orthodox",
                                       appVersion: "t", blockKind: { _ in "conditioning" }, catalog: { _ in nil }))
        let seq = try FakeCameraTests.slips(), clock = ManualClock(startMs: 5_000_000)
        let source = SequenceFrameSource(sequence: seq, clock: clock)
        let model = TrainingModel(single: try #require(ExerciseCatalog.pack("db_shoulder_press")), recorder: recorder, source: source, clock: clock)
        defer { model.close() }
        await model.confirmSpace()
        for _ in 0..<Int(30 * seq.fps) where model.state != .ready {
            clock.advance(byMs: 1000 / seq.fps)
            source.pump()
            model.tick()
        }
        try #require(model.state == .ready)
        #expect(model.usesDumbbell && model.loadKg == 0)
        model.setLoad(8)
        let t1 = try await Self.shownText(TrainingView(model), language: language, name: "t1-load")
        #expect(Self.reads(t1, "8 kg"), "T1 [\(language)]: \(t1)")
        model.act(.start)
        for _ in 0..<Int(10 * seq.fps) where model.state != .active {
            clock.advance(byMs: 1000 / seq.fps)
            source.pump()
            model.tick()
        }
        #expect(model.state == .active && recorder.lastLoad("db_shoulder_press") == 8)
    }
}
