import Foundation
import SoloEngine

/// Movement Studio drafts (specs/09 "Hareket Stüdyosu", T9.3): a definition per movement and, once built, its
/// draft template, in `Studio/` beside the recordings, with the same protection. Its recordings are the
/// library's packages whose template is the draft's id.
public final class StudioStore {
    public struct Definition: Codable, Sendable, Equatable, Identifiable {
        public var id: String
        public var name: String
        public var view: String
        public var posture: String
        public var createdAt: Date

        public var cameraView: CameraView { CameraView(rawValue: view) ?? .side }
        public var bodyPosture: Posture { Posture(rawValue: posture) ?? .standing }
    }

    public let root: URL

    /// - Parameter root: the `Studio` directory in the app container.
    public init(root: URL) throws {
        self.root = root
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try RecordingLibrary.secure(root)
    }

    private func definitionURL(_ id: String) -> URL { root.appendingPathComponent("\(id).def.json") }
    private func draftURL(_ id: String) -> URL { root.appendingPathComponent("\(id).json") }
    private func demoURL(_ id: String) -> URL { root.appendingPathComponent("\(id).demo.json") }

    public func definitions() -> [Definition] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: root.path)) ?? []
        return names.filter { $0.hasSuffix(".def.json") }
            .compactMap { try? JSONDecoder.iso.decode(Definition.self, from: Data(contentsOf: root.appendingPathComponent($0))) }
            .sorted { $0.createdAt > $1.createdAt }
    }

    /// A new movement; its id from the name (specs/09 "Akış" 1), unique among the drafts and the bundled templates.
    @discardableResult
    public func create(name: String, view: CameraView, posture: Posture, at: Date, taken: Set<String> = []) throws -> Definition {
        let id = Studio.draftId(name: name, existing: taken.union(definitions().map(\.id)))
        let d = Definition(id: id, name: name.trimmingCharacters(in: .whitespacesAndNewlines), view: view.rawValue,
                           posture: posture.rawValue, createdAt: at)
        try JSONEncoder.iso.encode(d).write(to: definitionURL(id), options: [.atomic, .completeFileProtection])
        return d
    }

    /// The recording placeholder (specs/09 "Akış" 2) as the text that goes into the recording's meta.
    public static func placeholderText(_ d: Definition) -> String {
        Studio.recordingPack(id: d.id, name: d.name, view: d.cameraView, posture: d.bodyPosture).serialized(indent: 2)
    }

    public func draft(_ id: String) -> JSONValue? { try? JSONValue.parse(contentsOf: draftURL(id)) }

    /// Replaces the draft (rebuilding writes over it).
    public func saveDraft(_ pack: JSONValue, for id: String) throws {
        try Data((pack.serialized(indent: 2) + "\n").utf8).write(to: draftURL(id), options: [.atomic, .completeFileProtection])
    }

    /// The draft's demo animation (specs/09 "Gösterim"), if made.
    public func demo(_ id: String) -> ExerciseDemo? {
        guard let json = try? JSONValue.parse(contentsOf: demoURL(id)) else { return nil }
        return try? ExerciseDemo.parse(json)
    }

    /// Replaces the demo; rebuilding the draft keeps it.
    public func saveDemo(_ demo: ExerciseDemo, for id: String) throws {
        try Data((demo.json.serialized() + "\n").utf8).write(to: demoURL(id), options: [.atomic, .completeFileProtection])
    }

    /// Deletes the definition, the draft and its demo; recordings stay in the library under its rules (specs/09 "Akış" 7).
    public func delete(_ id: String) throws {
        for url in [definitionURL(id), draftURL(id), demoURL(id)] where FileManager.default.fileExists(atPath: url.path) {
            try FileManager.default.removeItem(at: url)
        }
    }

    public func recordings(_ id: String, in lib: RecordingLibrary) -> [RecordingLibrary.PackageInfo] {
        lib.packages().filter { !$0.meta.isReflex && $0.meta.templates.keys.contains(id) }
    }

    /// The movement's recordings as sequences, with their marks as labels (specs/09 "Akış" 4).
    public func sequences(_ id: String, in lib: RecordingLibrary) -> [LandmarkSequence] {
        recordings(id, in: lib).compactMap {
            try? RecordingExport.sequence(package: $0.url, consentVersion: RecordingLibrary.consentVersion, templateVersions: [id: 1])
        }
    }

    /// The marked attempts of the movement's recordings: all, and the valid ones.
    public func markCounts(_ id: String, in lib: RecordingLibrary) -> (marked: Int, valid: Int) {
        let marks = recordings(id, in: lib).flatMap { RecordingMarks.load($0.url) }
        return (marks.count, marks.count { $0.label.outcome == "valid" })
    }

    /// The draft and its recordings' landmark files, written to `outDir` for the share sheet (specs/09 "Akış" 6):
    /// `<id>.json`, `<id>.demo.json` if there is a demo, and one `.json.gz` per recording; never a video. Each export goes into its recording's list.
    public func shareFiles(_ id: String, in lib: RecordingLibrary, to outDir: URL) throws -> [URL] {
        guard let pack = draft(id) else { return [] }
        try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
        let draftOut = outDir.appendingPathComponent("\(id).json")
        try Data((pack.serialized(indent: 2) + "\n").utf8).write(to: draftOut, options: .atomic)
        var out = [draftOut]
        if let demo = demo(id) {
            let demoOut = outDir.appendingPathComponent("\(id).demo.json")
            try Data((demo.json.serialized() + "\n").utf8).write(to: demoOut, options: .atomic)
            out.append(demoOut)
        }
        for r in recordings(id, in: lib) {
            out.append(try RecordingExport.export(package: r.url, consentVersion: RecordingLibrary.consentVersion,
                                                  templateVersions: [id: 1], to: outDir))
        }
        return out
    }
}
