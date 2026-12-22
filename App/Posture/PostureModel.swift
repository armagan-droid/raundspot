import CoreMotion
import Foundation
import SoloCapture
import SoloEngine
import SwiftData
import SwiftUI

// specs/07, specs/12 P1–P3: the posture observation's flow. The engine
// (`SoloEngine/Posture`) measures; this model runs the camera, the motion
// sensor and the steps, and stores only the numbers (specs/07 "Veri ve gizlilik").

@MainActor @Observable final class PostureModel: Identifiable {
    let id = UUID()
    enum Stage: Equatable {
        /// P1.
        case prep
        /// P2, front: run index 0–2.
        case front(Int)
        /// "Bir adım at, geri gel" between the front runs.
        case stepAway
        /// P2, side.
        case side
        /// P3.
        case result(PostureResult)
        case cameraDenied
        case cameraFailed
    }

    private(set) var stage: Stage = .prep
    private(set) var window: PostureWindow?
    private(set) var frame: Frame?
    private(set) var aspect: Double = 9.0 / 16.0
    /// The phone's sideways tilt as the engine corrects it (°).
    private(set) var tiltDeg: Double = 0
    private(set) var savedRecord: PostureRecord?
    private var frontRuns: [PostureRun] = []
    private var track: PersonTrack?
    private var lowestQuality = 1.0
    private var stepTask: Task<Void, Never>?
    /// The spoken hint's rules (specs/07 "Sesli ipucu").
    private var hints = PostureHintVoice()

    let source: FrameSource
    private let context: ModelContext
    private let speech = SpeechOut(language: Lang.code)
    private let motion = CMMotionManager()

    init(source: FrameSource, context: ModelContext) {
        self.source = source
        self.context = context
    }

    var tiltWarning: Bool { Swift.abs(tiltDeg) > PostureRules.tiltWarningDeg }

    // MARK: - Motion (specs/07 "Kamera eğikse")

    func startMotion() {
        guard motion.isDeviceMotionAvailable else { return }
        motion.deviceMotionUpdateInterval = 0.1
        motion.startDeviceMotionUpdates(to: .main) { [weak self] m, _ in
            guard let self, let g = m?.gravity else { return }
            MainActor.assumeIsolated { self.setTilt(gravityX: g.x, gravityY: g.y) }
        }
    }

    /// Clockwise tilt of the phone seen from its screen, from the nearest quarter turn (the image is upright in
    /// landscape too); the front camera's unmirrored image turns the other way. A phone lying flat has no tilt to read.
    func setTilt(gravityX: Double, gravityY: Double) {
        guard hypot(gravityX, gravityY) > 0.3 else { return }
        let device = atan2(gravityX, -gravityY) * 180 / .pi
        let tilt = device - (device / 90).rounded() * 90
        tiltDeg = source.isFrontCamera ? -tilt : tilt
        window?.tiltDeg = tiltDeg
    }

    // MARK: - Steps

    func begin() async {
        if source.needsCameraAccess {
            guard await CameraSession.requestAccess() else {
                stage = .cameraDenied
                return
            }
        }
        do {
            try source.start { [weak self] candidates, t in
                if Thread.isMainThread {
                    MainActor.assumeIsolated { self?.receive(candidates, t) }
                } else {
                    Task { @MainActor in self?.receive(candidates, t) }
                }
            }
        } catch {
            stage = .cameraFailed
            return
        }
        speech.activate()
        UIApplication.shared.isIdleTimerDisabled = true
        startFront(0)
    }

    func stop() {
        stepTask?.cancel()
        source.stop()
        motion.stopDeviceMotionUpdates()
        speech.deactivate()
        UIApplication.shared.isIdleTimerDisabled = false
    }

    private func say(_ key: String.LocalizationValue) { speech.say(String(localized: key)) }

    func startFront(_ i: Int) {
        stage = .front(i)
        window = PostureWindow(view: .front, tiltDeg: tiltDeg)
        say(i == 2 ? "posture.say.again" : "posture.say.front")
    }

    func startSide() {
        stage = .side
        window = PostureWindow(view: .side, tiltDeg: tiltDeg)
        say("posture.say.side")
    }

