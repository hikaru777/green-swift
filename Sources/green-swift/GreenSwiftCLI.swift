import ArgumentParser
import Foundation
import GreenSwiftRules

@main
struct GreenSwiftCLI: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "green-swift",
        abstract: "Analyze Swift code for energy efficiency issues",
        version: "0.3.0"
    )

    @Argument(help: "Path to a Swift file or directory to analyze")
    var path: String

    @Option(name: .shortAndLong, help: "Minimum score threshold (0-100). Exit with error if below.")
    var threshold: Int?

    @Option(name: .shortAndLong, help: "Output format: text or json")
    var format: OutputFormat = .text

    @Option(name: .long, help: "Path to config file (.greenswift.yml)")
    var config: String?

    func run() throws {
        let fm = FileManager.default
        var isDirectory: ObjCBool = false

        guard fm.fileExists(atPath: path, isDirectory: &isDirectory) else {
            print("Error: Path not found: \(path)")
            throw ExitCode.failure
        }

        let gsConfig: GreenSwiftRules.Configuration
        if let configPath = config {
            gsConfig = .load(from: configPath)
        } else {
            let searchDir = isDirectory.boolValue ? path : (path as NSString).deletingLastPathComponent
            gsConfig = .discover(in: searchDir)
        }

        let analyzer = GreenSwiftAnalyzer(configuration: gsConfig)

        let effectiveThreshold = threshold ?? (gsConfig.threshold > 0 ? gsConfig.threshold : nil)

        let score: EnergyScore
        if isDirectory.boolValue {
            score = try analyzer.analyzeDirectory(path: path)
        } else {
            let violations = try analyzer.analyze(filePath: path)
            score = EnergyScore(violations: violations)
        }

        switch format {
        case .text:
            printReport(score)
        case .json:
            printJSON(score)
        }

        if let effectiveThreshold, score.score < effectiveThreshold {
            if format == .text {
                print("\nScore \(score.score) is below threshold \(effectiveThreshold)")
            }
            throw ExitCode.failure
        }
    }

    private func printReport(_ score: EnergyScore) {
        print("===================================")
        print("  \(score.summary)")
        print("===================================")

        if score.violations.isEmpty {
            print("\nNo energy issues found.")
            return
        }

        print("")
        for violation in score.violations {
            let icon = violation.severity == .error ? "[ERROR]" : "[WARN]"
            print("\(icon) \(violation.file):\(violation.line):\(violation.column)")
            print("   [\(violation.rule)] \(violation.message)")
            print("   Energy Impact: \(violation.energyImpact)")
            print("")
        }
    }

    private func printJSON(_ score: EnergyScore) {
        var result: [String: Any] = [
            "score": score.score,
            "grade": score.grade,
            "summary": score.summary,
            "violation_count": score.violations.count,
        ]

        let violationDicts: [[String: Any]] = score.violations.map { v in
            [
                "rule": v.rule,
                "message": v.message,
                "file": v.file,
                "line": v.line,
                "column": v.column,
                "severity": v.severity.rawValue,
                "energy_impact": "\(v.energyImpact)",
            ]
        }
        result["violations"] = violationDicts

        if let data = try? JSONSerialization.data(withJSONObject: result, options: [.prettyPrinted, .sortedKeys]),
           let jsonString = String(data: data, encoding: .utf8) {
            print(jsonString)
        }
    }
}

enum OutputFormat: String, ExpressibleByArgument {
    case text
    case json
}
