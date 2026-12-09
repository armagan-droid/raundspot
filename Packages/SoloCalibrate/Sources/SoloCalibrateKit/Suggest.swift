import Foundation
import SoloEngine

// `solo-calibrate suggest` (specs/03 "Şablon önerisi", T2.10): the report and the command around the engine's
// `Suggest`. Only a suggestion: the draft file is never changed; `--out` writes a copy.

extension Suggest {
    /// Markdown report.
    public static func format(_ r: SuggestResult) -> String {
        func pct(_ x: Double) -> String { String(format: "%.1f%%", x * 100) }
        func n(_ x: Double) -> String { Calibration.jsNumberString((x * 1e4).rounded() / 1e4) }
        var lines = ["# Şablon önerisi: \(r.exerciseId)", ""]
        lines.append("- Kayıt: \(r.used) (etiketle eşleşmeyen: \(r.unmatched.count))")
        lines.append("- Deneme: " + RepOutcome.allCases.map { "\($0.rawValue) \(r.attempts[$0] ?? 0)" }.joined(separator: ", "))
        lines.append("- Dinlenme: \(n(r.rest)), gürültü σ: \(n(r.noise)), en zayıf geçerli derinlik D: \(n(r.depth))")
        lines += ["", "```json", "\"rep\": " + r.rep.json.serialized(indent: 2), "```", ""]
        lines += ["| | Taslak | Öneri |", "|---|---|---|"]
        lines.append("| Sayım doğruluğu | \(pct(r.draft.countAccuracy)) | \(pct(r.suggested.countAccuracy)) |")
        lines.append("| Yanlış alarm | \(pct(r.draft.falseAlarmRate)) | \(pct(r.suggested.falseAlarmRate)) |")
        lines.append("| Pilot hedefleri | \(r.draft.meetsTargets ? "✓" : "✗") | \(r.suggested.meetsTargets ? "✓" : "✗") |")
        if !r.warnings.isEmpty { lines += ["", "## Uyarılar", ""] + r.warnings.map { "- \($0)" } }
        lines.append("")
        return lines.joined(separator: "\n")
    }

    public static func run(files: URL, rules: URL, exercise: String, out: URL?) throws -> String {
        let packURL = rules.appendingPathComponent("\(exercise).json")
        let pack = try JSONValue.parse(contentsOf: packURL)
        let seqs = try Report.loadSequences(files).filter { $0.exerciseId == exercise && $0.labels != nil }
        let r = try suggest(pack: pack, sequences: seqs)
        if let out {
            guard out.standardizedFileURL != packURL.standardizedFileURL else { throw CalibrateError.usage("--out must not be the draft itself") }
            try Data((r.pack.serialized(indent: 2) + "\n").utf8).write(to: out, options: .atomic)
        }
        return format(r)
    }
}
