import Foundation
import SoloEngine

/// `solo-calibrate validate <exercises-dir>` (specs/02 CI, specs/04 AC-4.1).
///
/// - `<dir>/*.json`: this project's templates. Rule pack schema, every
///   expression, file name = `id`, and `howTo` is required (AC-4.8).
/// - `<dir>/source/*.json`: verbatim source templates (c2fe3fd). Same checks
///   except `howTo`, which the source format leaves optional.
/// - `<dir>/demos/*.json`: demo animations (specs/04 "Gösterim animasyonu"):
///   format, file name = `exercise`, and the template exists in `<dir>`.
/// - `<dir>/workouts/*.json`: ready-made workouts (specs/06): format, file
///   name = `id`, and every technique/conditioning template exists (AC-6.5).
/// - `<dir>/reflex/*.json`: reflex catalogs (specs/05): schema, file name =
///   `id`, every response a front-view template in `<dir>`, and no combo gap
///   shorter than the slowest accepted response (AC-5.6).
/// - `<dir>/programs/wizard.json`: the workout wizard's rules (specs/06
///   Bölüm 5): format, and every pool and impact id is a template in `<dir>`.
/// - `<dir>/energy/met.json`, `keytel.json`: the calorie data (specs/08).
/// - Any other JSON is an error until its
///   validator exists, so a new file kind cannot slip through unchecked.
public struct ValidationReport: Sendable, Equatable {
    public var checkedFiles: [String] = []
    public var errors: [String] = []

    public var isValid: Bool { errors.isEmpty }
}

public enum Validator {
    public static func validate(directory: URL) throws -> ValidationReport {
        var report = ValidationReport()
        let root = directory.standardizedFileURL
        for file in try jsonFiles(in: root) {
            let relative = String(file.path.dropFirst(root.path.count + 1))
            report.checkedFiles.append(relative)
            let parts = relative.split(separator: "/")
            switch parts.count {
            case 1:
                report.errors += validateRulePack(file, relative: relative, requireHowTo: true)
            case 2 where parts[0] == "source":
                report.errors += validateRulePack(file, relative: relative, requireHowTo: false)
            case 2 where parts[0] == "workouts":
                report.errors += validateWorkout(file, relative: relative, root: root)
            case 2 where parts[0] == "programs" && parts[1] == "wizard.json":
                report.errors += validateWizard(file, relative: relative, root: root)
            case 2 where parts[0] == "energy":
                report.errors += validateEnergy(file, relative: relative, root: root)
            case 2 where parts[0] == "reflex":
                report.errors += validateCatalog(file, relative: relative, root: root)
            case 2 where parts[0] == "demos":
                report.errors += validateDemo(file, relative: relative, root: root)
            case 3 where parts[0] == "demos" && parts[1] == "steps":
                report.errors += validateStepDemo(file, relative: relative)
            default:
                report.errors.append("\(relative): no validator for this file kind yet")
            }
        }
        return report
    }

    static func validateWizard(_ file: URL, relative: String, root: URL) -> [String] {
        let config: WizardConfig
        do {
            config = try WizardConfig.parse(JSONValue.parse(contentsOf: file))
        } catch {
            return ["\(relative): \(error)"]
        }
        var errors: [String] = []
        let ids = Set(config.pools.values.joined()).union(config.impact.keys)
        for id in ids.sorted() where !FileManager.default.fileExists(atPath: root.appendingPathComponent("\(id).json").path) {
            errors.append("\(relative): no template '\(id)' in exercises/ (specs/06 Bölüm 5)")
        }
        for (level, v) in config.levels.sorted(by: { $0.key.rawValue < $1.key.rawValue }) {
            let item = UserWorkoutItem(exerciseId: "x", kind: .reps, sets: v.sets, reps: v.reps, restSec: v.restSec)
            let hold = UserWorkoutItem(exerciseId: "y", kind: .hold, sets: v.sets, holdSec: v.holdSec, restSec: v.restSec)
            if !UserWorkout.issues(name: "w", items: [item, hold], kinds: ["x": .reps, "y": .hold]).isEmpty {
                errors.append("\(relative): levels.\(level.rawValue) is outside the builder's limits (specs/06 Bölüm 5)")
            }
        }
        return errors
    }

