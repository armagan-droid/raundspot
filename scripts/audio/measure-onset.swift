// Measures the silence at the start of each cue sound and writes cues.json beside the files
// (specs/05 "Ses dosyaları ve meta veri"). Run it again whenever a file changes:
//
//   swift scripts/audio/measure-onset.swift App/Resources/audio/tr App/Resources/audio/en
//
// <name>.caf becomes the key strike.<name> (jab.caf → strike.jab). The onset is the last millisecond of the first
// 5 ms window, in 1 ms steps, whose RMS is over 3% (-30 dB) of the file's loudest window: the sound came in with that
// millisecond. The same file always gives the same number.
import AVFoundation
import Foundation

struct Failure: Error, CustomStringConvertible { let description: String }

func onsetMs(_ url: URL) throws -> Int {
    let file = try AVAudioFile(forReading: url)
    let format = file.processingFormat
    guard let b = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(file.length)) else { throw Failure(description: "\(url.path): empty") }
    try file.read(into: b)
    guard let channels = b.floatChannelData else { throw Failure(description: "\(url.path): not PCM") }
    // power of every sample over all channels, then windows
    let n = Int(b.frameLength), rate = format.sampleRate
    let power = (0..<n).map { i in (0..<Int(format.channelCount)).reduce(0.0) { $0 + Double(channels[$1][i]) * Double(channels[$1][i]) } }
    let window = Int(rate * 0.005)
    var levels: [Double] = []
    while true {
        let from = Int(Double(levels.count) * rate / 1000)
        guard from + window <= n else { break }
        levels.append((power[from..<(from + window)].reduce(0, +) / Double(window)).squareRoot())
    }
    guard let loudest = levels.max(), loudest > 0.01 else { throw Failure(description: "\(url.path): silent or shorter than 5 ms") }
    let first = levels.firstIndex { $0 > loudest * 0.0316 } ?? 0
    let onset = first == 0 ? 0 : first + 4
    guard onset < 1000 else { throw Failure(description: "\(url.path): \(onset) ms of silence; trim it (cues.json allows under 1000)") }
    return onset
}

let dirs = CommandLine.arguments.dropFirst()
guard !dirs.isEmpty else {
    FileHandle.standardError.write(Data("usage: swift measure-onset.swift <audio dir>...\n".utf8))
    exit(2)
}
do {
    for path in dirs {
        let dir = URL(fileURLWithPath: path)
        let files = try FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "caf" }.sorted { $0.lastPathComponent < $1.lastPathComponent }
        guard !files.isEmpty else { throw Failure(description: "\(path): no .caf files") }
        var cues: [String: Any] = [:]
        for f in files {
            let ms = try onsetMs(f), key = "strike." + f.deletingPathExtension().lastPathComponent
            cues[key] = ["file": f.lastPathComponent, "cueOnsetMs": ms]
            print("\(path) \(key): \(ms) ms")
        }
        let json = try JSONSerialization.data(withJSONObject: ["formatVersion": 1, "cues": cues], options: [.prettyPrinted, .sortedKeys])
        try (json + Data("\n".utf8)).write(to: dir.appendingPathComponent("cues.json"))
    }
} catch {
    FileHandle.standardError.write(Data("measure-onset: \(error)\n".utf8))
    exit(1)
}