    func receive(_ candidates: [Frame], _ t: Double) {
        let selection = selectPerson(candidates, track: track)
        track = selection.track
        frame = selection.frame
        if let f = selection.frame ?? candidates.first { aspect = f.imageAspect }
        guard var w = window else { return }
        if let f = selection.frame {
            w.push(PostureSample(frame: f, ambiguousPerson: selection.ambiguous))
        } else {
            w.pushNoPerson(t: t, ambiguous: selection.ambiguous)
        }
        window = w
        if case .waiting = w.phase, let issue = hints.push(w.lastIssue, t: t) { say(Self.hintKey(issue)) }
        switch w.phase {
        case .done(let run): finished(run)
        case .retry:
            say("posture.say.still")
            window = PostureWindow(view: w.view, tiltDeg: tiltDeg)
        default: break
        }
    }

    /// A window's result: the next step (specs/07 "Ölçüm protokolü").
    func finished(_ run: PostureRun) {
        window = nil
        lowestQuality = min(lowestQuality, run.quality)
        if run.view == .side {
            complete(side: run)
            return
        }
        frontRuns.append(run)
        if frontRuns.count == 1 {
            stage = .stepAway
            say("posture.say.step")
            stepTask = Task { [weak self] in
                try? await Task.sleep(for: .seconds(5))
                guard !Task.isCancelled else { return }
                self?.startFront(1)
            }
            return
        }
        switch PostureAssessor.resolveFront(frontRuns) {
        case .needsAnother where frontRuns.count < 3: startFront(frontRuns.count)
        default: startSide()
        }
    }

    private func complete(side: PostureRun) {
        let front: [PostureMeasure: Double?]
        if case .resolved(let v) = PostureAssessor.resolveFront(frontRuns) { front = v } else { front = [:] }
        let result = PostureAssessor.result(front: front, side: side, quality: lowestQuality)
        savedRecord = PostureStore.save(result, tiltDeg: tiltDeg, context: context)
        stage = .result(result)
        say("posture.say.done")
        source.stop()
    }

    static func hintKey(_ i: PostureWindow.Issue) -> String.LocalizationValue {
        switch i {
        case .notVisible: "posture.hint.visible"
        case .wrongView: "posture.hint.view"
        case .moving: "posture.say.still"
        case .ambiguousPerson: "posture.hint.person"
        }
    }

    /// 1–3 for the step indicator: front, front again (and a third run), side.
    var step: Int? {
        switch stage {
        case .front(let i): i == 0 ? 1 : 2
        case .stepAway: 2
        case .side: 3
        default: nil
        }
    }

    /// The step's spoken instruction, also on screen.
    var instruction: LocalizedStringKey {
        switch stage {
        case .front(let i): i == 2 ? "posture.say.again" : "posture.say.front"
        case .stepAway: "posture.say.step"
        case .side: "posture.say.side"
        default: ""
        }
    }
}

/// When a gate problem is spoken: after it has lasted 3 s, and again at the earliest 8 s later (specs/07, rule 5).
struct PostureHintVoice {
    static let afterMs = 3000.0
    static let cooldownMs = 8000.0
    private var issue: PostureWindow.Issue?
    private var since = 0.0
    private var lastSpoken = -Double.infinity

    /// The issue to speak now, if any.
    mutating func push(_ i: PostureWindow.Issue?, t: Double) -> PostureWindow.Issue? {
        if i != issue {
            issue = i
            since = t
        }
        guard let i, t - since >= Self.afterMs, t - lastSpoken >= Self.cooldownMs else { return nil }
        lastSpoken = t
        return i
    }
}

/// The result as stored (specs/11 `PostureAssessment`): numbers, bands, flags, quality; nothing else.
enum PostureStore {
    @discardableResult
    static func save(_ r: PostureResult, tiltDeg: Double, context: ModelContext, now: Date = Date()) -> PostureRecord {
        var measures: [String: Double] = [:]
        for (m, v) in r.values { if let v = v { measures[m.rawValue] = v } }
        let rec = PostureRecord(takenAt: now, measures: measures, bands: Dictionary(uniqueKeysWithValues: r.bands.map { ($0.key.rawValue, $0.value.rawValue) }),
                                flags: r.flags.map(\.rawValue), quality: r.quality, tiltDeg: tiltDeg)
        context.insert(rec)
        try? context.save()
        return rec
    }

    /// "Duruş gözlemi sonuçlarını sil": every result goes, and with it any program flag (specs/07, AC-7.6).
    static func deleteAll(_ context: ModelContext) throws {
        for r in try context.fetch(FetchDescriptor<PostureRecord>()) { context.delete(r) }
        try context.save()
    }

    static func band(_ r: PostureRecord, _ m: PostureMeasure) -> PostureBand {
        r.bands[m.rawValue].flatMap(PostureBand.init(rawValue:)) ?? .unclear
    }
}