    static func validateWorkout(_ file: URL, relative: String, root: URL) -> [String] {
        let workout: Workout
        do {
            workout = try Workout.parse(JSONValue.parse(contentsOf: file))
        } catch {
            return ["\(relative): \(error)"]
        }
        var errors: [String] = []
        if workout.id != file.deletingPathExtension().lastPathComponent {
            errors.append("\(relative): id '\(workout.id)' does not match the file name")
        }
        for (i, c) in workout.choices.enumerated() {
            for ex in c.from where !FileManager.default.fileExists(atPath: root.appendingPathComponent("\(ex).json").path) {
                errors.append("\(relative): choices[\(i)].from: no template '\(ex)' in exercises/ (specs/06 \"Seçim\")")
            }
        }
        for (i, b) in workout.blocks.enumerated() {
            if let ex = b.exerciseId, !FileManager.default.fileExists(atPath: root.appendingPathComponent("\(ex).json").path) {
                errors.append("\(relative): blocks[\(i)].exerciseId: no template '\(ex)' in exercises/ (specs/06 AC-6.5)")
            }
            if case .reflex(let catalog, _, _, _, _) = b,
               !FileManager.default.fileExists(atPath: root.appendingPathComponent("reflex/\(catalog).json").path) {
                errors.append("\(relative): blocks[\(i)].catalogId: no catalog '\(catalog)' in exercises/reflex/ (specs/06)")
            }
        }
        // specs/06 Bölüm 4 (AC-6.8): a timed round's moves share a view, so nobody turns mid-round
        for (r, round) in workout.timedRounds.enumerated() {
            var common: Set<String>?
            for i in round {
                guard let ex = workout.blocks[i].exerciseId,
                      let views = (try? JSONValue.parse(contentsOf: root.appendingPathComponent("\(ex).json")))?["camera"]?["views"]?.arrayValue
                else { continue }
                let v = Set(views.compactMap(\.stringValue))
                common = common.map { $0.intersection(v) } ?? v
            }
            if let common, common.isEmpty {
                errors.append("\(relative): roundTimer round \(r + 1): the moves share no camera view (specs/06 Bölüm 4)")
            }
        }
        return errors
    }

    /// The `guided.*` step keys of the ready-made workouts.
    static func guidedKeys(_ root: URL) -> Set<String> {
        let files = (try? FileManager.default.contentsOfDirectory(at: root.appendingPathComponent("workouts"), includingPropertiesForKeys: nil)) ?? []
        let workouts = files.filter { $0.pathExtension == "json" }.compactMap { (try? JSONValue.parse(contentsOf: $0)).flatMap { try? Workout.parse($0) } }
        return Set(workouts.flatMap(\.blocks).flatMap(\.steps).map(\.textKey).filter { $0.hasPrefix("guided.") })
    }

