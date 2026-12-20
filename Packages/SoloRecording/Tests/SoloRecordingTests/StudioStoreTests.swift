import AVFoundation
import Foundation
import Testing
@testable import SoloRecording
import SoloEngine
import SoloEngineTesting
import SoloPose

/// Movement Studio storage and its path from recording to draft (specs/09 "Hareket Stüdyosu", T9.3; AC-9.12).
@Suite(.serialized) struct StudioStoreTests {
    let now = Date(timeIntervalSince1970: 1_800_000_000)

    func temp(_ prefix: String) -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("\(prefix)-\(UUID().uuidString)", isDirectory: true)
    }

    func pixelBuffer() -> CVPixelBuffer {
        var pb: CVPixelBuffer?
        CVPixelBufferCreate(nil, 160, 120, kCVPixelFormatType_32BGRA, [kCVPixelBufferIOSurfacePropertiesKey: [:]] as CFDictionary, &pb)
        return pb!
    }

    /// A synthetic side-view squat set recorded into the library under the movement's placeholder, with every attempt marked.
    func recordSquats(_ lib: RecordingLibrary, _ d: StudioStore.Definition, seed: Int) async throws {
        let durations = [1800.0, 2000, 1700, 2200, 1900, 1800]
        let o = SequenceOptions(fps: 15, noise: 0.002, seed: seed, leadInMs: 2000, restMs: 900, leadOutMs: 1500)
        let seq = squatSequence(view: .side, reps: durations.enumerated().map { squatRep(kneeAngle: 90 + Double($0.offset % 3) * 4, durationMs: $0.element) },
                                options: o)
        let c = try #require(lib.activeConsent("P01"))
        let meta = RecordingMeta(participant: "P01", consentId: c.id, createdAt: now, device: "test", osVersion: "26", appVersion: "t",
                                 mode: "technique", stance: "orthodox", camera: "front", pose3D: false,
                                 templates: [d.id: StudioStore.placeholderText(d)])
        let w = try lib.newPackage(meta, freeBytes: 10_000_000_000)
        let pb = pixelBuffer()
        for f in seq.frames {
            var joints: [String: [Double]] = [:]
            for j in VisionJoint.allCases {
                guard let name = j.landmark else { continue }
                let l = f.image[name.index]
                joints[j.rawValue] = [l.x, 1 - l.y, l.visibility]  // back to Vision coordinates (y up)
            }
            w.frame(pb, pts: CMTime(value: CMTimeValue(f.t.rounded()), timescale: 1000),
                    pose: PoseLine(joints: joints, people: 1, selected: 0, aspect: f.imageAspect ?? 16.0 / 9))
        }
        await w.finish()
        var marks: [AttemptMark] = []
        var cursor = o.leadInMs
        for (i, d) in durations.enumerated() {
            if i > 0 { cursor += o.restMs }
            marks = try RecordingMarks.adding(AttemptMark(start: cursor - 100, end: cursor + d + 100, label: .init(outcome: "valid", faults: [])), to: marks)
            cursor += d
        }
        try RecordingMarks.save(marks, w.dir)
    }

    func setUp() throws -> (RecordingLibrary, StudioStore) {
        let lib = try RecordingLibrary(root: temp("rec"))
        try lib.setEnabled(true)
        try lib.addParticipant("P01", at: now)
        try lib.consent("P01", adultConfirmed: true, at: now)
        return (lib, try StudioStore(root: temp("studio")))
    }

    @Test func definitionsIdsAndProtection() throws {
        let (_, store) = try setUp()
        let a = try store.create(name: "Yan yatış bacak kaldırma", view: .side, posture: .horizontal, at: now)
        #expect(a.id == "studio_yan_yatis_bacak_kaldirma" && a.cameraView == .side && a.bodyPosture == .horizontal)
        // a clash with another draft or a bundled template gets a suffix
        let b = try store.create(name: "Yan yatış bacak kaldırma", view: .front, posture: .standing, at: now.addingTimeInterval(1))
        #expect(b.id == "studio_yan_yatis_bacak_kaldirma_2")
        let c = try store.create(name: "Squat", view: .side, posture: .standing, at: now.addingTimeInterval(2), taken: ["studio_squat"])
        #expect(c.id == "studio_squat_2")
        #expect(store.definitions().map(\.id) == [c.id, b.id, a.id])  // newest first
        let values = try store.root.resourceValues(forKeys: [.isExcludedFromBackupKey])
        #expect(values.isExcludedFromBackup == true)
    }

    /// The placeholder recorded in the meta never counts (specs/09 "Akış" 2).
    @Test func placeholderTextLoads() throws {
        let (_, store) = try setUp()
        let d = try store.create(name: "X", view: .front, posture: .standing, at: now)
        let json = try JSONValue.parse(Data(StudioStore.placeholderText(d).utf8))
        let loaded = try RulePackLoader.load(json, capabilities: .vision19TwoD).get()
        #expect(loaded.pack.id == d.id && loaded.pack.camera.views == [.front])
    }

    /// Record → mark → build → save → demo → share → delete (AC-9.12, AC-9.14).
    @Test func fromRecordingToSharedDraft() async throws {
        let (lib, store) = try setUp()
        let d = try store.create(name: "Squat", view: .side, posture: .standing, at: now)
        let other = try store.create(name: "Other", view: .front, posture: .standing, at: now)
        try await recordSquats(lib, d, seed: 3)
        #expect(store.recordings(d.id, in: lib).count == 1 && store.recordings(other.id, in: lib).isEmpty)
        #expect(store.markCounts(d.id, in: lib) == (6, 6))
        #expect(store.draft(d.id) == nil)

        let seqs = store.sequences(d.id, in: lib)
        #expect(seqs.count == 1 && seqs[0].labels?.count == 6)
        let r = try Studio.build(id: d.id, name: d.name, view: d.cameraView, posture: d.bodyPosture, sequences: seqs)
        #expect(["knee", "hip"].contains(r.metric), "\(r.ranking)")
        #expect(r.suggestion.suggested.countAccuracy == 1)
        try store.saveDraft(r.pack, for: d.id)
        #expect(store.draft(d.id) == r.pack)

        // the demo, from the same recordings (specs/09 "Gösterim")
        #expect(store.demo(d.id) == nil)
        let x = try StudioDemo.extract(pack: r.pack, sequences: seqs)
        try store.saveDemo(x.demo, for: d.id)
        #expect(store.demo(d.id) == x.demo)
        var edited = DemoEditor(x.demo)
        edited.setFrameMs(150)
        try store.saveDemo(edited.demo, for: d.id)
        #expect(store.demo(d.id)?.frameMs == 150)

        // the share holds the draft, its demo and landmark files only
        let files = try store.shareFiles(d.id, in: lib, to: temp("share"))
        #expect(files.map(\.lastPathComponent).prefix(2) == ["\(d.id).json", "\(d.id).demo.json"])
        #expect(files.count == 3 && files[2].lastPathComponent.hasSuffix(".json.gz"))
        #expect(try ExerciseDemo.parse(JSONValue.parse(contentsOf: files[1])) == edited.demo)
        for f in files { #expect(!["mov", "mp4", "jpg", "png", "heic"].contains(f.pathExtension)) }
        #expect(store.recordings(d.id, in: lib).first?.meta.exports == [files[2].lastPathComponent])

        // deleting the draft keeps the recordings (their own retention and consent rules)
        try store.delete(d.id)
        #expect(store.draft(d.id) == nil && store.demo(d.id) == nil && !store.definitions().contains { $0.id == d.id })
        #expect(store.recordings(d.id, in: lib).count == 1)
    }
}
