import AVFoundation
import Foundation
import SoloEngine
import SwiftData
import Testing
@testable import GymSpotSolo

/// specs/07 in the app (AC-7.6, AC-12.11): the steps, what is stored, and deletion.
@MainActor @Suite struct PostureFlowTests {
    final class StillSource: FrameSource {
        var needsCameraAccess: Bool { false }
        var isFrontCamera: Bool { true }
        var dropped: Int { 0 }
        var horizontalFOVDegrees: Double? { nil }
        var captureSession: AVCaptureSession? { nil }
        func start(deliver: @escaping @Sendable ([Frame], Double) -> Void) throws {}
        func stop() {}
        func limitFrameRate(_ fps: Double) {}
    }

    func front(_ shoulder: Double) -> PostureRun {
        PostureRun(view: .front, values: [.shoulderTilt: shoulder, .hipTilt: 1, .headTilt: 1, .headShift: 0.02, .kneeInward: 0.01], quality: 0.95)
    }
    let side = PostureRun(view: .side, values: [.headForward: 0.25, .shoulderForward: 0.05, .trunkLean: 3, .kneeLock: 0], quality: 0.9)

    @Test func twoAgreeingFrontRunsThenTheSideGiveAStoredResult() throws {
        let c = try SoloStore.container(inMemory: true)
        let m = PostureModel(source: StillSource(), context: c.mainContext)
        m.startFront(0)
        m.finished(front(5))
        #expect(m.stage == .stepAway)
        m.startFront(1)
        m.finished(front(5.5))
        #expect(m.stage == .side)
        m.finished(side)
        guard case .result(let r) = m.stage else { Issue.record("result"); return }
        #expect(r.flags == [.shoulderTilt, .headForward])
        let rec = try #require(try c.mainContext.fetch(FetchDescriptor<PostureRecord>()).first)
        #expect(rec.flags == ["shoulder_tilt", "head_forward"] && rec.measures["shoulder_tilt"] == 5.25 && rec.quality == 0.9)
        #expect(rec.bands["head_tilt"] == "balanced" && rec.bands.count == PostureMeasure.allCases.count)
    }

    /// AC-7.3 in the flow: apart → a third run; still apart → unclear, no flag, nothing stored for it.
    @Test func inconsistentFrontRunsAskForAThirdThenGoUnclear() throws {
        let c = try SoloStore.container(inMemory: true)
        let m = PostureModel(source: StillSource(), context: c.mainContext)
        m.finished(front(1))
        m.startFront(1)
        m.finished(front(5))
        #expect(m.stage == .front(2))
        m.finished(front(9))
        #expect(m.stage == .side)
        m.finished(side)
        let rec = try #require(try c.mainContext.fetch(FetchDescriptor<PostureRecord>()).first)
        #expect(rec.measures["shoulder_tilt"] == nil && rec.bands["shoulder_tilt"] == "unclear" && !rec.flags.contains("shoulder_tilt"))
    }

    /// AC-7.6: deleting the results leaves no flag behind.
    @Test func deletingRemovesEveryResult() throws {
        let c = try SoloStore.container(inMemory: true)
        PostureStore.save(PostureAssessor.result(front: [.shoulderTilt: 5], side: side, quality: 0.9), tiltDeg: 0, context: c.mainContext)
        try PostureStore.deleteAll(c.mainContext)
        #expect(try c.mainContext.fetchCount(FetchDescriptor<PostureRecord>()) == 0)
    }

    @Test func theTiltFollowsGravityAndTheCamera() throws {
        let c = try SoloStore.container(inMemory: true)
        let m = PostureModel(source: StillSource(), context: c.mainContext)
        m.setTilt(gravityX: 0, gravityY: -1)
        #expect(Swift.abs(m.tiltDeg) < 1e-9 && !m.tiltWarning)
        m.setTilt(gravityX: sin(5 * .pi / 180), gravityY: -cos(5 * .pi / 180))
        #expect(Swift.abs(m.tiltDeg + 5) < 1e-9 && m.tiltWarning)  // the front camera's image turns the other way
    }

    /// Every measure and band has its texts (specs/12 P3).
    @Test func everyMeasureHasItsTexts() {
        for m in PostureMeasure.allCases {
            #expect(String(localized: String.LocalizationValue("posture.measure." + m.rawValue)) != "posture.measure." + m.rawValue)
            if m.flags {
                #expect(String(localized: String.LocalizationValue("posture.finding." + m.rawValue)) != "posture.finding." + m.rawValue)
            }
        }
        for b in PostureBand.allCases {
            #expect(String(localized: String.LocalizationValue("posture.band." + b.rawValue)) != "posture.band." + b.rawValue)
        }
    }
}
