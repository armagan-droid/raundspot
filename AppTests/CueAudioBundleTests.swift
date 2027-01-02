import AVFoundation
import Foundation
import SoloCapture
import SoloEngine
import Testing
@testable import GymSpotSolo

/// T3.3: the cue sounds are in the app with their measured onsets (specs/05 "Ses dosyaları ve meta veri", AC-5.16).
@MainActor @Suite struct CueAudioBundleTests {
    /// Every strike and feint of the catalog, for both stances.
    static func keys() throws -> Set<String> {
        let c = try #require(ExerciseCatalog.reflexCatalog())
        return Set(Stance.allCases.flatMap { s in c.strikes.compactMap { $0.say[s] } } + c.feints.map(\.say))
    }

    static func manifest(_ lang: String) throws -> (dir: URL, cues: [String: CueManifest.Cue]) {
        let dir = try #require(CueAudio.dir(lang), "audio/\(lang) is not in the app")
        return (dir, try CueManifest.parse(Data(contentsOf: dir.appendingPathComponent("cues.json"))).cues)
    }

    @Test(arguments: ["tr", "en"]) func everyCueHasItsFile(_ lang: String) throws {
        let keys = try Self.keys()
        #expect(keys == ["strike.jab", "strike.cross", "strike.left_hook", "strike.right_hook", "strike.stop"])
        let (dir, cues) = try Self.manifest(lang)
        #expect(Set(cues.keys) == keys)
        let files = try FileManager.default.contentsOfDirectory(atPath: dir.path).filter { $0.hasSuffix(".caf") }
        #expect(Set(files) == Set(cues.values.map(\.file)) && files.count == keys.count)
    }

    /// The onset is where the sound begins: quiet before it, loud soon after it.
    @Test(arguments: ["tr", "en"]) func theOnsetsAreTheFiles(_ lang: String) throws {
        let (dir, cues) = try Self.manifest(lang)
        for (key, cue) in cues {
            let file = try AVAudioFile(forReading: dir.appendingPathComponent(cue.file))
            let rate = file.processingFormat.sampleRate
            #expect(rate == 48_000 && file.processingFormat.channelCount == 1, "\(key)")
            let b = try #require(AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length)))
            try file.read(into: b)
            let x = Array(UnsafeBufferPointer(start: try #require(b.floatChannelData)[0], count: Int(b.frameLength)))
            func rms(_ fromMs: Double, _ toMs: Double) -> Float {
                let s = x[min(x.count, Int(fromMs * rate / 1000))..<min(x.count, Int(toMs * rate / 1000))]
                return s.isEmpty ? 0 : (s.reduce(0) { $0 + $1 * $1 } / Float(s.count)).squareRoot()
            }
            let ms = Double(x.count) / rate * 1000
            let loudest = stride(from: 0, to: ms, by: 5).map { rms($0, $0 + 5) }.max() ?? 0
            #expect(loudest > 0.1 && ms < 1000, "\(key)")
            #expect(cue.cueOnsetMs >= 0 && cue.cueOnsetMs < ms / 2, "\(key)")
            #expect(rms(0, cue.cueOnsetMs) < loudest * 0.05, "\(lang) \(key): sound before its onset")
            #expect(rms(cue.cueOnsetMs, cue.cueOnsetMs + 10) > loudest * 0.02, "\(lang) \(key): silence after its onset")
        }
    }

    @Test(arguments: ["tr", "en"]) func cueOutLoadsThemAndTheTimeIsExact(_ lang: String) throws {
        let (dir, cues) = try Self.manifest(lang)
        let speaker = CueOut(dir: dir, bluetooth: { false }), headset = CueOut(dir: dir, bluetooth: { true })
        defer { speaker.shutdown(); headset.shutdown() }
        for key in try Self.keys() {
            #expect(speaker.hasSound(key), "\(key)")
            let d = speaker.cueDelay(key)
            #expect(!d.approximate && d.ms >= (cues[key]?.cueOnsetMs ?? .infinity), "\(key)")
            #expect(headset.cueDelay(key).approximate, "\(key)")
        }
        #expect(!speaker.hasSound("strike.unknown") && speaker.cueDelay("strike.unknown").approximate)
    }

    /// A manifest entry whose file cannot be read is spoken, so its time is not exact.
    @Test func aMissingFileFallsBackToSpeech() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        try Data(#"{"formatVersion": 1, "cues": {"strike.jab": {"file": "jab.caf", "cueOnsetMs": 12}}}"#.utf8)
            .write(to: dir.appendingPathComponent("cues.json"))
        let out = CueOut(dir: dir, bluetooth: { false })
        #expect(!out.hasSound("strike.jab") && out.cueDelay("strike.jab").approximate && !out.schedule("strike.jab", atMs: HostClock.nowMs + 50))
    }
}
