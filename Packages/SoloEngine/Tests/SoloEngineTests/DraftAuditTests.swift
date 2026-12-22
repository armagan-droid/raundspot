import Foundation
import Testing
@testable import SoloEngine
import SoloEngineTesting

// specs/04 AC-4.19: every template is complete, and counts its own demo at a real distance with noise.

private let ids = ((try? FileManager.default.contentsOfDirectory(atPath: Repo.exercises.path)) ?? [])
    .filter { $0.hasSuffix(".json") }.map { String($0.dropLast(5)) }.sorted()

@Suite("Template audit (AC-4.19)") struct DraftAuditTests {
    @Test(arguments: ids) func theTextsAreComplete(_ id: String) throws {
        let p = try RulePackLoader.load(Repo.read(Repo.exercises.appendingPathComponent("\(id).json")), capabilities: .vision19TwoD).get().pack
        func full(_ t: LocalizedText?) -> Bool { t.map { !$0.tr.isEmpty && !$0.en.isEmpty } ?? false }
        #expect(full(p.name) && full(p.howTo) && full(p.camera.setupHint), "\(id)")
        for f in p.faults { #expect(full(f.name) && full(f.cue), "\(id) \(f.id)") }
    }

    @Test(arguments: ids, [1, 7]) func theDemoIsCountedAtARealDistance(_ id: String, _ seed: Int) throws {
        let demo = try ExerciseDemo.parse(JSONValue.parse(contentsOf: Repo.exercises.appendingPathComponent("demos/\(id).json")))
        let loaded = try RulePackLoader.load(Repo.read(Repo.exercises.appendingPathComponent("\(id).json")), capabilities: .vision19TwoD).get()
        let rng = SeededRandom(seed: seed)
        let n = demo.frames.count, scale = 0.45 / 0.8  // the demo's long side is 0.8 of the image
        let frames = (0..<(3 * n)).map { i -> Frame in
            var f = demo.frame(i % n, t: Double(i * demo.frameMs))
            for k in f.image.indices where !f.image[k].isMissing && f.image[k].visibility > 0 {
                f.image[k].x = 0.5 + (f.image[k].x - 0.5) * scale + rng.gaussian(0.0015)
                f.image[k].y = 0.5 + (f.image[k].y - 0.5) * scale + rng.gaussian(0.0015)
            }
            return f
        }
        let near: PersonSide = demo.view == .side ? chooseNearSide(Array(frames.prefix(30))) : .left
        let engine = ExerciseEngine(loaded, setup: ExerciseSetup(view: View(demo.view), nearSide: near))
        var reps = 0, holds = 0, bad: [String] = []
        for f in frames {
            for e in engine.push(f) {
                switch e.event {
                case .repCompleted(let o, let fs, _): reps += 1; if o != .valid { bad += fs + ["\(o)"] }
                case .holdStarted: holds += 1
                default: break
                }
            }
        }
        if loaded.isHold { #expect(holds == 3, "\(id): \(holds) holds") } else {
            #expect(reps == 3 * (DemoGenerator.repsPerLoop[id] ?? 1) && bad.isEmpty, "\(id): \(reps) \(bad)")
        }
    }
}

@Suite("never_in_rep (specs/04)") struct NeverInRepTests {
    /// The bob & weave's lowest frame comes before the weave: still a correct rep; a straight dip is not.
    @Test(arguments: [1, 7]) func aWeaveCountsWhereverItComesInTheRep(_ seed: Int) throws {
        let loaded = try RulePackLoader.load(Repo.read(Repo.exercises.appendingPathComponent("bob_weave_left.json")), capabilities: .vision19TwoD).get()
        func outcomes(_ demoId: String) throws -> [(RepOutcome, [String])] {
            let demo = try ExerciseDemo.parse(JSONValue.parse(contentsOf: Repo.exercises.appendingPathComponent("demos/\(demoId).json")))
            let engine = ExerciseEngine(loaded, setup: ExerciseSetup(view: .front, nearSide: .left))
            let rng = SeededRandom(seed: seed)
            var out: [(RepOutcome, [String])] = []
            for i in 0..<(2 * demo.frames.count) {
                var f = demo.frame(i % demo.frames.count, t: Double(i * demo.frameMs))
                for k in f.image.indices where f.image[k].visibility > 0 { f.image[k].x += rng.gaussian(0.001) }
                for e in engine.push(f) { if case .repCompleted(let o, let fs, _) = e.event { out.append((o, fs)) } }
            }
            return out
        }
        let weave = try outcomes("bob_weave_left"), dip = try outcomes("duck")
        #expect(weave.map(\.0) == [.valid, .valid])
        #expect(dip.count == 2 && dip.allSatisfy { $0.0 == .faulty && $0.1 == ["no_weave"] })
    }
}