    /// specs/08: `met.json` (every template in `moves`, and no other; AC-8.8) and `keytel.json`.
    static func validateEnergy(_ file: URL, relative: String, root: URL) -> [String] {
        do {
            let json = try JSONValue.parse(contentsOf: file)
            switch file.lastPathComponent {
            case "met.json":
                let table = try METTable.parse(json)
                let moves = Set(table.moves.keys)
                let rows = Set(table.steps.keys)
                let used = guidedKeys(root)
                let templates = Set(try FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)
                    .filter { $0.pathExtension == "json" }.map { $0.deletingPathExtension().lastPathComponent })
                return templates.subtracting(moves).sorted().map { "\(relative): no moves row for '\($0)' (specs/08)" }
                    + moves.subtracting(templates).sorted().map { "\(relative): moves.\($0): no template in exercises/ (specs/08)" }
                    + used.subtracting(rows).sorted().map { "\(relative): no steps row for '\($0)' (specs/08)" }
                    + rows.subtracting(used).sorted().map { "\(relative): steps.\($0): in no workout (specs/08)" }
            case "keytel.json": _ = try KeytelEquations.parse(json)
            default: return ["\(relative): unknown energy file"]
            }
            return []
        } catch {
            return ["\(relative): \(error)"]
        }
    }

    static func validateCatalog(_ file: URL, relative: String, root: URL) -> [String] {
        let catalog: ReflexCatalog
        do {
            catalog = try ReflexCatalog.parse(JSONValue.parse(contentsOf: file)).get()
        } catch let e as CatalogIssues {
            return e.issues.map { "\(relative): \($0)" }
        } catch {
            return ["\(relative): \(error)"]
        }
        var errors: [String] = []
        if catalog.id != file.deletingPathExtension().lastPathComponent {
            errors.append("\(relative): id '\(catalog.id)' does not match the file name")
        }
        // the responses' templates: front view, with their minDurationMs
        var minDuration: [String: Int] = [:]
        for r in catalog.responses {
            guard let data = try? Data(contentsOf: root.appendingPathComponent("\(r).json")),
                  case .success(let loaded) = RulePackLoader.load(data: data),
                  loaded.pack.camera.views.contains(.front), let rep = loaded.pack.rep else { continue }
            minDuration[r] = Int(rep.minDurationMs)
        }
        errors += catalog.templateIssues(minDurationMs: minDuration).map { "\(relative): \($0)" }
        return errors
    }

    /// specs/04 "Adım gösterimleri": `step` = file name.
    static func validateStepDemo(_ file: URL, relative: String) -> [String] {
        do {
            let demo = try ExerciseDemo.parse(JSONValue.parse(contentsOf: file))
            guard let step = demo.step else { return ["\(relative): a step demo needs step, not exercise"] }
            return step == file.deletingPathExtension().lastPathComponent ? [] : ["\(relative): step '\(step)' does not match the file name"]
        } catch {
            return ["\(relative): \(error)"]
        }
    }

    static func validateDemo(_ file: URL, relative: String, root: URL) -> [String] {
        let demo: ExerciseDemo
        do {
            demo = try ExerciseDemo.parse(JSONValue.parse(contentsOf: file))
        } catch {
            return ["\(relative): \(error)"]
        }
        guard let exercise = demo.exercise else { return ["\(relative): a template demo needs exercise (step demos go in demos/steps/)"] }
        var errors: [String] = []
        if exercise != file.deletingPathExtension().lastPathComponent {
            errors.append("\(relative): exercise '\(exercise)' does not match the file name")
        }
        let template = root.appendingPathComponent("\(exercise).json")
        if !FileManager.default.fileExists(atPath: template.path) {
            errors.append("\(relative): no template '\(exercise)' in exercises/")
        } else if let data = try? Data(contentsOf: template), case .success(let loaded) = RulePackLoader.load(data: data),
                  !loaded.pack.camera.views.contains(demo.view) {
            errors.append("\(relative): view '\(demo.view.rawValue)' is not in the template's camera.views")
        }
        return errors
    }

    static func validateRulePack(_ file: URL, relative: String, requireHowTo: Bool) -> [String] {
        let data: Data
        do {
            data = try Data(contentsOf: file)
        } catch {
            return ["\(relative): cannot read (\(error.localizedDescription))"]
        }
        switch RulePackLoader.load(data: data) {
        case .failure(let e):
            return e.issues.map { "\(relative): \($0)" }
        case .success(let loaded):
            var errors: [String] = []
            let stem = file.deletingPathExtension().lastPathComponent
            if loaded.pack.id != stem {
                errors.append("\(relative): id '\(loaded.pack.id)' does not match the file name")
            }
            if requireHowTo, loaded.pack.howTo == nil {
                errors.append("\(relative): howTo: required for this project's templates (specs/04 AC-4.8)")
            }
            return errors
        }
    }

    static func jsonFiles(in directory: URL) throws -> [URL] {
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: directory.path, isDirectory: &isDirectory),
              isDirectory.boolValue else {
            throw CalibrateError.notADirectory(directory.path)
        }
        guard let enumerator = FileManager.default.enumerator(
            at: directory, includingPropertiesForKeys: [.isRegularFileKey]
        ) else {
            throw CalibrateError.notADirectory(directory.path)
        }
        var result: [URL] = []
        for case let url as URL in enumerator where url.pathExtension == "json" {
            result.append(url.standardizedFileURL)
        }
        return result.sorted { $0.path < $1.path }
    }
}

public enum CalibrateError: Error, Equatable, CustomStringConvertible {
    case notADirectory(String)
    case usage(String)

    public var description: String {
        switch self {
        case .notADirectory(let path): "not a directory: \(path)"
        case .usage(let message): message
        }
    }
}
